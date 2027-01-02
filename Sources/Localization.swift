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

enum SummaryScope: Int, CaseIterable, Identifiable {
    case all = 0
    case morning = 1
    case afternoon = 2

    var id: Int { rawValue }

    func label(isEn: Bool) -> String {
        switch self {
        case .all: return isEn ? "Day" : "全天"
        case .morning: return isEn ? "AM" : "上午"
        case .afternoon: return isEn ? "PM" : "下午"
        }
    }
}

struct L10n {
    let isEn: Bool

    // Header & navigation
    var backHelp: String { isEn ? "Back" : "返回" }
    var settingsHelp: String { isEn ? "Settings" : "设置" }
    var prevDayHelp: String { isEn ? "Previous day" : "前一天" }
    var nextDayHelp: String { isEn ? "Next day" : "后一天" }
    var backToToday: String { isEn ? "Today" : "回今天" }

    // Summary
    var noRecords: String { isEn ? "No entries" : "暂无记录" }

    // Idle banner
    func awayBanner(mins: Int, start: String, end: String) -> String {
        isEn ? "Away \(mins)m (\(start)–\(end)):" : "刚才离开 \(mins)m（\(start)–\(end)）"
    }
    var ignore: String { isEn ? "Ignore" : "忽略" }

    // Auto-tracked draft blocks
    func autoPendingHeader(_ count: Int) -> String {
        isEn ? "Auto-captured (\(count))" : "待归类活跃段 (\(count))"
    }
    var dismissBlockHelp: String { isEn ? "Dismiss" : "丢弃这段记录" }
    var autoBlockActiveHint: String { isEn ? "Capturing…" : "记录中…" }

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
    func logTitle(isToday: Bool) -> String {
        if isToday {
            return isEn ? "Today's Log" : "今日流水"
        }
        return isEn ? "Daily Log" : "当日流水"
    }
    func entryCount(_ n: Int) -> String {
        isEn ? (n == 1 ? "1 item" : "\(n) items") : "\(n) 条"
    }
    var emptyLogHint: String { isEn ? "No entries yet." : "还没有记录" }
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
    var revealInFinder: String { isEn ? "Reveal in Finder" : "打开文件夹" }
    var copyRecent7Days: String { isEn ? "Copy Last 7 Days" : "复制近 7 天日志" }
    var launchAtLoginTitle: String { isEn ? "Launch at Login" : "开机自动启动" }
    var globalShortcut: String { isEn ? "Global Shortcut" : "全局呼出快捷键" }
    var idleReminder: String { isEn ? "Idle Reminder" : "离开电脑自动补录" }
    var off: String { isEn ? "Off" : "关闭" }
    func minutesOption(_ m: Int) -> String { isEn ? "\(m) min" : "\(m) 分钟" }
    var idleReminderDesc: String {
        isEn
            ? "Prompt subtly after inactivity, never interrupting with popups."
            : "超过设定时间未操作键鼠，回来后会在顶部轻提示归类。"
    }
    var trackAppUsageTitle: String { isEn ? "Auto-Capture & App Usage" : "后台自动时间块与应用足迹" }
    var trackAppUsageDesc: String {
        isEn
            ? "Zero-permission frontmost app names only. Auto-captures active blocks when idle so you never miss time."
            : "仅统计前台 App 名称（零隐私权限）。未手动计时时自动聚合活跃时间块，事后一键归类。"
    }
    var languageLabel: String { isEn ? "Language" : "语言" }
    var customCategoriesTitle: String { isEn ? "Categories (1–6)" : "自定义分类（1–6 个）" }
    var addCategory: String { isEn ? "Add Category" : "添加分类" }
    var newCategoryDefault: String { isEn ? "New" : "新分类" }
    var resetDefaults: String { isEn ? "Reset" : "恢复默认" }
    var changeColorHelp: String { isEn ? "Click to change color" : "点击切换颜色" }
    var removeCategoryHelp: String { isEn ? "Remove category" : "删除分类" }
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
    func toastClaimedAuto(mins: Int, label: String) -> String {
        isEn ? "Logged \(mins)m as \(label)" : "已归类 \(mins)m「\(label)」"
    }
    var toastBackfillSaved: String { isEn ? "Entry added" : "已补录一条记录" }
    var toastFolderUpdated: String { isEn ? "Log folder updated" : "日志目录已更新" }
    var toastCopied7Days: String { isEn ? "Copied last 7 days Markdown" : "已复制近 7 天纯文本日志" }
    var toastNoRecentLogs: String { isEn ? "No logs in the last 7 days" : "近 7 天暂无日志" }
    var toastLoginItemFailed: String { isEn ? "Move Takt.app to /Applications to enable" : "请先将 Takt.app 放入「应用程序」再开启" }

    var noteSplit: String { isEn ? "split" : "事后切分" }
    var noteIdleAuto: String { isEn ? "away" : "离开自动补录" }
    var noteAutoClaimed: String { isEn ? "auto" : "自动记录" }
}
