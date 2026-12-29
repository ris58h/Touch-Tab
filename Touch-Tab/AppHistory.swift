import Cocoa

/// Browser-like history of the applications the user has switched to.
class AppHistory {
    static let shared = AppHistory(activate: { pid in
        NSRunningApplication(processIdentifier: pid)?.activate(options: [])
    })

    private let maxLength = 100
    // Activations we asked for are reported back asynchronously, they shouldn't be recorded as new ones.
    private let pendingTimeout: TimeInterval = 1

    private let activate: (pid_t) -> Void
    private let now: () -> Date

    private(set) var entries: [pid_t] = []
    private(set) var index = -1
    private var pending: [(pid: pid_t, time: Date)] = []

    init(activate: @escaping (pid_t) -> Void, now: @escaping () -> Date = Date.init) {
        self.activate = activate
        self.now = now
    }

    func startTracking(_ workspace: NSWorkspace = .shared) {
        if let app = workspace.frontmostApplication, app.activationPolicy == .regular {
            didActivate(app.processIdentifier)
        }
        observe(workspace, NSWorkspace.didActivateApplicationNotification) { [weak self] app in
            if app.activationPolicy == .regular {
                self?.didActivate(app.processIdentifier)
            }
        }
        observe(workspace, NSWorkspace.didTerminateApplicationNotification) { [weak self] app in
            self?.didTerminate(app.processIdentifier)
        }
    }

    private func observe(_ workspace: NSWorkspace, _ name: Notification.Name, _ handler: @escaping (NSRunningApplication) -> Void) {
        workspace.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { notification in
            if let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication {
                handler(app)
            }
        }
    }

    func goBack() { go(to: index - 1) }

    func goForward() { go(to: index + 1) }

    private func go(to newIndex: Int) {
        guard entries.indices.contains(newIndex) else { return }
        index = newIndex
        let pid = entries[newIndex]
        pending.append((pid, now()))
        activate(pid)
    }

    func didActivate(_ pid: pid_t) {
        pending.removeAll { now().timeIntervalSince($0.time) > pendingTimeout }
        if let i = pending.firstIndex(where: { $0.pid == pid }) {
            pending.removeSubrange(...i)
            return
        }
        if index >= 0 && entries[index] == pid { return }

        // Like in a browser, going somewhere new drops everything that was ahead.
        entries.removeSubrange((index + 1)...)
        entries.append(pid)
        if entries.count > maxLength {
            entries.removeFirst()
        }
        index = entries.count - 1
    }

    func didTerminate(_ pid: pid_t) {
        pending.removeAll { $0.pid == pid }
        var kept: [pid_t] = []
        var newIndex = -1
        for (i, entry) in entries.enumerated() {
            if entry != pid && entry != kept.last {
                kept.append(entry)
            }
            if i <= index {
                newIndex = kept.count - 1
            }
        }
        entries = kept
        index = kept.isEmpty ? -1 : max(newIndex, 0)
    }
}
