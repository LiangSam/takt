import AppKit
import CoreGraphics
import Foundation

@MainActor
final class TimeTrackerStore: ObservableObject {
    @Published var entries: [TimeEntry] = []
    @Published var activeSession: ActiveSession?
    @Published var pendingIdlePrompt: PendingIdlePrompt?
    @Published var now: Date = Date()
    @Published var statusToast: String?
    @Published var logDirectoryPath: String
    @Published var idleThresholdMinutes: Int {
        didSet {
            UserDefaults.standard.set(idleThresholdMinutes, forKey: Keys.idleThresholdMinutes)
        }
    }
    @Published var hotkeyPreset: HotkeyPreset {
        didSet {
            UserDefaults.standard.set(hotkeyPreset.rawValue, forKey: Keys.hotkeyPreset)
            onHotkeyPresetChanged?(hotkeyPreset)
        }
    }
    @Published var trackAppUsage: Bool {
        didSet {
            UserDefaults.standard.set(trackAppUsage, forKey: Keys.trackAppUsage)
        }
    }
    @Published var appLanguage: AppLanguage {
        didSet {
            UserDefaults.standard.set(appLanguage.rawValue, forKey: Keys.appLanguage)
            onStatusDisplayChanged?()
        }
    }
    @Published var customCategoryNames: [String: String] {
        didSet {
            UserDefaults.standard.set(customCategoryNames, forKey: Keys.customCategoryNames)
            onStatusDisplayChanged?()
        }
    }

    var isEnglish: Bool { appLanguage.isEnglish }
    var l10n: L10n { L10n(isEn: isEnglish) }

    func categoryShortName(_ cat: TaskCategory) -> String {
        if let custom = customCategoryNames[cat.rawValue]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !custom.isEmpty {
            return custom
        }
        return cat.shortName(isEn: isEnglish)
    }

    func categoryDisplayName(_ cat: TaskCategory) -> String {
        if let custom = customCategoryNames[cat.rawValue]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !custom.isEmpty {
            return custom
        }
        return cat.displayName(isEn: isEnglish)
    }

    func setCustomCategoryName(_ name: String, for cat: TaskCategory) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            customCategoryNames.removeValue(forKey: cat.rawValue)
        } else {
            customCategoryNames[cat.rawValue] = trimmed
        }
    }

    func resetCustomCategoryNames() {
        customCategoryNames = [:]
    }

    var onHotkeyPresetChanged: ((HotkeyPreset) -> Void)?
    var onStatusDisplayChanged: (() -> Void)?

    private var timer: Timer?
    private var currentDayString: String = DateFormatting.dayString(for: Date())
    private var idleBeganAt: Date?
    private var ignoredGapAnchor: Date?
    private var toastTask: DispatchWorkItem?
    private var dailyAppSeconds: [String: Int] = [:]
    private var sessionAppSeconds: [String: Int] = [:]
    private var appFlushTickCounter: Int = 0
    private var dailyAppsDirty: Bool = false

    private enum Keys {
        static let logDirectoryPath = "takt.logDirectoryPath"
        static let idleThresholdMinutes = "takt.idleThresholdMinutes"
        static let hotkeyPreset = "takt.hotkeyPreset"
        static let trackAppUsage = "takt.trackAppUsage"
        static let appLanguage = "takt.appLanguage"
        static let customCategoryNames = "takt.customCategoryNames"
    }

    init() {
        let defaultDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Documents/Takt", isDirectory: true).path
        self.logDirectoryPath = UserDefaults.standard.string(forKey: Keys.logDirectoryPath) ?? defaultDir

        let savedIdle = UserDefaults.standard.integer(forKey: Keys.idleThresholdMinutes)
        self.idleThresholdMinutes = savedIdle == 0 ? 5 : savedIdle

        let savedHotkey = UserDefaults.standard.string(forKey: Keys.hotkeyPreset) ?? HotkeyPreset.optionSpace.rawValue
        self.hotkeyPreset = HotkeyPreset(rawValue: savedHotkey) ?? .optionSpace

        if UserDefaults.standard.object(forKey: Keys.trackAppUsage) == nil {
            self.trackAppUsage = true
        } else {
            self.trackAppUsage = UserDefaults.standard.bool(forKey: Keys.trackAppUsage)
        }

        let savedLang = UserDefaults.standard.string(forKey: Keys.appLanguage) ?? AppLanguage.system.rawValue
        self.appLanguage = AppLanguage(rawValue: savedLang) ?? .system

        self.customCategoryNames = UserDefaults.standard.dictionary(forKey: Keys.customCategoryNames) as? [String: String] ?? [:]

        ensureLogDirectoryExists()
        loadTodayEntries()
        startTicker()
    }

    // MARK: - Ticker & Idle Detection

    private func startTicker() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        RunLoop.main.add(timer!, forMode: .common)
    }

    private func tick() {
        let current = Date()
        now = current

        // Midnight rollover check
        let todayStr = DateFormatting.dayString(for: current)
        if todayStr != currentDayString {
            handleMidnightRollover(newDayString: todayStr, at: current)
        }

        let anyInputType = CGEventType(rawValue: UInt32.max)!
        let idleSeconds: TimeInterval = CGEventSource.secondsSinceLastEventType(
            .combinedSessionState,
            eventType: anyInputType
        )

        // Foreground app usage tracking (only while user is active, < 60s idle)
        if trackAppUsage && idleSeconds < 60 {
            if let appName = NSWorkspace.shared.frontmostApplication?.localizedName,
               !appName.isEmpty,
               appName != "Takt" {
                dailyAppSeconds[appName, default: 0] += 1
                dailyAppsDirty = true
                if activeSession != nil {
                    sessionAppSeconds[appName, default: 0] += 1
                }
            }
            appFlushTickCounter += 1
            if appFlushTickCounter >= 60 {
                appFlushTickCounter = 0
                if dailyAppsDirty {
                    saveTodayEntries()
                    dailyAppsDirty = false
                }
            }
        }

        // Idle detection (only while a session is active and no pending prompt)
        if let session = activeSession, pendingIdlePrompt == nil, idleThresholdMinutes > 0 {
            let threshold = TimeInterval(idleThresholdMinutes * 60)

            if idleSeconds >= threshold {
                if idleBeganAt == nil {
                    let estimatedStart = current.addingTimeInterval(-idleSeconds)
                    idleBeganAt = max(session.start, estimatedStart)
                }
            } else if let began = idleBeganAt {
                // User returned!
                let awayDuration = current.timeIntervalSince(began)
                idleBeganAt = nil
                if awayDuration >= threshold {
                    pendingIdlePrompt = PendingIdlePrompt(
                        idleStart: began,
                        idleEnd: current,
                        interruptedSession: session
                    )
                }
            }
        } else {
            idleBeganAt = nil
        }

        onStatusDisplayChanged?()
    }

    private func handleMidnightRollover(newDayString: String, at now: Date) {
        if let session = activeSession {
            let calendar = Calendar.current
            let startOfToday = calendar.startOfDay(for: now)
            let endOfYesterday = startOfToday.addingTimeInterval(-1)
            if endOfYesterday > session.start {
                let yesterdayEntry = TimeEntry(
                    start: session.start,
                    end: endOfYesterday,
                    category: session.category,
                    title: session.title,
                    outcome: nil,
                    note: "",
                    appsSummary: AppUsageFormatter.topAppsSummary(sessionAppSeconds)
                )
                entries.append(yesterdayEntry)
                sessionAppSeconds.removeAll()
            }
            saveEntries(entries, appUsageSeconds: dailyAppSeconds, forDayString: currentDayString)
            activeSession = ActiveSession(start: startOfToday, category: session.category, title: session.title)
        } else if dailyAppsDirty {
            saveEntries(entries, appUsageSeconds: dailyAppSeconds, forDayString: currentDayString)
        }
        dailyAppSeconds.removeAll()
        dailyAppsDirty = false
        currentDayString = newDayString
        loadTodayEntries()
    }

    // MARK: - Core Actions

    func startTask(title: String, category: TaskCategory, previousOutcome: EntryOutcome? = nil, previousNote: String = "") {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = trimmed.isEmpty ? category.defaultTitle(isEn: isEnglish) : trimmed
        let current = Date()

        // Commit previous active session if any
        if let existing = activeSession {
            commit(session: existing, end: current, outcome: previousOutcome, note: previousNote)
        }

        pendingIdlePrompt = nil
        idleBeganAt = nil
        sessionAppSeconds.removeAll()
        activeSession = ActiveSession(start: current, category: category, title: finalTitle)
        now = current
        onStatusDisplayChanged?()
    }

    func stopCurrent(outcome: EntryOutcome? = nil, note: String = "") {
        guard let existing = activeSession else { return }
        let current = Date()
        commit(session: existing, end: current, outcome: outcome, note: note)
        activeSession = nil
        pendingIdlePrompt = nil
        idleBeganAt = nil
        now = current
        onStatusDisplayChanged?()
    }

    /// Retroactively split the last `minutes` of the currently active session into another category,
    /// then either resume the original task from now or switch to the new category.
    func splitRecent(minutes: Int, into newCategory: TaskCategory, title: String? = nil, resumeOriginal: Bool = true) {
        guard let session = activeSession else { return }
        let current = Date()
        let splitSeconds = TimeInterval(minutes * 60)
        let elapsed = current.timeIntervalSince(session.start)
        guard elapsed > 60 else {
            showToast(l10n.toastTooShortToSplit)
            return
        }

        let actualSplit = min(splitSeconds, elapsed - 30)
        let splitPoint = current.addingTimeInterval(-actualSplit)

        // 1. Save the earlier part of the original session
        if splitPoint.timeIntervalSince(session.start) >= 30 {
            let beforeEntry = TimeEntry(
                start: session.start,
                end: splitPoint,
                category: session.category,
                title: session.title,
                outcome: newCategory == .interrupt ? .interrupted : nil,
                note: ""
            )
            entries.append(beforeEntry)
        }

        // 2. Save the recent split segment
        let splitTitle = (title?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? newCategory.defaultTitle(isEn: isEnglish)
        let splitEntry = TimeEntry(
            start: splitPoint,
            end: current,
            category: newCategory,
            title: splitTitle,
            outcome: nil,
            note: l10n.noteSplit
        )
        entries.append(splitEntry)
        saveTodayEntries()

        // 3. Resume original task or stop
        if resumeOriginal {
            activeSession = ActiveSession(start: current, category: session.category, title: session.title)
            showToast(l10n.toastSplit(mins: minutes, label: newCategory.shortName(isEn: isEnglish), resumed: true))
        } else {
            activeSession = nil
            showToast(l10n.toastSplit(mins: minutes, label: newCategory.shortName(isEn: isEnglish), resumed: false))
        }
        now = current
        onStatusDisplayChanged?()
    }

    /// Resolve the idle away period prompt
    func resolveIdle(as category: TaskCategory?) {
        guard let prompt = pendingIdlePrompt else { return }
        pendingIdlePrompt = nil

        guard let targetCategory = category else {
            // Keep as original task (ignore idle)
            showToast(l10n.toastKeptOriginal)
            onStatusDisplayChanged?()
            return
        }

        let current = Date()
        let session = prompt.interruptedSession

        // 1. Before away
        if prompt.idleStart.timeIntervalSince(session.start) >= 30 {
            let before = TimeEntry(
                start: session.start,
                end: prompt.idleStart,
                category: session.category,
                title: session.title,
                outcome: targetCategory == .interrupt ? .interrupted : nil,
                note: ""
            )
            entries.append(before)
        }

        // 2. Away segment
        let away = TimeEntry(
            start: prompt.idleStart,
            end: prompt.idleEnd,
            category: targetCategory,
            title: targetCategory.defaultTitle(isEn: isEnglish),
            outcome: nil,
            note: l10n.noteIdleAuto
        )
        entries.append(away)
        saveTodayEntries()

        // 3. Continue original task from idleEnd
        if activeSession != nil {
            activeSession = ActiveSession(start: prompt.idleEnd, category: session.category, title: session.title)
        }
        now = current
        showToast(l10n.toastIdleLogged(mins: prompt.durationMinutes, label: targetCategory.shortName(isEn: isEnglish)))
        onStatusDisplayChanged?()
    }

    func updateEntry(_ updated: TimeEntry) {
        if let idx = entries.firstIndex(where: { $0.id == updated.id }) {
            entries[idx] = updated
            entries.sort { $0.start < $1.start }
            saveTodayEntries()
        }
    }

    func deleteEntry(_ entry: TimeEntry) {
        entries.removeAll { $0.id == entry.id }
        saveTodayEntries()
    }

    // MARK: - Gap & Manual Backfill

    var recentGap: (start: Date, end: Date, minutes: Int)? {
        guard activeSession == nil, pendingIdlePrompt == nil else { return nil }
        guard let lastEnd = entries.map(\.end).max() else { return nil }
        if let ignored = ignoredGapAnchor, abs(ignored.timeIntervalSince(lastEnd)) < 1 {
            return nil
        }
        let gapSeconds = now.timeIntervalSince(lastEnd)
        guard gapSeconds >= 5 * 60 else { return nil }
        let mins = Int(round(gapSeconds / 60.0))
        return (lastEnd, now, mins)
    }

    func fillRecentGap(as category: TaskCategory) {
        guard let gap = recentGap else { return }
        addManualEntry(
            start: gap.start,
            end: gap.end,
            category: category,
            title: category.defaultTitle(isEn: isEnglish),
            outcome: .done,
            note: l10n.noteBackfill
        )
        showToast(l10n.toastGapFilled(mins: gap.minutes, label: category.shortName(isEn: isEnglish)))
    }

    func ignoreRecentGap() {
        if let lastEnd = entries.map(\.end).max() {
            ignoredGapAnchor = lastEnd
        }
    }

    func addManualEntry(start: Date, end: Date, category: TaskCategory, title: String, outcome: EntryOutcome? = .done, note: String = "") {
        let validEnd = end > start ? end : start.addingTimeInterval(60)
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = trimmed.isEmpty ? category.defaultTitle(isEn: isEnglish) : trimmed
        let entry = TimeEntry(
            start: start,
            end: validEnd,
            category: category,
            title: finalTitle,
            outcome: outcome,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        entries.append(entry)
        entries.sort { $0.start < $1.start }
        ignoredGapAnchor = nil
        saveTodayEntries()
    }

    func flushOnTermination() {
        if let existing = activeSession {
            let current = Date()
            if current.timeIntervalSince(existing.start) >= 30 {
                commit(session: existing, end: current, outcome: nil, note: "")
            }
            activeSession = nil
        } else if dailyAppsDirty {
            saveTodayEntries()
            dailyAppsDirty = false
        }
    }

    private func commit(session: ActiveSession, end: Date, outcome: EntryOutcome?, note: String) {
        let elapsed = end.timeIntervalSince(session.start)
        let appsSummary = trackAppUsage ? AppUsageFormatter.topAppsSummary(sessionAppSeconds) : ""
        sessionAppSeconds.removeAll()
        // Ignore accidental < 15s clicks unless user explicitly tagged an outcome
        guard elapsed >= 15 || outcome != nil else { return }
        let entry = TimeEntry(
            start: session.start,
            end: max(end, session.start.addingTimeInterval(60)),
            category: session.category,
            title: session.title,
            outcome: outcome,
            note: note,
            appsSummary: appsSummary
        )
        entries.append(entry)
        saveTodayEntries()
    }

    // MARK: - Derived Stats & Recent Tasks

    var recentUniqueTasks: [(title: String, category: TaskCategory)] {
        var seen = Set<String>()
        var result: [(String, TaskCategory)] = []
        for entry in entries.reversed() {
            let key = "\(entry.category.rawValue)|\(entry.title)"
            if let active = activeSession, active.title == entry.title && active.category == entry.category {
                continue
            }
            if !seen.contains(key) {
                seen.insert(key)
                result.append((entry.title, entry.category))
            }
            if result.count >= 6 { break }
        }
        return result
    }

    func periodSummary(isMorning: Bool) -> [(TaskCategory, Int)] {
        var totals: [TaskCategory: Int] = [:]
        for entry in entries where entry.isMorning == isMorning {
            totals[entry.category, default: 0] += entry.durationMinutes
        }
        if let active = activeSession {
            let activeHour = Calendar.current.component(.hour, from: active.start)
            if (activeHour < 12) == isMorning {
                let mins = active.elapsedMinutes(at: now)
                if mins > 0 {
                    totals[active.category, default: 0] += mins
                }
            }
        }
        return TaskCategory.allCases.compactMap { cat in
            guard let m = totals[cat], m > 0 else { return nil }
            return (cat, m)
        }
    }

    // MARK: - Persistence & Directory

    func chooseLogDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = l10n.chooseFolderPrompt
        panel.directoryURL = URL(fileURLWithPath: logDirectoryPath, isDirectory: true)

        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url {
            logDirectoryPath = url.path
            UserDefaults.standard.set(logDirectoryPath, forKey: Keys.logDirectoryPath)
            ensureLogDirectoryExists()
            loadTodayEntries()
            showToast(l10n.toastFolderUpdated)
        }
    }

    func openLogDirectoryInFinder() {
        ensureLogDirectoryExists()
        NSWorkspace.shared.open(URL(fileURLWithPath: logDirectoryPath, isDirectory: true))
    }

    private func ensureLogDirectoryExists() {
        let url = URL(fileURLWithPath: logDirectoryPath, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    private func fileURL(forDayString dayStr: String) -> URL {
        URL(fileURLWithPath: logDirectoryPath, isDirectory: true)
            .appendingPathComponent("\(dayStr).md")
    }

    func loadTodayEntries() {
        let today = Date()
        currentDayString = DateFormatting.dayString(for: today)
        let url = fileURL(forDayString: currentDayString)
        guard let content = try? String(contentsOf: url, encoding: .utf8) else {
            entries = []
            dailyAppSeconds = [:]
            return
        }
        let parsed = MarkdownLogCodec.parseFull(content: content, day: today, customNames: customCategoryNames)
        entries = parsed.entries
        dailyAppSeconds = parsed.appUsageSeconds
    }

    private func saveTodayEntries() {
        saveEntries(entries, appUsageSeconds: dailyAppSeconds, forDayString: currentDayString)
        dailyAppsDirty = false
    }

    private func saveEntries(_ list: [TimeEntry], appUsageSeconds: [String: Int], forDayString dayStr: String) {
        ensureLogDirectoryExists()
        let day = DateFormatting.dayFormatter.date(from: dayStr) ?? Date()
        let content = MarkdownLogCodec.serialize(
            day: day,
            entries: list,
            appUsageSeconds: appUsageSeconds,
            isEn: isEnglish,
            customNames: customCategoryNames
        )
        let url = fileURL(forDayString: dayStr)
        try? content.write(to: url, atomically: true, encoding: .utf8)
    }

    // MARK: - AI Export

    func copyTodayForAI() {
        let today = Date()
        var list = entries
        if let active = activeSession, active.elapsedSeconds(at: now) >= 60 {
            list.append(TimeEntry(
                start: active.start,
                end: now,
                category: active.category,
                title: active.title,
                outcome: nil,
                note: "进行中"
            ))
        }
        let report = AIExportBuilder.buildReport(
            title: "今日 \(DateFormatting.dayString(for: today))",
            dayEntries: [(today, list)]
        )
        copyToPasteboard(report)
        showToast("已复制今日诊断包，直接粘贴给 AI")
    }

    func copyWeekForAI() {
        let calendar = Calendar.current
        let today = Date()
        var collected: [(Date, [TimeEntry])] = []

        for offset in stride(from: 6, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let dayStr = DateFormatting.dayString(for: date)
            if dayStr == currentDayString {
                var list = entries
                if let active = activeSession, active.elapsedSeconds(at: now) >= 60 {
                    list.append(TimeEntry(
                        start: active.start,
                        end: now,
                        category: active.category,
                        title: active.title,
                        outcome: nil,
                        note: "进行中"
                    ))
                }
                collected.append((date, list))
            } else {
                let url = fileURL(forDayString: dayStr)
                if let content = try? String(contentsOf: url, encoding: .utf8) {
                    let parsed = MarkdownLogCodec.parse(content: content, day: date)
                    collected.append((date, parsed))
                }
            }
        }

        let startStr = collected.first.map { DateFormatting.dayString(for: $0.0) } ?? ""
        let endStr = DateFormatting.dayString(for: today)
        let report = AIExportBuilder.buildReport(
            title: "近 7 天 (\(startStr) ~ \(endStr))",
            dayEntries: collected
        )
        copyToPasteboard(report)
        showToast("已复制近 7 天诊断包，直接粘贴给 AI")
    }

    private func copyToPasteboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    func showToast(_ message: String) {
        toastTask?.cancel()
        statusToast = message
        let task = DispatchWorkItem { [weak self] in
            self?.statusToast = nil
        }
        toastTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: task)
    }
}
