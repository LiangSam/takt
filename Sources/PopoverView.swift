import SwiftUI

struct PopoverView: View {
    @ObservedObject var store: TimeTrackerStore
    var onQuit: () -> Void

    @State private var inputTitle: String = ""
    @State private var selectedCategoryId: String = "must"
    @State private var closingNote: String = ""
    @State private var summaryScope: SummaryScope = .all
    @State private var showSettings: Bool = false
    @State private var showBackfillForm: Bool = false
    @State private var backfillStart: Date = Date().addingTimeInterval(-1800)
    @State private var backfillEnd: Date = Date()
    @State private var backfillCategoryId: String = "must"
    @State private var backfillTitle: String = ""
    @State private var backfillNote: String = ""
    @State private var editingEntryId: UUID? = nil
    @State private var hoveredEntryId: UUID? = nil

    private var isEn: Bool { store.isEnglish }
    private var l10n: L10n { store.l10n }

    private var resolvedSelectedCategory: CategoryItem {
        store.category(for: selectedCategoryId) ?? store.categories.first ?? CategoryItem.defaults(isEn: isEn)[0]
    }

    private var resolvedBackfillCategory: CategoryItem {
        store.category(for: backfillCategoryId) ?? store.categories.first ?? CategoryItem.defaults(isEn: isEn)[0]
    }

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
        .onAppear {
            syncSelectedCategoryIds()
        }
        .onChange(of: store.categories) { _ in
            syncSelectedCategoryIds()
        }
    }

    private func syncSelectedCategoryIds() {
        if store.category(for: selectedCategoryId) == nil, let first = store.categories.first {
            selectedCategoryId = first.id
        }
        if store.category(for: backfillCategoryId) == nil, let first = store.categories.first {
            backfillCategoryId = first.id
        }
    }

    // MARK: - Header (No folder icon, clean date navigation + single settings button)

    private var headerBar: some View {
        HStack(spacing: 6) {
            Text("Takt")
                .font(.headline)

            if !showSettings {
                HStack(spacing: 3) {
                    Button {
                        editingEntryId = nil
                        store.goToPreviousDay()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.caption2.weight(.semibold))
                            .frame(width: 16, height: 18)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .help(l10n.prevDayHelp)

                    Text(store.selectedDayString)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)

                    Button {
                        editingEntryId = nil
                        store.goToNextDay()
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .frame(width: 16, height: 18)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(store.isViewingToday ? .quaternary : .secondary)
                    .disabled(store.isViewingToday)
                    .help(l10n.nextDayHelp)

                    if !store.isViewingToday {
                        Button(l10n.backToToday) {
                            editingEntryId = nil
                            store.goToToday()
                        }
                        .buttonStyle(.borderless)
                        .font(.caption2)
                        .foregroundStyle(Color.accentColor)
                        .padding(.leading, 2)
                    }
                }
            }

            Spacer()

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
            }

            timelineSummarySection
            Divider()

            if let session = store.activeSession {
                activeSessionSection(session)
                Divider()
            }

            if store.isViewingToday {
                quickStartSection
                Divider()
            }

            logAndAutoBlocksSection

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

            HStack(spacing: 5) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(store.categories) { cat in
                            Button(cat.name) {
                                store.resolveIdle(as: cat)
                            }
                            .controlSize(.small)
                            .buttonStyle(.bordered)
                        }
                    }
                }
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
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.orange.opacity(0.08))
    }

    // MARK: - Compact Color Timeline Bar Summary (Day / AM / PM)

    private var timelineSummarySection: some View {
        let stats = store.summaryStats(scope: summaryScope)

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 10) {
                ForEach(SummaryScope.allCases) { scope in
                    Button(scope.label(isEn: isEn)) {
                        summaryScope = scope
                    }
                    .buttonStyle(.borderless)
                    .font(.caption.weight(summaryScope == scope ? .semibold : .regular))
                    .foregroundStyle(summaryScope == scope ? .primary : .secondary)
                }

                Spacer()

                Text(stats.totalMinutes > 0 ? DurationFormat.minutes(stats.totalMinutes) : l10n.noRecords)
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(stats.totalMinutes > 0 ? .primary : .tertiary)
            }

            // Sleek proportional color bar
            GeometryReader { geo in
                if stats.totalMinutes > 0 {
                    let gap: CGFloat = 2
                    let totalGap = gap * CGFloat(max(0, stats.items.count - 1))
                    let usableWidth = max(0, geo.size.width - totalGap)
                    HStack(spacing: gap) {
                        ForEach(stats.items) { item in
                            let ratio = CGFloat(item.minutes) / CGFloat(stats.totalMinutes)
                            RoundedRectangle(cornerRadius: 2.5)
                                .fill(item.color)
                                .frame(width: max(4, usableWidth * ratio), height: 5)
                        }
                    }
                } else {
                    RoundedRectangle(cornerRadius: 2.5)
                        .fill(Color.primary.opacity(0.08))
                        .frame(height: 5)
                }
            }
            .frame(height: 5)

            if !stats.items.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(stats.items) { item in
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(item.color)
                                    .frame(width: 6, height: 6)
                                Text("\(item.name) \(DurationFormat.minutes(item.minutes))")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    // MARK: - Active Session

    private func activeSessionSection(_ session: ActiveSession) -> some View {
        let elapsed = session.elapsedSeconds(at: store.now)
        let mm = Int(elapsed) / 60
        let ss = Int(elapsed) % 60
        let timerText = String(format: "%02d:%02d", mm, ss)
        let sessionColor = store.color(forCategoryId: session.categoryId)
        let sessionCatName = store.displayName(forCategoryId: session.categoryId, fallback: session.categoryName)

        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Circle()
                    .fill(sessionColor)
                    .frame(width: 8, height: 8)
                    .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + 3 }

                VStack(alignment: .leading, spacing: 1) {
                    Text(session.title)
                        .font(.system(.body, weight: .semibold))
                        .lineLimit(1)
                    Text(sessionCatName)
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
                            ForEach(store.categories) { cat in
                                Button(cat.name) {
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
        .padding(.vertical, 11)
        .background(sessionColor.opacity(0.06))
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

            if store.categories.count > 1 {
                Picker("", selection: $selectedCategoryId) {
                    ForEach(store.categories) { cat in
                        Text(cat.name).tag(cat.id)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func startFromInput() {
        var cleaned = inputTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("- ") {
            cleaned = String(cleaned.dropFirst(2)).trimmingCharacters(in: .whitespaces)
        }
        store.startTask(
            title: cleaned,
            category: resolvedSelectedCategory,
            previousOutcome: nil,
            previousNote: closingNote
        )
        inputTitle = ""
        closingNote = ""
    }

    // MARK: - Auto-Captured Blocks + Daily Log List

    private var logAndAutoBlocksSection: some View {
        let autoBlocks = store.isViewingToday ? store.visibleAutoBlocks : []

        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(l10n.logTitle(isToday: store.isViewingToday))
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

            if autoBlocks.isEmpty && store.entries.isEmpty {
                Text(l10n.emptyLogHint)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 26)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        // Plan B: Pending auto-captured active blocks waiting for 1-click categorization
                        if !autoBlocks.isEmpty {
                            ForEach(autoBlocks, id: \.block.id) { item in
                                autoBlockRow(block: item.block, isOngoing: item.isOngoing)
                                Divider()
                                    .padding(.leading, 28)
                            }
                        }

                        // Confirmed entries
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

    private func autoBlockRow(block: AutoDraftBlock, isOngoing: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                Circle()
                    .strokeBorder(Color.secondary.opacity(0.6), style: StrokeStyle(lineWidth: 1.2, dash: [2, 2]))
                    .frame(width: 7, height: 7)

                Text("\(DateFormatting.timeString(for: block.start))–\(DateFormatting.timeString(for: block.end)) · \(block.durationMinutes)m")
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(.primary)

                if isOngoing {
                    Text(l10n.autoBlockActiveHint)
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }

                Spacer()

                Button {
                    store.dismissAutoBlock(id: block.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption2)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help(l10n.dismissBlockHelp)
            }

            if !block.appsSummary.isEmpty {
                Label(block.appsSummary, systemImage: "macwindow")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.leading, 14)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    ForEach(store.categories) { cat in
                        Button {
                            store.claimAutoBlock(id: block.id, as: cat)
                        } label: {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(cat.color)
                                    .frame(width: 5, height: 5)
                                Text(cat.name)
                                    .font(.caption2)
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }
            }
            .padding(.leading, 14)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.025))
    }

    private func entryRow(_ entry: TimeEntry) -> some View {
        let isEditing = editingEntryId == entry.id
        let isHovered = hoveredEntryId == entry.id
        let dotColor = store.color(forCategoryId: entry.categoryId)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Circle()
                    .fill(dotColor)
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
                                let cat = store.category(for: entry.categoryId) ?? resolvedSelectedCategory
                                store.startTask(title: entry.title, category: cat)
                                if !store.isViewingToday { store.goToToday() }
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
                    categories: store.categories,
                    isEn: isEn,
                    l10n: l10n,
                    onUpdate: { store.updateEntry($0) },
                    onResume: {
                        let cat = store.category(for: entry.categoryId) ?? resolvedSelectedCategory
                        store.startTask(title: entry.title, category: cat)
                        if !store.isViewingToday { store.goToToday() }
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
        if store.isViewingToday, let lastEnd = store.entries.map(\.end).max(), current.timeIntervalSince(lastEnd) >= 60 {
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

                Picker("", selection: $backfillCategoryId) {
                    ForEach(store.categories) { cat in
                        Text(cat.name).tag(cat.id)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .controlSize(.small)
                .frame(width: 90)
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
        store.addManualEntry(
            start: backfillStart,
            end: backfillEnd,
            category: resolvedBackfillCategory,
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
                    // Folder & export
                    VStack(alignment: .leading, spacing: 6) {
                        Text(l10n.logFolderTitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Text(store.logDirectoryPath)
                            .font(.caption.monospaced())
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .foregroundStyle(.primary)

                        HStack(spacing: 6) {
                            Button(l10n.changeFolder) { store.chooseLogDirectory() }
                            Button(l10n.revealInFinder) { store.openLogDirectoryInFinder() }
                            Spacer()
                            Button(l10n.copyRecent7Days) { store.copyRecent7DaysMarkdown() }
                        }
                        .controlSize(.small)
                    }

                    Divider()

                    // Custom dynamic categories (add / remove / rename / recolor)
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text(l10n.customCategoriesTitle)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button(l10n.resetDefaults) {
                                store.resetCategoriesToDefault()
                            }
                            .buttonStyle(.borderless)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        }

                        ForEach(store.categories) { cat in
                            CategoryRowEditor(
                                category: cat,
                                canDelete: store.categories.count > 1,
                                colorHelp: l10n.changeColorHelp,
                                deleteHelp: l10n.removeCategoryHelp,
                                onCycleColor: { store.cycleCategoryColor(id: cat.id) },
                                onRename: { store.updateCategoryName(id: cat.id, name: $0) },
                                onDelete: { store.removeCategory(id: cat.id) }
                            )
                            .id(cat.id)
                        }

                        if store.categories.count < 6 {
                            Button {
                                store.addCategory()
                            } label: {
                                Label(l10n.addCategory, systemImage: "plus")
                                    .font(.caption)
                            }
                            .buttonStyle(.borderless)
                            .foregroundStyle(Color.accentColor)
                            .padding(.top, 2)
                        }
                    }

                    Divider()

                    // System & preferences
                    Toggle(l10n.launchAtLoginTitle, isOn: Binding(
                        get: { store.launchAtLogin },
                        set: { store.setLaunchAtLogin($0) }
                    ))
                    .font(.callout)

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

                    VStack(alignment: .leading, spacing: 4) {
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
                }
                .padding(14)
            }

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
                .padding(.vertical, 6)
                .background(.quaternary.opacity(0.4))
            }

            Divider()

            HStack {
                Text("Takt 1.1")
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

private struct CategoryRowEditor: View {
    let category: CategoryItem
    let canDelete: Bool
    let colorHelp: String
    let deleteHelp: String
    let onCycleColor: () -> Void
    let onRename: (String) -> Void
    let onDelete: () -> Void

    @State private var draftName: String

    init(
        category: CategoryItem,
        canDelete: Bool,
        colorHelp: String,
        deleteHelp: String,
        onCycleColor: @escaping () -> Void,
        onRename: @escaping (String) -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.category = category
        self.canDelete = canDelete
        self.colorHelp = colorHelp
        self.deleteHelp = deleteHelp
        self.onCycleColor = onCycleColor
        self.onRename = onRename
        self.onDelete = onDelete
        self._draftName = State(initialValue: category.name)
    }

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onCycleColor) {
                Circle()
                    .fill(category.color)
                    .frame(width: 12, height: 12)
                    .padding(3)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help(colorHelp)

            TextField("", text: $draftName)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)
                .onChange(of: draftName) { newVal in
                    let trimmed = newVal.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty && trimmed != category.name {
                        onRename(trimmed)
                    }
                }
                .onChange(of: category.name) { externalVal in
                    if externalVal != draftName {
                        draftName = externalVal
                    }
                }

            if canDelete {
                Button(action: onDelete) {
                    Image(systemName: "minus.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .help(deleteHelp)
            }
        }
    }
}

private struct EntryEditorView: View {
    let entry: TimeEntry
    let categories: [CategoryItem]
    let isEn: Bool
    let l10n: L10n
    let onUpdate: (TimeEntry) -> Void
    let onResume: () -> Void
    let onDelete: () -> Void

    @State private var title: String
    @State private var note: String

    init(
        entry: TimeEntry,
        categories: [CategoryItem],
        isEn: Bool,
        l10n: L10n,
        onUpdate: @escaping (TimeEntry) -> Void,
        onResume: @escaping () -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.entry = entry
        self.categories = categories
        self.isEn = isEn
        self.l10n = l10n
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

            if categories.count > 1 {
                Picker("", selection: Binding(
                    get: { entry.categoryId },
                    set: { newId in
                        if let cat = categories.first(where: { $0.id == newId }) {
                            var copy = entry
                            copy.categoryId = cat.id
                            copy.categoryName = cat.name
                            onUpdate(copy)
                        }
                    }
                )) {
                    ForEach(categories) { cat in
                        Text(cat.name).tag(cat.id)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
            }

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
