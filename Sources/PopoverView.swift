import SwiftUI

struct PopoverView: View {
    @ObservedObject var store: TimeTrackerStore
    var onQuit: () -> Void

    @State private var inputTitle: String = ""
    @State private var selectedCategory: TaskCategory = .must
    @State private var closingNote: String = ""
    @State private var showSettings: Bool = false
    @State private var showBackfillForm: Bool = false
    @State private var backfillStart: Date = Date().addingTimeInterval(-1800)
    @State private var backfillEnd: Date = Date()
    @State private var backfillCategory: TaskCategory = .interrupt
    @State private var backfillTitle: String = ""
    @State private var backfillNote: String = ""
    @State private var editingEntryId: UUID? = nil
    @State private var hoveredEntryId: UUID? = nil

    private var isEn: Bool { store.isEnglish }
    private var l10n: L10n { store.l10n }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()

            if showSettings {
                settingsView
            } else {
                mainContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .clipped()
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 6) {
            Text("Takt")
                .font(.headline)
            Text(DateFormatting.dayString(for: store.now))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)

            Spacer()

            Button {
                store.openLogDirectoryInFinder()
            } label: {
                Image(systemName: "folder")
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .help(l10n.openLogFolderHelp)

            Button {
                showSettings.toggle()
            } label: {
                Image(systemName: showSettings ? "chevron.left" : "gearshape")
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .foregroundStyle(showSettings ? .primary : .secondary)
            .help(showSettings ? l10n.backHelp : l10n.settingsHelp)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Main Content

    private var mainContent: some View {
        VStack(spacing: 0) {
            if let prompt = store.pendingIdlePrompt {
                idlePromptBanner(prompt)
                Divider()
            } else if let gap = store.recentGap {
                gapBackfillBanner(gap)
                Divider()
            }

            amPmSummarySection
            Divider()

            if let session = store.activeSession {
                activeSessionSection(session)
                Divider()
            } else if let last = store.entries.last {
                quickResumeBar(last)
                Divider()
            }

            quickStartSection
            Divider()

            todayLogSection

            if let toast = store.statusToast {
                Divider()
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                    Text(toast)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(.quaternary.opacity(0.4))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Idle Banner

    private func idlePromptBanner(_ prompt: PendingIdlePrompt) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(
                l10n.awayBanner(
                    mins: prompt.durationMinutes,
                    start: DateFormatting.timeString(for: prompt.idleStart),
                    end: DateFormatting.timeString(for: prompt.idleEnd)
                ),
                systemImage: "clock.badge.questionmark"
            )
            .font(.caption.weight(.medium))
            .foregroundStyle(.orange)

            HStack(spacing: 6) {
                Button(store.categoryShortName(.interrupt)) { store.resolveIdle(as: .interrupt) }
                Button(store.categoryShortName(.rest)) { store.resolveIdle(as: .rest) }
                Button(store.categoryShortName(.chores)) { store.resolveIdle(as: .chores) }
                Spacer()
                Button {
                    store.resolveIdle(as: nil)
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help(l10n.ignore)
            }
            .controlSize(.small)
            .buttonStyle(.bordered)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.orange.opacity(0.08))
    }

    // MARK: - Gap Backfill Banner

    private func gapBackfillBanner(_ gap: (start: Date, end: Date, minutes: Int)) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(
                l10n.gapBanner(
                    mins: gap.minutes,
                    start: DateFormatting.timeString(for: gap.start),
                    end: DateFormatting.timeString(for: gap.end)
                ),
                systemImage: "clock.arrow.circlepath"
            )
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)

            HStack(spacing: 5) {
                Button(store.categoryShortName(.interrupt)) { store.fillRecentGap(as: .interrupt) }
                Button(store.categoryShortName(.rest)) { store.fillRecentGap(as: .rest) }
                Button(store.categoryShortName(.chores)) { store.fillRecentGap(as: .chores) }
                Button(store.categoryShortName(.must)) { store.fillRecentGap(as: .must) }
                Spacer()
                Button {
                    store.ignoreRecentGap()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help(l10n.ignoreGapHelp)
            }
            .controlSize(.small)
            .buttonStyle(.bordered)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Color.primary.opacity(0.03))
    }

    // MARK: - AM / PM Summary

    private var amPmSummarySection: some View {
        VStack(alignment: .leading, spacing: 5) {
            periodRow(label: l10n.morning, items: store.periodSummary(isMorning: true))
            periodRow(label: l10n.afternoon, items: store.periodSummary(isMorning: false))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    private func periodRow(label: String, items: [(TaskCategory, Int)]) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(width: 28, alignment: .leading)

            if items.isEmpty {
                Text(l10n.noRecords)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(items, id: \.0) { cat, mins in
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(cat.color)
                                    .frame(width: 6, height: 6)
                                Text("\(store.categoryShortName(cat)) \(DurationFormat.minutes(mins))")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.primary)
                            }
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Active Session

    private func activeSessionSection(_ session: ActiveSession) -> some View {
        let elapsed = session.elapsedSeconds(at: store.now)
        let mm = Int(elapsed) / 60
        let ss = Int(elapsed) % 60
        let timerText = String(format: "%02d:%02d", mm, ss)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Circle()
                    .fill(session.category.color)
                    .frame(width: 8, height: 8)
                    .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + 3 }

                VStack(alignment: .leading, spacing: 2) {
                    Text(session.title)
                        .font(.system(.body, weight: .semibold))
                        .lineLimit(1)
                    Text(store.categoryDisplayName(session.category))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(timerText)
                    .font(.title3.monospacedDigit().weight(.medium))
                    .foregroundStyle(.primary)
            }

            TextField(l10n.notePlaceholder, text: $closingNote)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)

            HStack(spacing: 6) {
                ForEach(EntryOutcome.allCases) { outcome in
                    Button(outcome.displayName(isEn: isEn)) {
                        store.stopCurrent(outcome: outcome, note: closingNote)
                        closingNote = ""
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Spacer()

                Menu {
                    ForEach([5, 10, 15, 20, 30], id: \.self) { mins in
                        Menu(l10n.splitLastMinutes(mins)) {
                            ForEach([TaskCategory.interrupt, .rest, .chores, .want], id: \.self) { cat in
                                Button(store.categoryDisplayName(cat)) {
                                    store.splitRecent(minutes: mins, into: cat, resumeOriginal: true)
                                }
                            }
                        }
                    }
                    Divider()
                    Button(l10n.stopWithoutTag) {
                        store.stopCurrent(outcome: nil, note: closingNote)
                        closingNote = ""
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.body)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help(l10n.splitMenuHelp)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(session.category.color.opacity(0.06))
    }

    // MARK: - Quick Resume Last Task (when idle)

    private func quickResumeBar(_ last: TimeEntry) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(last.category.color)
                .frame(width: 7, height: 7)
            Text(last.title)
                .font(.callout)
                .lineLimit(1)
            Spacer()
            Button {
                store.startTask(title: last.title, category: last.category)
            } label: {
                Image(systemName: "play.fill")
                    .font(.caption)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help(l10n.resumeHelp)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    // MARK: - Quick Start

    private var quickStartSection: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                TextField(l10n.startPlaceholder, text: $inputTitle)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { startFromInput() }

                Button {
                    startFromInput()
                } label: {
                    Image(systemName: "play.fill")
                        .font(.caption)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
                .help(l10n.startHelp)
            }

            Picker("", selection: $selectedCategory) {
                ForEach(TaskCategory.allCases) { cat in
                    Text(store.categoryShortName(cat)).tag(cat)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private func startFromInput() {
        var cleaned = inputTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("- ") {
            cleaned = String(cleaned.dropFirst(2)).trimmingCharacters(in: .whitespaces)
        }
        store.startTask(title: cleaned, category: selectedCategory, previousOutcome: nil, previousNote: closingNote)
        inputTitle = ""
        closingNote = ""
    }

    // MARK: - Today Log List

    private var todayLogSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(l10n.todayLog)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                if !store.entries.isEmpty {
                    Text(l10n.entryCount(store.entries.count))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
                Spacer()
                Button {
                    if !showBackfillForm {
                        prepareBackfillDefaults()
                    }
                    showBackfillForm.toggle()
                } label: {
                    Image(systemName: showBackfillForm ? "chevron.up" : "plus")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help(showBackfillForm ? l10n.collapseBackfillHelp : l10n.addBackfillHelp)
            }
            .padding(.horizontal, 14)
            .padding(.top, 9)
            .padding(.bottom, 6)

            if showBackfillForm {
                manualBackfillForm
                Divider()
            }

            if store.entries.isEmpty {
                Text(l10n.emptyLogHint)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(store.entries.reversed()) { entry in
                            entryRow(entry)
                            if entry.id != store.entries.first?.id {
                                Divider()
                                    .padding(.leading, 28)
                            }
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
    }

    private func entryRow(_ entry: TimeEntry) -> some View {
        let isEditing = editingEntryId == entry.id
        let isHovered = hoveredEntryId == entry.id

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Circle()
                    .fill(entry.category.color)
                    .frame(width: 6, height: 6)
                    .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + 2 }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(entry.title)
                            .font(.callout)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if isHovered && !isEditing {
                            Button {
                                store.startTask(title: entry.title, category: entry.category)
                            } label: {
                                Image(systemName: "play.fill")
                                    .font(.caption2)
                            }
                            .buttonStyle(.borderless)
                            .foregroundStyle(.secondary)
                            .help(l10n.resumeHelp)
                        } else if let outcome = entry.outcome {
                            Text(outcome.displayName(isEn: isEn))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack(spacing: 6) {
                        Text("\(DateFormatting.timeString(for: entry.start))–\(DateFormatting.timeString(for: entry.end)) · \(entry.durationMinutes)m")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                        if !entry.note.isEmpty {
                            Text("· \(entry.note)")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                editingEntryId = isEditing ? nil : entry.id
            }

            if isEditing {
                EntryEditorView(
                    entry: entry,
                    isEn: isEn,
                    l10n: l10n,
                    categoryShortName: { store.categoryShortName($0) },
                    onUpdate: { store.updateEntry($0) },
                    onResume: {
                        store.startTask(title: entry.title, category: entry.category)
                        editingEntryId = nil
                    },
                    onDelete: {
                        store.deleteEntry(entry)
                        editingEntryId = nil
                    }
                )
                .id(entry.id)
                .padding(.leading, 13)
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(isHovered || isEditing ? Color.primary.opacity(0.04) : Color.clear)
        .onHover { hovering in
            hoveredEntryId = hovering ? entry.id : (hoveredEntryId == entry.id ? nil : hoveredEntryId)
        }
    }

    // MARK: - Manual Backfill Form

    private func prepareBackfillDefaults() {
        let current = Date()
        if let gap = store.recentGap {
            backfillStart = gap.start
            backfillEnd = gap.end
        } else if let lastEnd = store.entries.map(\.end).max(), current.timeIntervalSince(lastEnd) >= 60 {
            backfillStart = lastEnd
            backfillEnd = current
        } else {
            backfillStart = current.addingTimeInterval(-1800)
            backfillEnd = current
        }
        backfillTitle = ""
        backfillNote = ""
    }

    private var manualBackfillForm: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                DatePicker("", selection: $backfillStart, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .datePickerStyle(.field)
                    .controlSize(.small)
                Text("–")
                    .foregroundStyle(.secondary)
                DatePicker("", selection: $backfillEnd, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .datePickerStyle(.field)
                    .controlSize(.small)

                Spacer()

                Picker("", selection: $backfillCategory) {
                    ForEach(TaskCategory.allCases) { cat in
                        Text(store.categoryShortName(cat)).tag(cat)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .controlSize(.small)
                .frame(width: 86)
            }

            HStack(spacing: 6) {
                TextField(l10n.backfillPlaceholder, text: $backfillTitle)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.small)
                    .onSubmit { saveBackfill() }

                Button {
                    saveBackfill()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .help(l10n.save)
            }

            TextField(l10n.notePlaceholder, text: $backfillNote)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)
                .onSubmit { saveBackfill() }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.03))
    }

    private func saveBackfill() {
        let end = backfillEnd > backfillStart ? backfillEnd : backfillStart.addingTimeInterval(60)
        store.addManualEntry(
            start: backfillStart,
            end: end,
            category: backfillCategory,
            title: backfillTitle,
            outcome: .done,
            note: backfillNote
        )
        store.showToast(l10n.toastBackfillSaved)
        showBackfillForm = false
    }

    // MARK: - Settings View

    private var settingsView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(l10n.logFolderTitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Text(store.logDirectoryPath)
                            .font(.caption.monospaced())
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .foregroundStyle(.primary)

                        HStack(spacing: 8) {
                            Button(l10n.changeFolder) { store.chooseLogDirectory() }
                            Button(l10n.revealInFinder) { store.openLogDirectoryInFinder() }
                        }
                        .controlSize(.small)
                    }

                    Divider()

                    HStack {
                        Text(l10n.languageLabel)
                            .font(.callout)
                        Spacer()
                        Picker("", selection: $store.appLanguage) {
                            ForEach(AppLanguage.allCases) { lang in
                                Text(lang.displayName(englishUI: isEn)).tag(lang)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(width: 120)
                    }

                    HStack {
                        Text(l10n.globalShortcut)
                            .font(.callout)
                        Spacer()
                        Picker("", selection: $store.hotkeyPreset) {
                            ForEach(HotkeyPreset.allCases) { preset in
                                Text(preset.displayName(isEn: isEn)).tag(preset)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(width: 120)
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(l10n.idleReminder)
                                .font(.callout)
                            Spacer()
                            Picker("", selection: $store.idleThresholdMinutes) {
                                Text(l10n.off).tag(0)
                                Text(l10n.minutesOption(3)).tag(3)
                                Text(l10n.minutesOption(5)).tag(5)
                                Text(l10n.minutesOption(10)).tag(10)
                            }
                            .pickerStyle(.menu)
                            .labelsHidden()
                            .frame(width: 120)
                        }
                        Text(l10n.idleReminderDesc)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Toggle(l10n.trackAppUsageTitle, isOn: $store.trackAppUsage)
                            .font(.callout)
                        Text(l10n.trackAppUsageDesc)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text(l10n.customCategoriesTitle)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            if !store.customCategoryNames.isEmpty {
                                Button(l10n.resetDefaults) {
                                    store.resetCustomCategoryNames()
                                }
                                .buttonStyle(.borderless)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            }
                        }

                        ForEach(TaskCategory.allCases) { cat in
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(cat.color)
                                    .frame(width: 8, height: 8)
                                TextField(
                                    cat.shortName(isEn: isEn),
                                    text: Binding(
                                        get: { store.customCategoryNames[cat.rawValue] ?? "" },
                                        set: { store.setCustomCategoryName($0, for: cat) }
                                    )
                                )
                                .textFieldStyle(.roundedBorder)
                                .controlSize(.small)
                            }
                        }
                    }
                }
                .padding(14)
            }

            Divider()

            HStack {
                Text("Takt 1.0")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
                Button(l10n.quitApp) { onQuit() }
                    .controlSize(.small)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct EntryEditorView: View {
    let entry: TimeEntry
    let isEn: Bool
    let l10n: L10n
    let categoryShortName: (TaskCategory) -> String
    let onUpdate: (TimeEntry) -> Void
    let onResume: () -> Void
    let onDelete: () -> Void

    @State private var title: String
    @State private var note: String

    init(
        entry: TimeEntry,
        isEn: Bool,
        l10n: L10n,
        categoryShortName: @escaping (TaskCategory) -> String,
        onUpdate: @escaping (TimeEntry) -> Void,
        onResume: @escaping () -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.entry = entry
        self.isEn = isEn
        self.l10n = l10n
        self.categoryShortName = categoryShortName
        self.onUpdate = onUpdate
        self.onResume = onResume
        self.onDelete = onDelete
        self._title = State(initialValue: entry.title)
        self._note = State(initialValue: entry.note)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !entry.appsSummary.isEmpty {
                Label(entry.appsSummary, systemImage: "macwindow")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            TextField(l10n.taskTitlePlaceholder, text: $title)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)
                .onChange(of: title) { newVal in
                    guard newVal != entry.title else { return }
                    var copy = entry
                    copy.title = newVal
                    onUpdate(copy)
                }

            TextField(l10n.notePlaceholder, text: $note)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)
                .onChange(of: note) { newVal in
                    guard newVal != entry.note else { return }
                    var copy = entry
                    copy.note = newVal
                    onUpdate(copy)
                }

            Picker("", selection: Binding(
                get: { entry.category },
                set: { newCat in
                    var copy = entry
                    copy.category = newCat
                    onUpdate(copy)
                }
            )) {
                ForEach(TaskCategory.allCases) { cat in
                    Text(categoryShortName(cat)).tag(cat)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)

            HStack(spacing: 5) {
                ForEach(EntryOutcome.allCases) { outcome in
                    Button(outcome.displayName(isEn: isEn)) {
                        var copy = entry
                        copy.outcome = (entry.outcome == outcome) ? nil : outcome
                        onUpdate(copy)
                    }
                    .buttonStyle(.bordered)
                    .tint(entry.outcome == outcome ? .accentColor : .secondary)
                    .controlSize(.mini)
                }

                Spacer()

                Button {
                    onResume()
                } label: {
                    Image(systemName: "play.fill")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Color.accentColor)
                .help(l10n.resumeHelp)

                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Image(systemName: "trash")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.red)
                .help(l10n.deleteHelp)
            }
        }
    }
}
