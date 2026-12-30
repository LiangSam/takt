import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var store: TimeTrackerStore!
    private var hotkeyManager: HotkeyManager!
    private var lastStatusSignature: String = ""

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        store = TimeTrackerStore()
        hotkeyManager = HotkeyManager()

        setupEditMenu()
        setupPopover()
        setupStatusItem()
        setupHotkey()

        store.onStatusDisplayChanged = { [weak self] in
            self?.updateStatusItemTitle()
        }
        store.onHotkeyPresetChanged = { [weak self] preset in
            self?.hotkeyManager.register(preset: preset)
        }

        updateStatusItemTitle()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.showPopover()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPopover()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.flushOnTermination()
    }

    private func setupEditMenu() {
        let mainMenu = NSMenu()
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")

        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)
        NSApp.mainMenu = mainMenu
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        let fixedSize = NSSize(width: 372, height: 504)
        popover.contentSize = fixedSize

        let container = NSViewController()
        let containerView = NSView(frame: NSRect(origin: .zero, size: fixedSize))
        container.view = containerView

        let rootView = PopoverView(store: store, onQuit: {
            NSApp.terminate(nil)
        })
        let hostingView = NSHostingView(rootView: rootView)
        if #available(macOS 13.0, *) {
            hostingView.sizingOptions = []
        }
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(hostingView)

        NSLayoutConstraint.activate([
            hostingView.topAnchor.constraint(equalTo: containerView.topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
            hostingView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor)
        ])

        popover.contentViewController = container
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.action = #selector(togglePopover(_:))
            button.target = self
        }
    }

    private func setupHotkey() {
        hotkeyManager.onTrigger = { [weak self] in
            self?.togglePopover(nil)
        }
        hotkeyManager.register(preset: store.hotkeyPreset)
    }

    private func showPopover() {
        guard let button = statusItem.button else { return }
        if !popover.isShown {
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        } else {
            NSApp.activate(ignoringOtherApps: true)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    @objc private func togglePopover(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(sender)
        } else {
            showPopover()
        }
    }

    private func updateStatusItemTitle() {
        guard let button = statusItem.button else { return }

        if let session = store.activeSession {
            let elapsed = DurationFormat.short(session.elapsedSeconds(at: store.now))
            let truncatedTitle = truncate(session.title, maxChars: 11)
            let hasIdle = store.pendingIdlePrompt != nil
            let catLabel = session.category.shortName(isEn: store.isEnglish)
            let signature = "active|\(catLabel)|\(truncatedTitle)|\(elapsed)|\(hasIdle)"
            guard signature != lastStatusSignature else { return }
            lastStatusSignature = signature

            button.image = nil
            let attr = NSMutableAttributedString()

            if hasIdle {
                attr.append(NSAttributedString(
                    string: "? ",
                    attributes: [
                        .foregroundColor: NSColor.systemOrange,
                        .font: NSFont.systemFont(ofSize: 12, weight: .bold)
                    ]
                ))
            }

            attr.append(NSAttributedString(
                string: "● ",
                attributes: [
                    .foregroundColor: session.category.nsColor,
                    .font: NSFont.systemFont(ofSize: 11)
                ]
            ))

            attr.append(NSAttributedString(
                string: "[\(catLabel)] \(truncatedTitle) · \(elapsed)",
                attributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
                ]
            ))

            button.attributedTitle = attr
        } else {
            let signature = "idle"
            guard signature != lastStatusSignature else { return }
            lastStatusSignature = signature

            button.attributedTitle = NSAttributedString(string: "")
            let img = NSImage(systemSymbolName: "timer", accessibilityDescription: "Tempo")
            img?.isTemplate = true
            button.image = img
        }
    }

    private func truncate(_ str: String, maxChars: Int) -> String {
        if str.count <= maxChars { return str }
        let idx = str.index(str.startIndex, offsetBy: maxChars)
        return String(str[..<idx]) + "…"
    }
}
