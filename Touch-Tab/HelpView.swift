import SwiftUI

struct HelpView: View {
    let action: SwipeManager.Action
    let fingerCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            switch action {
            case .history:
                section("Swipe with \(fingerCount) fingers") {
                    Text("**Left:** go back to the previous app.")
                    Text("**Right:** go forward again.")
                    Text("It works like the back and forward buttons of a web browser. One swipe is one step, and the history starts when Touch-Tab opens.")
                }
            case .appSwitcher:
                section("Swipe with \(fingerCount) fingers") {
                    Text("**Left or right:** switch to another app, like ⌘ Tab.")
                    Text("Swipe slowly, or hold after the swipe, to show the App Switcher. Scroll with 2 fingers to choose an app, then lift your fingers.")
                }
            }

            section("If macOS also reacts to the swipe") {
                if fingerCount == 3 {
                    Text("In Trackpad settings, under More Gestures, set **Swipe between full-screen applications** to four fingers or turn it off.")
                } else {
                    Text("In Trackpad settings, under More Gestures, turn off **Swipe between full-screen applications**. Setting it to three fingers isn't enough.")
                }
                Button("Open Trackpad Settings") { SystemSettings.open(.trackpad) }
            }

            section("If nothing happens") {
                Text("Touch-Tab needs Accessibility access. After an update, you may have to remove it from the list and add it again.")
                Button("Open Accessibility Settings") { SystemSettings.open(.accessibility) }
            }

            section("If you hid the menu bar icon") {
                Text("Open Touch-Tab again from the Applications folder to show it.")
            }
        }
        .padding(24)
        .frame(width: 420, alignment: .leading)
    }

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            content().fixedSize(horizontal: false, vertical: true)
        }
    }
}

enum SystemSettings: String {
    case accessibility = "com.apple.preference.security?Privacy_Accessibility"
    case trackpad = "com.apple.preference.trackpad"

    static func open(_ pane: SystemSettings) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:\(pane.rawValue)")!)
    }
}

struct HelpView_Previews: PreviewProvider {
    static var previews: some View {
        HelpView(action: .history, fingerCount: 4)
    }
}
