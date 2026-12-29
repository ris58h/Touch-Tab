# Touch-Tab

![Touch-Tab AppSwitcher](https://user-images.githubusercontent.com/511242/185958284-e0f962aa-3f88-4d95-9176-3f3fe49a24c8.gif)

Switch apps with trackpad on macOS.
Use 3-fingers swipe right or 3-fingers swipe left to switch between apps.
Hold after the swipe or swipe slowly to show App Switcher UI.

Want to support? [Buy me a coffee](https://www.buymeacoffee.com/ris58h).

## Installation
1. For **macOS 12 Monterey or later**, download the latest [Touch-Tab.zip](https://github.com/ris58h/Touch-Tab/releases/latest/download/Touch-Tab.zip). For macOS 10.15 Catalina or macOS 11 Big Sur, download [Touch-Tab 1.5.0](https://github.com/ris58h/Touch-Tab/releases/download/v1.5.0/Touch-Tab.zip).
2. Unzip the archive and move `Touch-Tab.app` into the `Applications` folder.
3. Open Touch-Tab from Applications. If macOS says Apple couldn’t verify the app, follow the [first-launch instructions](#macos-blocks-touch-tab-on-first-launch).
4. The app needs access to global trackpad events. Allow Touch-Tab to control your computer in `System Settings > Privacy & Security > Accessibility`. If you had Touch-Tab installed before you may need to remove Touch-Tab from the `Accessibility` list first and add it again.
5. Disable 3-finger swipe between full-screen apps or make it 4-finger in `System Settings > Trackpad > More Gestures > Swipe between full-screen apps`.

## Usage
- Use 3-fingers swipe right or 3-fingers swipe left to switch between apps.
- To swipe with 4 fingers instead, choose `Swipe with > 4 Fingers` in the Touch-Tab status bar menu and turn off `System Settings > Trackpad > More Gestures > Swipe between full-screen apps`. Setting it to 3 fingers isn't enough: macOS then reacts to 4-finger swipes too.
- To go back and forward between apps instead, like in a web browser, choose `Swipe to > Go Back and Forward`. Swipe left to return to the previous app, right to go forward again.
- Hold after the swipe or swipe slowly to show App Switcher UI. Pro tip: you can use 2-fingers scroll to switch apps in App Switcher faster.

### Hide Status Bar Item
Choose `Hide Menu Bar Icon` in the menu, or holding ⌘ drag the item away from the status bar until you see ✖️ (cross icon) then let it go. To recover the item just open the app one more time.

## Troubleshooting
### macOS blocks Touch-Tab on first launch
Touch-Tab is signed ad hoc and hasn’t been notarized by Apple. If you see **“Touch-Tab.app” Not Opened** because Apple couldn’t verify the app, proceed only if you trust the download.

1. Click **Done** to dismiss the warning.
2. Go to **System Settings → Privacy & Security** and scroll down to **Security**.
3. Click **Open Anyway** next to Touch-Tab. Authenticate if prompted, then confirm that you want to open the app.

See [Apple’s guide to safely opening apps](https://support.apple.com/en-us/102445) for screenshots and other warnings.

### It's running but doesn't work
- Check that Touch-Tab is allowed to control your computer in `System Settings > Privacy & Security > Accessibility`.  If you had Touch-Tab installed before you may need to remove Touch-Tab from the `Accessibility` list first and add it again.
- Check that 3-finger swipe is disabled in `System Settings > Trackpad > More Gestures > Swipe between full-screen apps`.
### 3-finger swipe scrolls a content
It's a [known issue](https://github.com/ris58h/Touch-Tab/issues/1). The workaround is to setup `Mission Control` or `App Expose` to use 3-finger swipe in `System Settings > Trackpad > More Gestures`.
### It still doesn't work
Please create an [issue](https://github.com/ris58h/Touch-Tab/issues).
