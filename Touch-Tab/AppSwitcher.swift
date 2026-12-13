import Cocoa

struct AppSwitcher {
    let post: (CGEvent) -> Void

    private let keyboardEventSource = CGEventSource(stateID: CGEventSourceStateID.hidSystemState)
    private let tabKey = CGKeyCode(0x30)
    private let leftCommandKey = CGKeyCode(0x37)

    func selectInAppSwitcher() {
        postKeyEvent(key: leftCommandKey, down: false)
    }

    func cmdTab() {
        postKeyEvent(key: tabKey, down: true, flags: .maskCommand)
        postKeyEvent(key: tabKey, down: false, flags: .maskCommand)
    }

    func cmdShiftTab() {
        postKeyEvent(key: tabKey, down: true, flags: [.maskCommand, .maskShift])
        postKeyEvent(key: tabKey, down: false, flags: [.maskCommand, .maskShift])
    }

    private func postKeyEvent(key: CGKeyCode, down: Bool, flags: CGEventFlags = []) {
        if let event = CGEvent(keyboardEventSource: keyboardEventSource, virtualKey: key, keyDown: down) {
            event.flags = flags
            post(event)
        }
    }
}
