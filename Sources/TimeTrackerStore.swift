import AppKit
import CoreGraphics
import Foundation
import ServiceManagement
import SwiftUI

@MainActor
final class TimeTrackerStore: ObservableObject {
    @Published var categories: [CategoryItem] = []
    @Published var selectedDate: Date = Calendar.current.startOfDay(for: Date())
    @Published var entries: [TimeEntry] = []
    @Published var activeSession: ActiveSession?
    @Published var pendingIdlePrompt: PendingIdlePrompt?
    @Published var autoDraftBlocks: [AutoDraftBlock] = []
    @Published var ongoingAutoBlock: AutoDraftBlock?
    @Published var now: Date = Date()
    @Published var statusToast: String?
    @Published var logDirectoryPath: String
    @Published var launchAtLogin: Bool = false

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
            if !trackAppUsage {
                ongoingAutoBlock = nil
            }
        }
    }
    @Published var appLanguage: AppLanguage {
        didSet {
            let wasEn = oldValue.isEnglish
            let nowEn = appLanguage.isEnglish
            UserDefaults.standard.set(appLanguage.rawValue, forKey: Keys.appLanguage)
            if wasEn != nowEn {
                syncUntouchedDefaultCategoryNames(fromEn: wasEn, toEn: nowEn)
            }
            onStatusDisplayChanged?()
        }
    }

    var isEnglish: Bool { appLanguage.isEnglish }
    var l10n: L10n { L10n(isEn: isEnglish) }

    var isViewingToday: Bool {
        Calendar.current.isDate(selectedDate, inSameDayAs: now)
    }

    var selectedDayString: String {
        DateFormatting.dayString(for: selectedDate)
    }

    var onHotkeyPresetChanged: ((HotkeyPreset) -> Void)?
    var onStatusDisplayChanged: (() -> Void)?

    private var timer: Timer?
    private var currentTodayString: String = DateFormatting.dayString(for: Date())
    private var idleBeganAt: Date?
    private var toastTask: DispatchWorkItem?
    private var dailyAppSeconds: [String: Int] = [:]
    private var viewedDayAppSeconds: [String: Int] = [:]
    private var sessionAppSeconds: [String: Int] = [:]
    private var appFlushTickCounter: Int = 0
    private var dailyAppsDirty: Bool = false

    private enum Keys {
        static let logDirectoryPath = "takt.logDirectoryPath"
        static let idleThresholdMinutes = "takt.idleThresholdMinutes"
        static let hotkeyPreset = "takt.hotkeyPreset"
        static let trackAppUsage = "takt.trackAppUsage"
        static let appLanguage = "takt.appLanguage"
        static let categoriesJSON = "takt.categoriesJSON"
        static let legacyCustomCategoryNames = "takt.customCategoryNames"
        static let pendingAutoBlocksJSON = "takt.pendingAutoBlocksJSON"
        static let pendingAutoBlocksDay = "takt.pendingAutoBlocksDay"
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

        self.categories = Self.loadCategories(isEn: self.appLanguage.isEnglish)
        self.launchAtLogin = Self.currentLaunchAtLoginState()

        ensureLogDirectoryExists()
        loadSelectedDayEntries()
        loadPendingAutoBlocks()
        startTicker()
    }

    // MARK: - Categories Management

    private static func loadCategories(isEn: Bool) -> [CategoryItem] {
        if let data = UserDefaults.standard.data(forKey: Keys.categoriesJSON),
           let decoded = try? JSONDecoder().decode([CategoryItem].self, from: data),
           !decoded.isEmpty {
            return decoded
        }
        // Smooth migration from v1.0 customCategoryNames if present
        var defaults = CategoryItem.defaults(isEn: isEn)
        if let legacyMap = UserDefaults.standard.dictionary(forKey: Keys.legacyCustomCategoryNames) as? [String: String],
           !legacyMap.isEmpty {
            let legacyKeyById: [String: String] = [
                "must": "必须做",
                "want": "想做",
                "interrupt": "沟通打断",
                "chores": "杂务",
                "rest": "休息摸鱼"
            ]
            for i in defaults.indices {
                if let oldKey = legacyKeyById[defaults[i].id],
                   let custom = legacyMap[oldKey]?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !custom.isEmpty {
                    defaults[i].name = custom
                }
            }
        }
        return defaults
    }

    private func persistCategories() {
        if let data = try? JSONEncoder().encode(categories) {
            UserDefaults.standard.set(data, forKey: Keys.categoriesJSON)
        }
        onStatusDisplayChanged?()
    }

    private func syncUntouchedDefaultCategoryNames(fromEn: Bool, toEn: Bool) {
        let oldDefaults = CategoryItem.defaults(isEn: fromEn)
        let newDefaults = CategoryItem.defaults(isEn: toEn)
        var changed = false
        for idx in categories.indices {
            let id = categories[idx].id
            if let oldDef = oldDefaults.first(where: { $0.id == id }),
               let newDef = newDefaults.first(where: { $0.id == id }),
               categories[idx].name == oldDef.name {
                categories[idx].name = newDef.name
                changed = true
            }
        }
        if changed {
            persistCategories()
        }
    }

    func category(for id: String) -> CategoryItem? {
        categories.first(where: { $0.id == id })
    }

    func color(forCategoryId id: String) -> Color {
        category(for: id)?.color ?? CategoryColor.gray.color
    }

    func nsColor(forCategoryId id: String) -> NSColor {
        category(for: id)?.nsColor ?? CategoryColor.gray.nsColor
    }

    func displayName(forCategoryId id: String, fallback: String) -> String {
        category(for: id)?.name ?? fallback
    }

    func addCategory() {
        guard categories.count < 6 else { return }
        let usedColors = Set(categories.map(\.colorKey))
        let pickColor = CategoryColor.allCases.first(where: { !usedColors.contains($0) }) ?? .amber
        let item = CategoryItem(
            id: UUID().uuidString,
            name: l10n.newCategoryDefault,
            colorKey: pickColor
        )
        categories.append(item)
        persistCategories()
    }

    func removeCategory(id: String) {
        guard categories.count > 1 else { return }
        categories.removeAll { $0.id == id }
        persistCategories()
    }

    func updateCategoryName(id: String, name: String) {
        guard let idx = categories.firstIndex(where: { $0.id == id }) else { return }
        categories[idx].name = name
        persistCategories()
    }

    func cycleCategoryColor(id: String) {
        guard let idx = categories.firstIndex(where: { $0.id == id }) else { return }
        categories[idx].colorKey = categories[idx].colorKey.next
        persistCategories()
    }

    func resetCategoriesToDefault() {
        categories = CategoryItem.defaults(isEn: isEnglish)
        persistCategories()
    }

    // MARK: - Launch at Login

    private static func currentLaunchAtLoginState() -> Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return false
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        guard #available(macOS 13.0, *) else { return }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
        } catch {
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
            showToast(l10n.toastLoginItemFailed)
        }
    }

    // MARK: - Date Navigation

    func goToPreviousDay() {
        if let prev = Calendar.current.date(byAdding: .day, value: -1, to: selectedDate) {
            selectedDate = Calendar.current.startOfDay(for: prev)
            loadSelectedDayEntries()
        }
    }

    func goToNextDay() {
        guard !isViewingToday else { return }
        if let next = Calendar.current.date(byAdding: .day, value: 1, to: selectedDate) {
            let todayStart = Calendar.current.startOfDay(for: now)
            selectedDate = min(Calendar.current.startOfDay(for: next), todayStart)
            loadSelectedDayEntries()
        }
    }

    func goToToday() {
        selectedDate = Calendar.current.startOfDay(for: now)
        loadSelectedDayEntries()
    }

    // MARK: - Ticker, Auto-Capture Blocks & Idle Detection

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
        if todayStr != currentTodayString {
            handleMidnightRollover(newDayString: todayStr, at: current)
        }

        let anyInputType = CGEventType(rawValue: UInt32.max)!
        let idleSeconds: TimeInterval = CGEventSource.secondsSinceLastEventType(
            .combinedSessionState,
            eventType: anyInputType
        )

        // Foreground app usage & automatic time-block capture (Plan B)
        if trackAppUsage {
            let frontApp = NSWorkspace.shared.frontmostApplication?.localizedName
            let validApp = (frontApp != nil && !frontApp!.isEmpty && frontApp != "Takt") ? frontApp : nil

            if idleSeconds < 60 {
                if let appName = validApp {
                    dailyAppSeconds[appName, default: 0] += 1
                    dailyAppsDirty = true
                    if activeSession != nil {
                        sessionAppSeconds[appName, default: 0] += 1
                    }
                }

                // Auto-capture active block whenever no manual timer is running
                if activeSession == nil {
                    if var block = ongoingAutoBlock {
                        block.end = current
                        if let appName = validApp {
                            block.appSeconds[appName, default: 0] += 1
                        }
                        ongoingAutoBlock = block

                        // Split automatically at 35 minutes so blocks stay clean and scannable
                        if current.timeIntervalSince(block.start) >= 35 * 60 {
                            finalizeOngoingAutoBlock(minDurationSeconds: 180)
                        }
                    } else {
                        var initialApps: [String: Int] = [:]
                        if let appName = validApp {
                            initialApps[appName] = 1
                        }
                        ongoingAutoBlock = AutoDraftBlock(start: current, end: current, appSeconds: initialApps)
                    }
                }

                appFlushTickCounter += 1
                if appFlushTickCounter >= 60 {
                    appFlushTickCounter = 0
                    if dailyAppsDirty {
                        saveTodayAppUsage()
                        dailyAppsDirty = false
                    }
                }
            } else {
                // If user goes idle for >= 4 minutes (or idleThresholdMinutes), close current auto block
                let autoCutThreshold = TimeInterval(max(3, idleThresholdMinutes > 0 ? idleThresholdMinutes : 5) * 60)
                if activeSession == nil, ongoingAutoBlock != nil, idleSeconds >= autoCutThreshold {
                    finalizeOngoingAutoBlock(minDurationSeconds: 180)
                }
            }
        }

        // Manual-session idle detection
        if let session = activeSession, pendingIdlePrompt == nil, idleThresholdMinutes > 0 {
            let threshold = TimeInterval(idleThresholdMinutes * 60)
            if idleSeconds >= threshold {
                if idleBeganAt == nil {
                    let estimatedStart = current.addingTimeInterval(-idleSeconds)
                    idleBeganAt = max(session.start, estimatedStart)
                }
            } else if let began = idleBeganAt {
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

    private func finalizeOngoingAutoBlock(minDurationSeconds: TimeInterval = 180) {
        guard let block = ongoingAutoBlock else { return }
        ongoingAutoBlock = nil
        let duration = block.end.timeIntervalSince(block.start)
        guard duration >= minDurationSeconds else { return }
        autoDraftBlocks.append(block)
        persistPendingAutoBlocks()
    }

    private func handleMidnightRollover(newDayString: String, at now: Date) {
        let wasViewingOldToday = (DateFormatting.dayString(for: selectedDate) == currentTodayString)

        finalizeOngoingAutoBlock(minDurationSeconds: 180)
        autoDraftBlocks.removeAll()
        persistPendingAutoBlocks()

        if let session = activeSession {
            let calendar = Calendar.current
            let startOfToday = calendar.startOfDay(for: now)
            let endOfYesterday = startOfToday.addingTimeInterval(-1)
            if endOfYesterday > session.start {
                let yesterdayEntry = TimeEntry(
                    start: session.start,
                    end: endOfYesterday,
                    categoryId: session.categoryId,
                    categoryName: session.categoryName,
                    title: session.title,
                    outcome: nil,
                    note: "",
                    appsSummary: AppUsageFormatter.topAppsSummary(sessionAppSeconds)
                )
                appendEntryToDay(yesterdayEntry, dayString: currentTodayString, overrideAppSeconds: dailyAppSeconds)
                sessionAppSeconds.removeAll()
            }
            activeSession = ActiveSession(
                start: startOfToday,
                categoryId: session.categoryId,
                categoryName: session.categoryName,
                title: session.title
            )
        } else if dailyAppsDirty {
            saveTodayAppUsage()
        }

        dailyAppSeconds.removeAll()
        dailyAppsDirty = false
        currentTodayString = newDayString

        if wasViewingOldToday {
            selectedDate = Calendar.current.startOfDay(for: now)
        }
        loadSelectedDayEntries()
    }

    // MARK: - Core Actions

    func startTask(title: String, category: CategoryItem, previousOutcome: EntryOutcome? = nil, previousNote: String = "") {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = trimmed.isEmpty ? category.name : trimmed
        let current = Date()

        // Preserve any ongoing auto-captured active time >= 3 minutes before starting manual task
        finalizeOngoingAutoBlock(minDurationSeconds: 180)

        if let existing = activeSession {
            commit(session: existing, end: current, outcome: previousOutcome, note: previousNote)
        }

        pendingIdlePrompt = nil
        idleBeganAt = nil
        sessionAppSeconds.removeAll()
        activeSession = ActiveSession(
            start: current,
            categoryId: category.id,
            categoryName: category.name,
            title: finalTitle
        )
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

    func splitRecent(minutes: Int, into newCategory: CategoryItem, title: String? = nil, resumeOriginal: Bool = true) {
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

        if splitPoint.timeIntervalSince(session.start) >= 30 {
            let beforeEntry = TimeEntry(
                start: session.start,
                end: splitPoint,
                categoryId: session.categoryId,
                categoryName: session.categoryName,
                title: session.title,
                outcome: newCategory.id == "interrupt" ? .interrupted : nil,
                note: ""
            )
            appendEntryToDay(beforeEntry, dayString: currentTodayString)
        }

        let splitTitle = (title?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? newCategory.name
        let splitEntry = TimeEntry(
            start: splitPoint,
            end: current,
            categoryId: newCategory.id,
            categoryName: newCategory.name,
            title: splitTitle,
            outcome: nil,
            note: l10n.noteSplit
        )
        appendEntryToDay(splitEntry, dayString: currentTodayString)

        if resumeOriginal {
            activeSession = ActiveSession(
                start: current,
                categoryId: session.categoryId,
                categoryName: session.categoryName,
                title: session.title
            )
            showToast(l10n.toastSplit(mins: minutes, label: newCategory.name, resumed: true))
        } else {
            activeSession = nil
            showToast(l10n.toastSplit(mins: minutes, label: newCategory.name, resumed: false))
        }
        now = current
        onStatusDisplayChanged?()
    }

    func resolveIdle(as category: CategoryItem?) {
        guard let prompt = pendingIdlePrompt else { return }
        pendingIdlePrompt = nil

        guard let targetCategory = category else {
            showToast(l10n.toastKeptOriginal)
            onStatusDisplayChanged?()
            return
        }

        let current = Date()
        let session = prompt.interruptedSession

        if prompt.idleStart.timeIntervalSince(session.start) >= 30 {
            let before = TimeEntry(
                start: session.start,
                end: prompt.idleStart,
                categoryId: session.categoryId,
                categoryName: session.categoryName,
                title: session.title,
                outcome: targetCategory.id == "interrupt" ? .interrupted : nil,
                note: ""
            )
            appendEntryToDay(before, dayString: currentTodayString)
        }

        let away = TimeEntry(
            start: prompt.idleStart,
            end: prompt.idleEnd,
            categoryId: targetCategory.id,
            categoryName: targetCategory.name,
            title: targetCategory.name,
            outcome: nil,
            note: l10n.noteIdleAuto
        )
        appendEntryToDay(away, dayString: currentTodayString)

        if activeSession != nil {
            activeSession = ActiveSession(
                start: prompt.idleEnd,
                categoryId: session.categoryId,
                categoryName: session.categoryName,
                title: session.title
            )
        }
        now = current
        showToast(l10n.toastIdleLogged(mins: prompt.durationMinutes, label: targetCategory.name))
        onStatusDisplayChanged?()
    }

    // MARK: - Plan B Auto-Captured Block Actions

    /// All claimable auto blocks (completed blocks + currently ongoing block if >= 2 minutes)
    var visibleAutoBlocks: [(block: AutoDraftBlock, isOngoing: Bool)] {
        var list: [(AutoDraftBlock, Bool)] = autoDraftBlocks.reversed().map { ($0, false) }
        if let ongoing = ongoingAutoBlock, ongoing.end.timeIntervalSince(ongoing.start) >= 120 {
            list.insert((ongoing, true), at: 0)
        }
        return list
    }

    func claimAutoBlock(id: UUID, as category: CategoryItem) {
        let block: AutoDraftBlock
        if let ongoing = ongoingAutoBlock, ongoing.id == id {
            block = ongoing
            ongoingAutoBlock = nil
        } else if let idx = autoDraftBlocks.firstIndex(where: { $0.id == id }) {
            block = autoDraftBlocks.remove(at: idx)
            persistPendingAutoBlocks()
        } else {
            return
        }

        let suggestedTitle = block.primaryAppName ?? category.name
        let entry = TimeEntry(
            start: block.start,
            end: max(block.end, block.start.addingTimeInterval(60)),
            categoryId: category.id,
            categoryName: category.name,
            title: suggestedTitle,
            outcome: .done,
            note: "",
            appsSummary: block.appsSummary
        )
        appendEntryToDay(entry, dayString: currentTodayString)
        showToast(l10n.toastClaimedAuto(mins: block.durationMinutes, label: category.name))
    }

    func dismissAutoBlock(id: UUID) {
        if let ongoing = ongoingAutoBlock, ongoing.id == id {
            ongoingAutoBlock = nil
            return
        }
        autoDraftBlocks.removeAll { $0.id == id }
        persistPendingAutoBlocks()
    }

    // MARK: - Entry CRUD (operates on selectedDate)

    func updateEntry(_ updated: TimeEntry) {
        if let idx = entries.firstIndex(where: { $0.id == updated.id }) {
            entries[idx] = updated
            entries.sort { $0.start < $1.start }
            saveSelectedDayEntries()
        }
    }

    func deleteEntry(_ entry: TimeEntry) {
        entries.removeAll { $0.id == entry.id }
        saveSelectedDayEntries()
    }

    func addManualEntry(start: Date, end: Date, category: CategoryItem, title: String, outcome: EntryOutcome? = .done, note: String = "") {
        let calendar = Calendar.current
        // Anchor start/end onto selectedDate's year/month/day
        let anchoredStart = anchor(timeFrom: start, ontoDay: selectedDate, calendar: calendar)
        var anchoredEnd = anchor(timeFrom: end, ontoDay: selectedDate, calendar: calendar)
        if anchoredEnd <= anchoredStart {
            anchoredEnd = anchoredStart.addingTimeInterval(60)
        }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = trimmed.isEmpty ? category.name : trimmed

        let entry = TimeEntry(
            start: anchoredStart,
            end: anchoredEnd,
            categoryId: category.id,
            categoryName: category.name,
            title: finalTitle,
            outcome: outcome,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        entries.append(entry)
        entries.sort { $0.start < $1.start }
        saveSelectedDayEntries()
    }

    private func anchor(timeFrom time: Date, ontoDay day: Date, calendar: Calendar) -> Date {
        let d = calendar.dateComponents([.year, .month, .day], from: day)
        let t = calendar.dateComponents([.hour, .minute], from: time)
        var merged = DateComponents()
        merged.year = d.year
        merged.month = d.month
        merged.day = d.day
        merged.hour = t.hour
        merged.minute = t.minute
        merged.second = 0
        return calendar.date(from: merged) ?? time
    }

    func flushOnTermination() {
        finalizeOngoingAutoBlock(minDurationSeconds: 180)
        if let existing = activeSession {
            let current = Date()
            if current.timeIntervalSince(existing.start) >= 30 {
                commit(session: existing, end: current, outcome: nil, note: "")
            }
            activeSession = nil
        } else if dailyAppsDirty {
            saveTodayAppUsage()
            dailyAppsDirty = false
        }
    }

    private func commit(session: ActiveSession, end: Date, outcome: EntryOutcome?, note: String) {
        let elapsed = end.timeIntervalSince(session.start)
        let appsSummary = trackAppUsage ? AppUsageFormatter.topAppsSummary(sessionAppSeconds) : ""
        sessionAppSeconds.removeAll()
        guard elapsed >= 15 || outcome != nil else { return }
        let entry = TimeEntry(
            start: session.start,
            end: max(end, session.start.addingTimeInterval(60)),
            categoryId: session.categoryId,
            categoryName: session.categoryName,
            title: session.title,
            outcome: outcome,
            note: note,
            appsSummary: appsSummary
        )
        appendEntryToDay(entry, dayString: currentTodayString)
    }

    // MARK: - Summary Breakdown (Day / AM / PM)

    struct CategoryStat: Identifiable {
        var id: String
        var name: String
        var color: Color
        var minutes: Int
    }

    func summaryStats(scope: SummaryScope) -> (totalMinutes: Int, items: [CategoryStat]) {
        var totalsById: [String: (name: String, mins: Int)] = [:]

        func matchesScope(_ date: Date) -> Bool {
            let hour = Calendar.current.component(.hour, from: date)
            switch scope {
            case .all: return true
            case .morning: return hour < 12
            case .afternoon: return hour >= 12
            }
        }

        for entry in entries where matchesScope(entry.start) {
            let existing = totalsById[entry.categoryId]?.mins ?? 0
            let name = displayName(forCategoryId: entry.categoryId, fallback: entry.categoryName)
            totalsById[entry.categoryId] = (name, existing + entry.durationMinutes)
        }

        if isViewingToday, let active = activeSession, matchesScope(active.start) {
            let mins = active.elapsedMinutes(at: now)
            if mins > 0 {
                let existing = totalsById[active.categoryId]?.mins ?? 0
                let name = displayName(forCategoryId: active.categoryId, fallback: active.categoryName)
                totalsById[active.categoryId] = (name, existing + mins)
            }
        }

        var ordered: [CategoryStat] = []
        var consumedIds = Set<String>()

        for cat in categories {
            if let hit = totalsById[cat.id], hit.mins > 0 {
                ordered.append(CategoryStat(id: cat.id, name: cat.name, color: cat.color, minutes: hit.mins))
                consumedIds.insert(cat.id)
            }
        }
        // Any legacy/removed category present in historical entries
        for (id, info) in totalsById where !consumedIds.contains(id) && info.mins > 0 {
            ordered.append(CategoryStat(id: id, name: info.name, color: CategoryColor.gray.color, minutes: info.mins))
        }

        let total = ordered.reduce(0) { $0 + $1.minutes }
        return (total, ordered)
    }

    // MARK: - Persistence & Folder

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
            loadSelectedDayEntries()
            showToast(l10n.toastFolderUpdated)
        }
    }

    func openLogDirectoryInFinder() {
        ensureLogDirectoryExists()
        NSWorkspace.shared.open(URL(fileURLWithPath: logDirectoryPath, isDirectory: true))
    }

    func copyRecent7DaysMarkdown() {
        // Ensure today's latest app usage is flushed first
        if dailyAppsDirty {
            saveTodayAppUsage()
            dailyAppsDirty = false
        }

        let calendar = Calendar.current
        let today = Date()
        var chunks: [String] = []

        for offset in stride(from: 6, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let dayStr = DateFormatting.dayString(for: date)
            let url = fileURL(forDayString: dayStr)
            if let content = try? String(contentsOf: url, encoding: .utf8) {
                let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    chunks.append(trimmed)
                }
            }
        }

        guard !chunks.isEmpty else {
            showToast(l10n.toastNoRecentLogs)
            return
        }

        let joined = chunks.joined(separator: "\n\n---\n\n")
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(joined, forType: .string)
        showToast(l10n.toastCopied7Days)
    }

    private func ensureLogDirectoryExists() {
        let url = URL(fileURLWithPath: logDirectoryPath, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    private func fileURL(forDayString dayStr: String) -> URL {
        URL(fileURLWithPath: logDirectoryPath, isDirectory: true)
            .appendingPathComponent("\(dayStr).md")
    }

    func loadSelectedDayEntries() {
        let dayStr = DateFormatting.dayString(for: selectedDate)
        let url = fileURL(forDayString: dayStr)
        if let content = try? String(contentsOf: url, encoding: .utf8) {
            let parsed = MarkdownLogCodec.parseFull(content: content, day: selectedDate, categories: categories)
            entries = parsed.entries
            viewedDayAppSeconds = parsed.appUsageSeconds
            if dayStr == currentTodayString {
                dailyAppSeconds = parsed.appUsageSeconds
            }
        } else {
            entries = []
            viewedDayAppSeconds = [:]
            if dayStr == currentTodayString {
                dailyAppSeconds = [:]
            }
        }
    }

    private func saveSelectedDayEntries() {
        let dayStr = DateFormatting.dayString(for: selectedDate)
        let appMap = (dayStr == currentTodayString) ? dailyAppSeconds : viewedDayAppSeconds
        saveEntries(entries, appUsageSeconds: appMap, forDayString: dayStr)
        if dayStr == currentTodayString {
            dailyAppsDirty = false
        }
    }

    private func appendEntryToDay(_ entry: TimeEntry, dayString: String, overrideAppSeconds: [String: Int]? = nil) {
        if dayString == DateFormatting.dayString(for: selectedDate) {
            entries.append(entry)
            entries.sort { $0.start < $1.start }
            let apps = overrideAppSeconds ?? ((dayString == currentTodayString) ? dailyAppSeconds : viewedDayAppSeconds)
            saveEntries(entries, appUsageSeconds: apps, forDayString: dayString)
            if dayString == currentTodayString { dailyAppsDirty = false }
        } else {
            // Viewing a past day while recording to today: read-append-write target day safely
            let targetDate = DateFormatting.dayFormatter.date(from: dayString) ?? Date()
            let url = fileURL(forDayString: dayString)
            var list: [TimeEntry] = []
            var apps = overrideAppSeconds ?? dailyAppSeconds
            if let content = try? String(contentsOf: url, encoding: .utf8) {
                let parsed = MarkdownLogCodec.parseFull(content: content, day: targetDate, categories: categories)
                list = parsed.entries
                if overrideAppSeconds == nil && dayString != currentTodayString {
                    apps = parsed.appUsageSeconds
                }
            }
            list.append(entry)
            list.sort { $0.start < $1.start }
            saveEntries(list, appUsageSeconds: apps, forDayString: dayString)
        }
    }

    private func saveTodayAppUsage() {
        if DateFormatting.dayString(for: selectedDate) == currentTodayString {
            saveEntries(entries, appUsageSeconds: dailyAppSeconds, forDayString: currentTodayString)
        } else {
            let todayDate = DateFormatting.dayFormatter.date(from: currentTodayString) ?? Date()
            let url = fileURL(forDayString: currentTodayString)
            var list: [TimeEntry] = []
            if let content = try? String(contentsOf: url, encoding: .utf8) {
                list = MarkdownLogCodec.parseFull(content: content, day: todayDate, categories: categories).entries
            }
            saveEntries(list, appUsageSeconds: dailyAppSeconds, forDayString: currentTodayString)
        }
    }

    private func saveEntries(_ list: [TimeEntry], appUsageSeconds: [String: Int], forDayString dayStr: String) {
        ensureLogDirectoryExists()
        let day = DateFormatting.dayFormatter.date(from: dayStr) ?? Date()
        let content = MarkdownLogCodec.serialize(
            day: day,
            entries: list,
            appUsageSeconds: appUsageSeconds,
            isEn: isEnglish,
            categories: categories
        )
        let url = fileURL(forDayString: dayStr)
        try? content.write(to: url, atomically: true, encoding: .utf8)
    }

    private func loadPendingAutoBlocks() {
        let savedDay = UserDefaults.standard.string(forKey: Keys.pendingAutoBlocksDay)
        guard savedDay == currentTodayString,
              let data = UserDefaults.standard.data(forKey: Keys.pendingAutoBlocksJSON),
              let decoded = try? JSONDecoder().decode([AutoDraftBlock].self, from: data) else {
            autoDraftBlocks = []
            return
        }
        autoDraftBlocks = decoded
    }

    private func persistPendingAutoBlocks() {
        UserDefaults.standard.set(currentTodayString, forKey: Keys.pendingAutoBlocksDay)
        if let data = try? JSONEncoder().encode(autoDraftBlocks) {
            UserDefaults.standard.set(data, forKey: Keys.pendingAutoBlocksJSON)
        }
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
