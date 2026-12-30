import Foundation
import SwiftUI

enum TaskCategory: String, CaseIterable, Codable, Identifiable {
    case must = "必须做"
    case want = "想做"
    case interrupt = "沟通打断"
    case chores = "杂务"
    case rest = "休息摸鱼"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .must: return "必须"
        case .want: return "想做"
        case .interrupt: return "沟通"
        case .chores: return "杂务"
        case .rest: return "摸鱼"
        }
    }

    func displayName(isEn: Bool) -> String {
        guard isEn else { return rawValue }
        switch self {
        case .must: return "Must Do"
        case .want: return "Want To"
        case .interrupt: return "Interrupt"
        case .chores: return "Chores"
        case .rest: return "Rest"
        }
    }

    func shortName(isEn: Bool) -> String {
        guard isEn else { return shortLabel }
        switch self {
        case .must: return "Must"
        case .want: return "Want"
        case .interrupt: return "Chat"
        case .chores: return "Chores"
        case .rest: return "Rest"
        }
    }

    func defaultTitle(isEn: Bool) -> String {
        guard isEn else { return defaultTitle }
        switch self {
        case .must: return "Deep work"
        case .want: return "Reward time"
        case .interrupt: return "Chat / Interrupt"
        case .chores: return "Chores"
        case .rest: return "Rest / Break"
        }
    }

    var color: Color {
        switch self {
        case .must: return Color(red: 0.90, green: 0.30, blue: 0.24)
        case .want: return Color(red: 0.18, green: 0.72, blue: 0.42)
        case .interrupt: return Color(red: 0.22, green: 0.54, blue: 0.92)
        case .chores: return Color(red: 0.56, green: 0.44, blue: 0.84)
        case .rest: return Color(red: 0.58, green: 0.60, blue: 0.64)
        }
    }

    var nsColor: NSColor {
        switch self {
        case .must: return NSColor(calibratedRed: 0.90, green: 0.30, blue: 0.24, alpha: 1.0)
        case .want: return NSColor(calibratedRed: 0.18, green: 0.72, blue: 0.42, alpha: 1.0)
        case .interrupt: return NSColor(calibratedRed: 0.22, green: 0.54, blue: 0.92, alpha: 1.0)
        case .chores: return NSColor(calibratedRed: 0.56, green: 0.44, blue: 0.84, alpha: 1.0)
        case .rest: return NSColor(calibratedRed: 0.58, green: 0.60, blue: 0.64, alpha: 1.0)
        }
    }

    var defaultTitle: String {
        switch self {
        case .must: return "专注核心任务"
        case .want: return "奖励时间"
        case .interrupt: return "沟通 / 临时打断"
        case .chores: return "杂务处理"
        case .rest: return "休息 / 摸鱼"
        }
    }

    static func from(raw: String, customNames: [String: String] = [:]) -> TaskCategory {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()
        if let matchedCustom = TaskCategory.allCases.first(where: { cat in
            if let custom = customNames[cat.rawValue]?.trimmingCharacters(in: .whitespacesAndNewlines),
               !custom.isEmpty,
               custom.lowercased() == lower {
                return true
            }
            return false
        }) {
            return matchedCustom
        }
        if let exact = TaskCategory.allCases.first(where: {
            $0.rawValue == trimmed ||
            $0.shortLabel == trimmed ||
            $0.displayName(isEn: true).lowercased() == lower ||
            $0.shortName(isEn: true).lowercased() == lower
        }) {
            return exact
        }
        switch lower {
        case "沟通/打断", "沟通", "打断", "comms", "chat", "interrupt": return .interrupt
        case "休息/摸鱼", "休息/走神", "休息", "摸鱼", "break", "rest": return .rest
        case "must", "must do": return .must
        case "want", "want to", "reward": return .want
        case "chore", "chores": return .chores
        default: return .must
        }
    }
}

enum EntryOutcome: String, CaseIterable, Codable, Identifiable {
    case done = "完成"
    case stuck = "卡住了"
    case interrupted = "被打断"
    case reluctant = "不想干了"

    var id: String { rawValue }

    var hashTag: String { "#\(rawValue)" }

    func displayName(isEn: Bool) -> String {
        guard isEn else { return rawValue }
        switch self {
        case .done: return "Done"
        case .stuck: return "Stuck"
        case .interrupted: return "Interrupted"
        case .reluctant: return "Avoided"
        }
    }

    func hashTag(isEn: Bool) -> String {
        "#\(displayName(isEn: isEn))"
    }

    static func from(token: String) -> EntryOutcome? {
        let cleaned = token.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        let lower = cleaned.lowercased()
        return EntryOutcome.allCases.first(where: {
            $0.rawValue == cleaned || $0.displayName(isEn: true).lowercased() == lower || (lower == "reluctant" && $0 == .reluctant)
        })
    }
}

struct TimeEntry: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var start: Date
    var end: Date
    var category: TaskCategory
    var title: String
    var outcome: EntryOutcome?
    var note: String = ""
    var appsSummary: String = ""

    var durationSeconds: TimeInterval {
        max(0, end.timeIntervalSince(start))
    }

    var durationMinutes: Int {
        max(1, Int(round(durationSeconds / 60.0)))
    }

    var isMorning: Bool {
        let hour = Calendar.current.component(.hour, from: start)
        return hour < 12
    }
}

struct ActiveSession: Equatable {
    var id: UUID = UUID()
    var start: Date
    var category: TaskCategory
    var title: String

    func elapsedSeconds(at now: Date = Date()) -> TimeInterval {
        max(0, now.timeIntervalSince(start))
    }

    func elapsedMinutes(at now: Date = Date()) -> Int {
        Int(elapsedSeconds(at: now) / 60.0)
    }
}

struct PendingIdlePrompt: Equatable {
    var idleStart: Date
    var idleEnd: Date
    var interruptedSession: ActiveSession

    var durationMinutes: Int {
        max(1, Int(round(idleEnd.timeIntervalSince(idleStart) / 60.0)))
    }
}

enum DurationFormat {
    static func short(_ seconds: TimeInterval) -> String {
        let totalMinutes = Int(seconds / 60.0)
        if totalMinutes < 1 {
            return "<1m"
        }
        let hours = totalMinutes / 60
        let mins = totalMinutes % 60
        if hours > 0 {
            return mins > 0 ? "\(hours)h\(mins)m" : "\(hours)h"
        }
        return "\(mins)m"
    }

    static func minutes(_ mins: Int) -> String {
        if mins <= 0 { return "0m" }
        let hours = mins / 60
        let rem = mins % 60
        if hours > 0 {
            return rem > 0 ? "\(hours)h\(rem)m" : "\(hours)h"
        }
        return "\(rem)m"
    }
}

enum DateFormatting {
    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    static func dayString(for date: Date) -> String {
        dayFormatter.string(from: date)
    }

    static func timeString(for date: Date) -> String {
        timeFormatter.string(from: date)
    }
}

enum AppUsageFormatter {
    static func topAppsSummary(_ secondsMap: [String: Int], limit: Int = 3) -> String {
        let sorted = secondsMap
            .filter { $0.value >= 45 }
            .sorted { $0.value > $1.value }
            .prefix(limit)
        return sorted.map { name, secs in
            let mins = max(1, Int(round(Double(secs) / 60.0)))
            return "\(name) \(DurationFormat.minutes(mins))"
        }.joined(separator: ", ")
    }

    static func parseDurationToSeconds(_ text: String) -> Int {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        var totalMinutes = 0
        if let hRange = trimmed.range(of: "h") {
            let hStr = String(trimmed[..<hRange.lowerBound])
            totalMinutes += (Int(hStr) ?? 0) * 60
            let rest = String(trimmed[hRange.upperBound...]).replacingOccurrences(of: "m", with: "")
            totalMinutes += Int(rest) ?? 0
        } else {
            let mStr = trimmed.replacingOccurrences(of: "m", with: "")
            totalMinutes += Int(mStr) ?? 0
        }
        return totalMinutes * 60
    }
}

enum MarkdownLogCodec {
    struct ParsedDayLog {
        var entries: [TimeEntry]
        var appUsageSeconds: [String: Int]
    }

    static func serialize(
        day: Date,
        entries: [TimeEntry],
        appUsageSeconds: [String: Int] = [:],
        isEn: Bool = false,
        customNames: [String: String] = [:]
    ) -> String {
        let dayStr = DateFormatting.dayString(for: day)
        var lines: [String] = ["# \(dayStr)", ""]
        let sorted = entries.sorted { $0.start < $1.start }

        for entry in sorted {
            let startStr = DateFormatting.timeString(for: entry.start)
            let endStr = DateFormatting.timeString(for: entry.end)
            let mins = entry.durationMinutes
            let safeTitle = entry.title
                .replacingOccurrences(of: "|", with: "/")
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let safeNote = entry.note
                .replacingOccurrences(of: "|", with: "/")
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let safeApps = entry.appsSummary
                .replacingOccurrences(of: "|", with: "/")
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)

            let catLabel: String = {
                if let custom = customNames[entry.category.rawValue]?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !custom.isEmpty {
                    return custom.replacingOccurrences(of: "|", with: "/")
                }
                return entry.category.displayName(isEn: isEn)
            }()

            var parts: [String] = [
                "- \(startStr)–\(endStr) (\(mins)m)",
                catLabel,
                safeTitle.isEmpty ? entry.category.defaultTitle(isEn: isEn) : safeTitle
            ]
            if let outcome = entry.outcome {
                parts.append(outcome.hashTag(isEn: isEn))
            }
            if !safeNote.isEmpty {
                parts.append(safeNote)
            }
            if !safeApps.isEmpty {
                parts.append("Apps: \(safeApps)")
            }
            lines.append(parts.joined(separator: " | "))
        }

        let significantApps = appUsageSeconds
            .filter { $0.value >= 60 }
            .sorted { $0.value > $1.value }
        if !significantApps.isEmpty {
            lines.append("")
            lines.append(isEn ? "## App Usage" : "## 应用使用")
            for (appName, secs) in significantApps {
                let mins = max(1, Int(round(Double(secs) / 60.0)))
                lines.append("- \(appName): \(DurationFormat.minutes(mins))")
            }
        }

        lines.append("")
        return lines.joined(separator: "\n")
    }

    static func parseFull(content: String, day: Date, customNames: [String: String] = [:]) -> ParsedDayLog {
        let calendar = Calendar.current
        let dayComponents = calendar.dateComponents([.year, .month, .day], from: day)
        var results: [TimeEntry] = []
        var appUsageSeconds: [String: Int] = [:]
        var inAppsSection = false

        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("## ") {
                inAppsSection = (line == "## 应用使用" || line == "## App Usage")
                continue
            }
            guard line.hasPrefix("- ") else { continue }
            let body = String(line.dropFirst(2))

            if inAppsSection {
                if let colonIdx = body.lastIndex(of: ":") {
                    let appName = String(body[..<colonIdx]).trimmingCharacters(in: .whitespaces)
                    let durText = String(body[body.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                    let secs = AppUsageFormatter.parseDurationToSeconds(durText)
                    if !appName.isEmpty && secs > 0 {
                        appUsageSeconds[appName] = secs
                    }
                }
                continue
            }

            var parts = body.components(separatedBy: " | ").map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count >= 3 else { continue }

            // Extract optional trailing "Apps: ..."
            var appsSummary = ""
            if let last = parts.last, last.hasPrefix("Apps:") {
                appsSummary = String(last.dropFirst("Apps:".count)).trimmingCharacters(in: .whitespaces)
                parts.removeLast()
            }
            guard parts.count >= 3 else { continue }

            // Parse "HH:mm–HH:mm (XXm)" or "HH:mm-HH:mm (XXm)"
            let timePart = parts[0]
            let timeToken = timePart.components(separatedBy: " ").first ?? ""
            let separators = CharacterSet(charactersIn: "–-")
            let hhmm = timeToken.components(separatedBy: separators)
            guard hhmm.count == 2,
                  let startDate = makeDate(dayComponents: dayComponents, hhmm: hhmm[0], calendar: calendar),
                  var endDate = makeDate(dayComponents: dayComponents, hhmm: hhmm[1], calendar: calendar)
            else { continue }

            if endDate < startDate {
                endDate = startDate.addingTimeInterval(60)
            }

            let category = TaskCategory.from(raw: parts[1], customNames: customNames)
            let title = parts[2]
            var outcome: EntryOutcome? = nil
            var note = ""

            if parts.count >= 4 {
                if let parsedOutcome = EntryOutcome.from(token: parts[3]) {
                    outcome = parsedOutcome
                    if parts.count >= 5 {
                        note = parts[4...].joined(separator: " | ")
                    }
                } else {
                    note = parts[3...].joined(separator: " | ")
                }
            }

            results.append(TimeEntry(
                start: startDate,
                end: endDate,
                category: category,
                title: title,
                outcome: outcome,
                note: note,
                appsSummary: appsSummary
            ))
        }
        return ParsedDayLog(entries: results, appUsageSeconds: appUsageSeconds)
    }

    static func parse(content: String, day: Date) -> [TimeEntry] {
        parseFull(content: content, day: day).entries
    }

    private static func makeDate(dayComponents: DateComponents, hhmm: String, calendar: Calendar) -> Date? {
        let comps = hhmm.split(separator: ":")
        guard comps.count == 2, let h = Int(comps[0]), let m = Int(comps[1]) else { return nil }
        var full = dayComponents
        full.hour = h
        full.minute = m
        full.second = 0
        return calendar.date(from: full)
    }
}

enum AIExportBuilder {
    static func buildReport(title: String, dayEntries: [(Date, [TimeEntry])]) -> String {
        let allEntries = dayEntries.flatMap { $0.1 }.sorted { $0.start < $1.start }
        let totalMinutes = allEntries.reduce(0) { $0 + $1.durationMinutes }

        var amTotals: [TaskCategory: Int] = [:]
        var pmTotals: [TaskCategory: Int] = [:]
        var overallTotals: [TaskCategory: Int] = [:]

        var longestMust = 0
        var interruptCount = 0
        var stuckOrReluctant: [String] = []

        for entry in allEntries {
            overallTotals[entry.category, default: 0] += entry.durationMinutes
            if entry.isMorning {
                amTotals[entry.category, default: 0] += entry.durationMinutes
            } else {
                pmTotals[entry.category, default: 0] += entry.durationMinutes
            }
            if entry.category == .must {
                longestMust = max(longestMust, entry.durationMinutes)
            }
            if entry.category == .interrupt || entry.outcome == .interrupted {
                interruptCount += 1
            }
            if entry.outcome == .stuck || entry.outcome == .reluctant {
                let dayStr = DateFormatting.dayString(for: entry.start)
                let startStr = DateFormatting.timeString(for: entry.start)
                let notePart = entry.note.isEmpty ? "" : "（\(entry.note)）"
                stuckOrReluctant.append("- \(dayStr) \(startStr) [\(entry.category.rawValue)] \(entry.title) (\(entry.durationMinutes)m) \(entry.outcome!.hashTag)\(notePart)")
            }
        }

        func formatBreakdown(_ map: [TaskCategory: Int]) -> String {
            let sum = map.values.reduce(0, +)
            guard sum > 0 else { return "无记录" }
            return TaskCategory.allCases.compactMap { cat -> String? in
                guard let m = map[cat], m > 0 else { return nil }
                let pct = Int(round(Double(m) / Double(sum) * 100.0))
                return "\(cat.rawValue) \(DurationFormat.minutes(m)) (\(pct)%)"
            }.joined(separator: " · ")
        }

        var output: [String] = []
        output.append("""
        请你担任我的「冷酷时间审计师」。下面是我的真实时间流记录（采用柳比歇夫时间记录法 + 普雷马克原则：先啃「必须做」，再用「想做」当奖励；尽量把需要深度专注的放在上午，杂务放在下午）。

        请不要迎合、不要灌鸡汤、不要泛泛而谈，只拿事实和数据说话，帮我做 4 件事：
        1. **黄金时段审计**：上午（12:00 前）的专注时间有没有被沟通、杂务或摸鱼切碎？具体漏在哪？
        2. **普雷马克闭环检查**：「必须做」和「想做」的节奏是否健康？有没有出现逃避「必须做」提前跑去「想做/杂务/摸鱼」的模式？
        3. **卡点与打断规律**：结合 `#卡住了`、`#不想干了`、`#被打断` 和时长，指出我通常在做到第几分钟、哪类任务上容易断掉？
        4. **下阶段 1~2 条极具体动作**：只给 1~2 条明天就能立刻执行的微小调整（不要给宏大建议）。

        ---
        ## 统计摘要（\(title)）
        - 总记录时长：\(DurationFormat.minutes(totalMinutes))（共 \(allEntries.count) 条）
        - 全时段分布：\(formatBreakdown(overallTotals))
        - 上午（<12:00）：\(formatBreakdown(amTotals))
        - 下午（≥12:00）：\(formatBreakdown(pmTotals))
        - 最长单次「必须做」：\(DurationFormat.minutes(longestMust))
        - 沟通/打断次数：\(interruptCount) 次
        """)

        if !stuckOrReluctant.isEmpty {
            output.append("\n### 标记为卡住 / 不想干的片段")
            output.append(contentsOf: stuckOrReluctant)
        }

        output.append("\n---\n## 原始时间流水")
        for (day, entries) in dayEntries {
            guard !entries.isEmpty else { continue }
            output.append(MarkdownLogCodec.serialize(day: day, entries: entries).trimmingCharacters(in: .whitespacesAndNewlines))
            output.append("")
        }

        return output.joined(separator: "\n")
    }
}
