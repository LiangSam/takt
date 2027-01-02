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
            let truncatedTitle = truncate(session.title, maxChars: 12)
            let hasIdle = store.pendingIdlePrompt != nil
            let dotColor = store.nsColor(forCategoryId: session.categoryId)
            let signature = "active|\(session.categoryId)|\(dotColor.description)|\(truncatedTitle)|\(elapsed)|\(hasIdle)"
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
                    .foregroundColor: dotColor,
                    .font: NSFont.systemFont(ofSize: 11)
                ]
            ))

            attr.append(NSAttributedString(
                string: "\(truncatedTitle) · \(elapsed)",
                attributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
                ]
            ))

            button.attributedTitle = attr
        } else {
            let pendingCount = store.autoDraftBlocks.count
            let signature = "idle|\(pendingCount > 0 ? 1 : 0)"
            guard signature != lastStatusSignature else { return }
            lastStatusSignature = signature

            let img = NSImage(systemSymbolName: "timer", accessibilityDescription: "Takt")
            img?.isTemplate = true
            button.image = img

            if pendingCount > 0 {
                // Subtle dot indicator when there are unclaimed auto-captured blocks waiting
                button.attributedTitle = NSAttributedString(
                    string: " •",
                    attributes: [
                        .foregroundColor: NSColor.systemOrange,
                        .font: NSFont.systemFont(ofSize: 10, weight: .bold)
                    ]
                )
            } else {
                button.attributedTitle = NSAttributedString(string: "")
            }
        }
    }

    private func truncate(_ str: String, maxChars: Int) -> String {
        if str.count <= maxChars { return str }
        let idx = str.index(str.startIndex, offsetBy: maxChars)
        return String(str[..<idx]) + "…"
    }
}
