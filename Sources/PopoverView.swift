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
            Text("Tempo")
                .font(.headline)
            Text(DateFormatting.dayString(for: store.now))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)

            Spacer()

            Button {
                store.openLogDirectoryInFinder()
            } label: {
                Image(systemName: "folder")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .help("打开日志文件夹")

            Button {
                showSettings.toggle()
            } label: {
                Image(systemName: showSettings ? "chevron.left" : "gearshape")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(showSettings ? .primary : .secondary)
            .help(showSettings ? "返回" : "设置")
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
                "刚才离开 \(prompt.durationMinutes)m（\(DateFormatting.timeString(for: prompt.idleStart))–\(DateFormatting.timeString(for: prompt.idleEnd))）",
                systemImage: "clock.badge.questionmark"
            )
            .font(.caption.weight(.medium))
            .foregroundStyle(.orange)

            HStack(spacing: 6) {
                Button("沟通") { store.resolveIdle(as: .interrupt) }
                Button("摸鱼") { store.resolveIdle(as: .rest) }
                Button("杂务") { store.resolveIdle(as: .chores) }
                Spacer()
                Button("忽略") { store.resolveIdle(as: nil) }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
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
                "刚才空了 \(gap.minutes)m（\(DateFormatting.timeString(for: gap.start))–\(DateFormatting.timeString(for: gap.end))），补记为：",
                systemImage: "clock.arrow.circlepath"
            )
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)

            HStack(spacing: 5) {
                Button("沟通") { store.fillRecentGap(as: .interrupt) }
                Button("摸鱼") { store.fillRecentGap(as: .rest) }
                Button("杂务") { store.fillRecentGap(as: .chores) }
                Button("必须") { store.fillRecentGap(as: .must) }
                Spacer()
                Button("忽略") { store.ignoreRecentGap() }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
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
            periodRow(label: "上午", items: store.periodSummary(isMorning: true))
            periodRow(label: "下午", items: store.periodSummary(isMorning: false))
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
                Text("暂无记录")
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
                                Text("\(cat.shortLabel) \(DurationFormat.minutes(mins))")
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
                    Text(session.category.rawValue)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(timerText)
                    .font(.title3.monospacedDigit().weight(.medium))
                    .foregroundStyle(.primary)
            }

            TextField("备注（可选，如：看到同事微信 / 上厕所）", text: $closingNote)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)

            HStack(spacing: 6) {
                ForEach(EntryOutcome.allCases) { outcome in
                    Button(outcome.rawValue) {
                        store.stopCurrent(outcome: outcome, note: closingNote)
                        closingNote = ""
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Spacer()

                Menu {
                    ForEach([5, 10, 15, 20, 30], id: \.self) { mins in
                        Menu("最近 \(mins) 分钟划给…") {
                            ForEach([TaskCategory.interrupt, .rest, .chores, .want], id: \.self) { cat in
                                Button(cat.rawValue) {
                                    store.splitRecent(minutes: mins, into: cat, resumeOriginal: true)
                                }
                            }
                        }
                    }
                    Divider()
                    Button("直接停表（不打标签）") {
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
                .help("事后切分时间或直接停表")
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
            Text("继续：\(last.title)")
                .font(.callout)
                .lineLimit(1)
            Spacer()
            Button {
                store.startTask(title: last.title, category: last.category)
            } label: {
                Label("继续", systemImage: "play.fill")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    // MARK: - Quick Start

    private var quickStartSection: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                TextField("此刻做什么？（回车开始）", text: $inputTitle)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { startFromInput() }

                Button("开始") {
                    startFromInput()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
            }

            Picker("分类", selection: $selectedCategory) {
                ForEach(TaskCategory.allCases) { cat in
                    Text(cat.shortLabel).tag(cat)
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
                Text("今日流水")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                if !store.entries.isEmpty {
                    Text("\(store.entries.count) 条")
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
                    Label(showBackfillForm ? "收起" : "补录", systemImage: showBackfillForm ? "chevron.up" : "plus")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Color.accentColor)
            }
            .padding(.horizontal, 14)
            .padding(.top, 9)
            .padding(.bottom, 6)

            if showBackfillForm {
                manualBackfillForm
                Divider()
            }

            if store.entries.isEmpty {
                Text("还没有记录，开始第一件事吧")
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
                            .help("继续这项任务")
                        } else if let outcome = entry.outcome {
                            Text(outcome.rawValue)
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
                withAnimation(.easeInOut(duration: 0.12)) {
                    editingEntryId = isEditing ? nil : entry.id
                }
            }

            if isEditing {
                entryEditor(entry)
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

    private func entryEditor(_ entry: TimeEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !entry.appsSummary.isEmpty {
                Label(entry.appsSummary, systemImage: "macwindow")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Picker("分类", selection: Binding(
                get: { entry.category },
                set: { newCat in
                    var copy = entry
                    copy.category = newCat
                    store.updateEntry(copy)
                }
            )) {
                ForEach(TaskCategory.allCases) { cat in
                    Text(cat.shortLabel).tag(cat)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)

            HStack(spacing: 5) {
                ForEach(EntryOutcome.allCases) { outcome in
                    Button(outcome.rawValue) {
                        var copy = entry
                        copy.outcome = (entry.outcome == outcome) ? nil : outcome
                        store.updateEntry(copy)
                    }
                    .buttonStyle(.bordered)
                    .tint(entry.outcome == outcome ? .accentColor : .secondary)
                    .controlSize(.mini)
                }

                Spacer()

                Button("续做") {
                    store.startTask(title: entry.title, category: entry.category)
                    editingEntryId = nil
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .foregroundStyle(Color.accentColor)

                Button("删除", role: .destructive) {
                    store.deleteEntry(entry)
                    editingEntryId = nil
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .foregroundStyle(.red)
            }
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
                        Text(cat.shortLabel).tag(cat)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .controlSize(.small)
                .frame(width: 82)
            }

            HStack(spacing: 6) {
                TextField("补录事项（留空用分类默认名）", text: $backfillTitle)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.small)
                    .onSubmit { saveBackfill() }

                Button("保存") {
                    saveBackfill()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }

            TextField("备注（可选）", text: $backfillNote)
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
        store.showToast("已补录一条记录")
        showBackfillForm = false
    }

    // MARK: - Settings View

    private var settingsView: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Markdown 日志文件夹")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(store.logDirectoryPath)
                    .font(.caption.monospaced())
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .foregroundStyle(.primary)

                HStack(spacing: 8) {
                    Button("更换文件夹…") { store.chooseLogDirectory() }
                    Button("在 Finder 打开") { store.openLogDirectoryInFinder() }
                }
                .controlSize(.small)
            }

            Divider()

            HStack {
                Text("全局呼出快捷键")
                    .font(.callout)
                Spacer()
                Picker("", selection: $store.hotkeyPreset) {
                    ForEach(HotkeyPreset.allCases) { preset in
                        Text(preset.rawValue).tag(preset)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .frame(width: 120)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("离开电脑自动补录")
                        .font(.callout)
                    Spacer()
                    Picker("", selection: $store.idleThresholdMinutes) {
                        Text("关闭").tag(0)
                        Text("3 分钟").tag(3)
                        Text("5 分钟").tag(5)
                        Text("10 分钟").tag(10)
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(width: 120)
                }
                Text("超过设定时间未操作键鼠，回来后会在面板顶部轻提示归类。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Toggle("记录前台应用使用", isOn: $store.trackAppUsage)
                    .font(.callout)
                Text("仅统计 App 名称，不读取窗口标题或网页；任务行尾附前 3 个 App，文末自动汇总全天应用时长。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            Divider()

            HStack {
                Text("Tempo 1.0")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("退出 Tempo") { onQuit() }
                    .controlSize(.small)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
