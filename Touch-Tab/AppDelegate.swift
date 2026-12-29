import Cocoa
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    private static let statusIcon = templateImage(named: "StatusIcon")
    private static let statusIconWarning = templateImage(named: "StatusIcon-Warning")

    private var statusBarItem: NSStatusItem!
    private var aboutWindow: NSWindow!
    private var helpWindow: NSWindow!

    private static func templateImage(named: String) -> NSImage? {
        let image = NSImage(named: named)
        image?.isTemplate = true
        return image
    }

    func applicationDidFinishLaunching(_ aNotification: Notification) {
        #if DEBUG
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" {
            return
        }
        #endif

        createStatusBarItem()
        AppHistory.shared.startTracking()
        SwipeManager.start(hasAccess: PrivacyHelper.isProcessTrustedWithPrompt()) { [weak self] state in
            self?.updateStatusBarItem(state)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        statusBarItem.isVisible=true
        return true
    }

    private func createStatusBarItem() {
        statusBarItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusBarItem.behavior = .removalAllowed
    }

    private func updateStatusBarItem(_ state: SwipeManager.StartupState) {
        let menu = NSMenu()
        statusBarItem.button?.image = state == .running ? AppDelegate.statusIcon : AppDelegate.statusIconWarning
        statusBarItem.button?.toolTip = BundleInfo.displayName()

        switch state {
        case .needsAccessibility:
            let warning = NSMenuItem(title: "No Accessibility Access", action: nil, keyEquivalent: "")
            warning.image = AppDelegate.templateImage(named: "MenuItem-Warning")
            warning.toolTip = "Grant access to this application in Privacy & Security settings, located in System Settings"
            warning.isEnabled = false
            menu.addItem(warning)
            menu.addItem(withTitle: "Authorize...", action: #selector(openPrivacyAccessibility), keyEquivalent: "")
            menu.addItem(.separator())
        case .retrying:
            let message = "Swipe detection unavailable. Retrying…"
            statusBarItem.button?.toolTip = message
            menu.addItem(withTitle: message, action: nil, keyEquivalent: "").isEnabled = false
            menu.addItem(.separator())
        case .running:
            break
        }

        menu.addItem(createActionMenuItem())
        menu.addItem(createFingerCountMenuItem())
        menu.addItem(.separator())
        menu.addItem(withTitle: "Help", action: #selector(showHelp), keyEquivalent: "")
        menu.addItem(
            withTitle: "About \(BundleInfo.displayName())",
            action: #selector(AppDelegate.showAbout),
            keyEquivalent: "")
        menu.addItem(
            withTitle: "Hide Menu Bar Icon",
            action: #selector(AppDelegate.hideStatusBarItem),
            keyEquivalent: ""
        ).toolTip = "Open \(BundleInfo.displayName()) again to show the icon"
        menu.addItem(
            withTitle: "Quit",
            action: #selector(AppDelegate.quit),
            keyEquivalent: "")
        statusBarItem.menu = menu
    }

    private func createActionMenuItem() -> NSMenuItem {
        let submenu = NSMenu()
        for action in SwipeManager.Action.allCases {
            let title = action == .history ? "Go Back and Forward" : "Show App Switcher"
            let item = submenu.addItem(withTitle: title, action: #selector(selectAction), keyEquivalent: "")
            item.representedObject = action
            item.state = action == SwipeManager.action ? .on : .off
        }
        let menuItem = NSMenuItem(title: "Swipe to", action: nil, keyEquivalent: "")
        menuItem.submenu = submenu
        return menuItem
    }

    @objc private func selectAction(_ sender: NSMenuItem) {
        guard let action = sender.representedObject as? SwipeManager.Action else { return }
        SwipeManager.action = action
        sender.menu?.items.forEach { $0.state = $0 == sender ? .on : .off }
    }

    private func createFingerCountMenuItem() -> NSMenuItem {
        let submenu = NSMenu()
        for count in SwipeManager.supportedFingerCounts {
            let item = submenu.addItem(withTitle: "\(count) Fingers", action: #selector(selectFingerCount), keyEquivalent: "")
            item.tag = count
            item.state = count == SwipeManager.fingerCount ? .on : .off
        }
        let menuItem = NSMenuItem(title: "Swipe with", action: nil, keyEquivalent: "")
        menuItem.submenu = submenu
        return menuItem
    }

    @objc private func selectFingerCount(_ sender: NSMenuItem) {
        SwipeManager.fingerCount = sender.tag
        sender.menu?.items.forEach { $0.state = $0 == sender ? .on : .off }
    }

    @objc private func openPrivacyAccessibility() {
        SystemSettings.open(.accessibility)
    }

    @objc private func hideStatusBarItem() {
        // Shown again in applicationShouldHandleReopen.
        statusBarItem.isVisible = false
    }

    @objc private func quit() {
        NSApplication.shared.terminate(self)
    }

    @objc private func showHelp() {
        if helpWindow == nil {
            helpWindow = NSWindow(contentRect: .zero, styleMask: [.closable, .titled], backing: .buffered, defer: true)
            helpWindow.isReleasedWhenClosed = false
            helpWindow.title = "\(BundleInfo.displayName()) Help"
        }
        // The text depends on the current options.
        helpWindow.contentViewController = NSHostingController(
            rootView: HelpView(action: SwipeManager.action, fingerCount: SwipeManager.fingerCount).fixedSize())
        helpWindow.center()
        helpWindow.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func showAbout() {
        if aboutWindow == nil {
            aboutWindow = NSWindow(contentViewController: NSHostingController(rootView: AboutView().fixedSize()))
            aboutWindow.styleMask = [.closable, .titled]
            aboutWindow.title = ""
        }
        aboutWindow.center()
        aboutWindow.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
