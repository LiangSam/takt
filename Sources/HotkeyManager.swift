import Carbon
import Foundation

enum HotkeyPreset: String, CaseIterable, Identifiable {
    case optionSpace = "⌥ Space"
    case commandShiftT = "⌘ ⇧ T"
    case controlOptionSpace = "⌃ ⌥ Space"
    case disabled = "关闭"

    var id: String { rawValue }

    func displayName(isEn: Bool) -> String {
        if self == .disabled {
            return isEn ? "Off" : "关闭"
        }
        return rawValue
    }

    var keyCode: UInt32 {
        switch self {
        case .optionSpace, .controlOptionSpace:
            return UInt32(kVK_Space)
        case .commandShiftT:
            return UInt32(kVK_ANSI_T)
        case .disabled:
            return 0
        }
    }

    var modifiers: UInt32 {
        switch self {
        case .optionSpace:
            return UInt32(optionKey)
        case .commandShiftT:
            return UInt32(cmdKey | shiftKey)
        case .controlOptionSpace:
            return UInt32(controlKey | optionKey)
        case .disabled:
            return 0
        }
    }
}

final class HotkeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    var onTrigger: (() -> Void)?

    private static weak var sharedInstance: HotkeyManager?

    init() {
        HotkeyManager.sharedInstance = self
        installHandler()
    }

    deinit {
        unregister()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
        }
    }

    private func installHandler() {
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let callback: EventHandlerUPP = { _, _, _ in
            DispatchQueue.main.async {
                HotkeyManager.sharedInstance?.onTrigger?()
            }
            return noErr
        }
        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventSpec,
            nil,
            &eventHandlerRef
        )
    }

    func register(preset: HotkeyPreset) {
        unregister()
        guard preset != .disabled else { return }

        let hotKeyID = EventHotKeyID(signature: OSType(0x54414B54), id: 1) // "TAKT"
        RegisterEventHotKey(
            preset.keyCode,
            preset.modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
    }
}
