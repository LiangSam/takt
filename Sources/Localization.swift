import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system = "system"
    case zh = "zh"
    case en = "en"

    var id: String { rawValue }

    var isEnglish: Bool {
        switch self {
        case .en:
            return true
        case .zh:
            return false
        case .system:
            let preferred = Locale.preferredLanguages.first ?? "en"
            return !preferred.lowercased().hasPrefix("zh")
        }
    }

    func displayName(englishUI: Bool) -> String {
        switch self {
        case .system: return englishUI ? "System" : "跟随系统"
        case .zh: return "中文"
        case .en: return "English"
        }
    }
}

struct L10n {
    let isEn: Bool

    // Header & tooltips
    var openLogFolderHelp: String { isEn ? "Reveal Log Folder" : "打开日志文件夹" }
    var backHelp: String { isEn ? "Back" : "返回" }
    var settingsHelp: String { isEn ? "Settings" : "设置" }

    // AM/PM
    var morning: String { isEn ? "AM" : "上午" }
    var afternoon: String { isEn ? "PM" : "下午" }
    var noRecords: String { isEn ? "No entries" : "暂无记录" }

    // Idle & Gap banners
    func awayBanner(mins: Int, start: String, end: String) -> String {
        isEn ? "Away \(mins)m (\(start)–\(end)):" : "刚才离开 \(mins)m（\(start)–\(end)）"
    }
    func gapBanner(mins: Int, start: String, end: String) -> String {
        isEn ? "Gap \(mins)m (\(start)–\(end)), log as:" : "刚才空了 \(mins)m（\(start)–\(end)），补记为："
    }
    var ignore: String { isEn ? "Ignore" : "忽略" }
    var ignoreGapHelp: String { isEn ? "Ignore this gap" : "忽略这段空档" }

    // Active session & split menu
    var notePlaceholder: String { isEn ? "Note" : "备注" }
    func splitLastMinutes(_ mins: Int) -> String {
        isEn ? "Assign last \(mins)m to…" : "最近 \(mins) 分钟划给…"
    }
    var stopWithoutTag: String { isEn ? "Stop without tag" : "直接停表（不打标签）" }
    var splitMenuHelp: String { isEn ? "Split recent time or stop" : "事后切分时间或直接停表" }

    // Quick start & resume
    var resumeHelp: String { isEn ? "Resume this task" : "继续这项任务" }
    var startPlaceholder: String { isEn ? "What's next?" : "此刻做什么？" }
    var startHelp: String { isEn ? "Start timer" : "开始计时" }

    // Log list & editor
    var todayLog: String { isEn ? "Today's Log" : "今日流水" }
    func entryCount(_ n: Int) -> String {
        isEn ? (n == 1 ? "1 item" : "\(n) items") : "\(n) 条"
    }
    var emptyLogHint: String { isEn ? "No entries yet. Start your first task." : "还没有记录，开始第一件事吧" }
    var collapseBackfillHelp: String { isEn ? "Hide backfill" : "收起补录" }
    var addBackfillHelp: String { isEn ? "Add past entry" : "手动补录" }
    var taskTitlePlaceholder: String { isEn ? "Task title" : "事项名称" }
    var deleteHelp: String { isEn ? "Delete entry" : "删除这条记录" }

    // Backfill form
    var backfillPlaceholder: String { isEn ? "Task title" : "补录事项" }
    var save: String { isEn ? "Save" : "保存" }

    // Settings
    var logFolderTitle: String { isEn ? "Markdown Log Folder" : "Markdown 日志文件夹" }
    var changeFolder: String { isEn ? "Change…" : "更换文件夹…" }
    var revealInFinder: String { isEn ? "Reveal in Finder" : "在 Finder 打开" }
    var globalShortcut: String { isEn ? "Global Shortcut" : "全局呼出快捷键" }
    var idleReminder: String { isEn ? "Idle Reminder" : "离开电脑自动补录" }
    var off: String { isEn ? "Off" : "关闭" }
    func minutesOption(_ m: Int) -> String { isEn ? "\(m) min" : "\(m) 分钟" }
    var idleReminderDesc: String {
        isEn
            ? "Prompt subtly at the top of the popover after inactivity, never interrupting with popups."
            : "超过设定时间未操作键鼠，回来后会在面板顶部轻提示归类。"
    }
    var trackAppUsageTitle: String { isEn ? "Track Frontmost Apps" : "记录前台应用使用" }
    var trackAppUsageDesc: String {
        isEn
            ? "Only records app names (no window titles or URLs). Appends top 3 apps per entry and daily totals."
            : "仅统计 App 名称，不读取窗口标题或网页；任务行尾附前 3 个 App，文末自动汇总全天应用时长。"
    }
    var languageLabel: String { isEn ? "Language" : "语言" }
    var customCategoriesTitle: String { isEn ? "Categories" : "自定义分类名称" }
    var resetDefaults: String { isEn ? "Reset" : "恢复默认" }
    var quitApp: String { isEn ? "Quit Takt" : "退出 Takt" }
    var chooseFolderPrompt: String { isEn ? "Choose Log Folder" : "选择日志文件夹" }

    // Toasts & notes
    var toastTooShortToSplit: String { isEn ? "Session under 1m, cannot split" : "当前计时不足 1 分钟，无法切分" }
    func toastSplit(mins: Int, label: String, resumed: Bool) -> String {
        if isEn {
            return resumed ? "Assigned last \(mins)m to \(label), resumed" : "Assigned last \(mins)m to \(label)"
        }
        return resumed ? "已将最近 \(mins)m 划为「\(label)」，原任务继续" : "已将最近 \(mins)m 划为「\(label)」"
    }
    var toastKeptOriginal: String { isEn ? "Kept as original task" : "已保留为原任务" }
    func toastIdleLogged(mins: Int, label: String) -> String {
        isEn ? "Logged \(mins)m away as \(label)" : "已将离开的 \(mins)m 记为「\(label)」"
    }
    func toastGapFilled(mins: Int, label: String) -> String {
        isEn ? "Backfilled \(mins)m as \(label)" : "已补记 \(mins)m「\(label)」"
    }
    var toastBackfillSaved: String { isEn ? "Entry added" : "已补录一条记录" }
    var toastFolderUpdated: String { isEn ? "Log folder updated" : "日志目录已更新" }

    var noteSplit: String { isEn ? "split" : "事后切分" }
    var noteIdleAuto: String { isEn ? "away" : "离开自动补录" }
    var noteBackfill: String { isEn ? "backfill" : "补录" }
    var appUsageHeading: String { isEn ? "## App Usage" : "## 应用使用" }
}
