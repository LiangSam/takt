import AppKit
import Foundation
import SwiftUI

enum CategoryColor: String, CaseIterable, Codable, Identifiable {
    case coral
    case mint
    case blue
    case purple
    case gray
    case amber
    case pink

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .coral:  return Color(red: 0.90, green: 0.30, blue: 0.24)
        case .mint:   return Color(red: 0.18, green: 0.72, blue: 0.42)
        case .blue:   return Color(red: 0.22, green: 0.54, blue: 0.92)
        case .purple: return Color(red: 0.56, green: 0.44, blue: 0.84)
        case .gray:   return Color(red: 0.58, green: 0.60, blue: 0.64)
        case .amber:  return Color(red: 0.92, green: 0.60, blue: 0.14)
        case .pink:   return Color(red: 0.88, green: 0.36, blue: 0.58)
        }
    }

    var nsColor: NSColor {
        switch self {
        case .coral:  return NSColor(calibratedRed: 0.90, green: 0.30, blue: 0.24, alpha: 1.0)
        case .mint:   return NSColor(calibratedRed: 0.18, green: 0.72, blue: 0.42, alpha: 1.0)
        case .blue:   return NSColor(calibratedRed: 0.22, green: 0.54, blue: 0.92, alpha: 1.0)
        case .purple: return NSColor(calibratedRed: 0.56, green: 0.44, blue: 0.84, alpha: 1.0)
        case .gray:   return NSColor(calibratedRed: 0.58, green: 0.60, blue: 0.64, alpha: 1.0)
        case .amber:  return NSColor(calibratedRed: 0.92, green: 0.60, blue: 0.14, alpha: 1.0)
        case .pink:   return NSColor(calibratedRed: 0.88, green: 0.36, blue: 0.58, alpha: 1.0)
        }
    }

    var next: CategoryColor {
        let all = CategoryColor.allCases
        guard let idx = all.firstIndex(of: self) else { return .coral }
        return all[(idx + 1) % all.count]
    }
}

struct CategoryItem: Identifiable, Codable, Equatable, Hashable {
    var id: String
    var name: String
    var colorKey: CategoryColor

    var color: Color { colorKey.color }
    var nsColor: NSColor { colorKey.nsColor }

    static func defaults(isEn: Bool) -> [CategoryItem] {
        if isEn {
            return [
                CategoryItem(id: "must", name: "Must", colorKey: .coral),
                CategoryItem(id: "want", name: "Want", colorKey: .mint),
                CategoryItem(id: "interrupt", name: "Chat", colorKey: .blue),
                CategoryItem(id: "chores", name: "Chores", colorKey: .purple),
                CategoryItem(id: "rest", name: "Rest", colorKey: .gray)
            ]
        }
        return [
            CategoryItem(id: "must", name: "必须", colorKey: .coral),
            CategoryItem(id: "want", name: "想做", colorKey: .mint),
            CategoryItem(id: "interrupt", name: "沟通", colorKey: .blue),
            CategoryItem(id: "chores", name: "杂务", colorKey: .purple),
            CategoryItem(id: "rest", name: "摸鱼", colorKey: .gray)
        ]
    }

    static func legacyAliases(for id: String) -> [String] {
        switch id {
        case "must": return ["必须做", "必须", "must", "must do"]
        case "want": return ["想做", "want", "want to", "reward"]
        case "interrupt": return ["沟通打断", "沟通/打断", "沟通", "打断", "interrupt", "chat", "comms"]
        case "chores": return ["杂务", "chore", "chores"]
        case "rest": return ["休息摸鱼", "休息/摸鱼", "休息/走神", "休息", "摸鱼", "rest", "break"]
        default: return []
        }
    }

    static func resolve(rawName: String, categories: [CategoryItem]) -> (id: String, name: String) {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()

        // 1. Exact match against user's current categories
        if let exact = categories.first(where: { $0.name.lowercased() == lower }) {
            return (exact.id, exact.name)
        }

        // 2. Legacy bilingual alias match against user's current categories
        for cat in categories {
            if legacyAliases(for: cat.id).contains(lower) {
                return (cat.id, cat.name)
            }
        }

        // 3. Fallback: keep original historical name even if category was removed
        return ("legacy:\(trimmed)", trimmed.isEmpty ? (categories.first?.name ?? "Other") : trimmed)
    }
}

enum EntryOutcome: String, CaseIterable, Codable, Identifiable {
    case done = "完成"
    case stuck = "卡住了"
    case interrupted = "被打断"
    case reluctant = "不想干了"

    var id: String { rawValue }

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
            $0.rawValue == cleaned ||
            $0.displayName(isEn: true).lowercased() == lower ||
            (lower == "reluctant" && $0 == .reluctant)
        })
    }
}

struct TimeEntry: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var start: Date
    var end: Date
    var categoryId: String
    var categoryName: String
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
        Calendar.current.component(.hour, from: start) < 12
    }
}

struct ActiveSession: Equatable {
    var id: UUID = UUID()
    var start: Date
    var categoryId: String
    var categoryName: String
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

struct AutoDraftBlock: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var start: Date
    var end: Date
    var appSeconds: [String: Int]

    var durationMinutes: Int {
        max(1, Int(round(end.timeIntervalSince(start) / 60.0)))
    }

    var appsSummary: String {
        AppUsageFormatter.topAppsSummary(appSeconds, limit: 3)
    }

    var primaryAppName: String? {
        appSeconds.max(by: { $0.value < $1.value })?.key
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
            .filter { $0.value >= 30 }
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
        categories: [CategoryItem] = []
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

            let resolvedCatName = categories.first(where: { $0.id == entry.categoryId })?.name ?? entry.categoryName
            let safeCat = resolvedCatName.replacingOccurrences(of: "|", with: "/")

            var parts: [String] = [
                "- \(startStr)–\(endStr) (\(mins)m)",
                safeCat,
                safeTitle.isEmpty ? safeCat : safeTitle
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

    static func parseFull(content: String, day: Date, categories: [CategoryItem]) -> ParsedDayLog {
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

            var appsSummary = ""
            if let last = parts.last, last.hasPrefix("Apps:") {
                appsSummary = String(last.dropFirst("Apps:".count)).trimmingCharacters(in: .whitespaces)
                parts.removeLast()
            }
            guard parts.count >= 3 else { continue }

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

            let resolved = CategoryItem.resolve(rawName: parts[1], categories: categories)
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
                categoryId: resolved.id,
                categoryName: resolved.name,
                title: title,
                outcome: outcome,
                note: note,
                appsSummary: appsSummary
            ))
        }
        return ParsedDayLog(entries: results, appUsageSeconds: appUsageSeconds)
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
