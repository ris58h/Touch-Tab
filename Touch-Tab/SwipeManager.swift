import Cocoa

class SwipeManager {
    enum Action: String, CaseIterable {
        case appSwitcher
        case history
    }

    private static let actionKey = "SwipeAction"
    static let supportedFingerCounts = [3, 4]
    private static let fingerCountKey = "FingerCount"

    private let accVelXThreshold: Float = 0.07
    // TODO: figure out the real value of the delay.
    private let appSwitcherUIDelay: Double = 0.2

    private static var eventTap: CFMachPort? = nil
    private static let shared = SwipeManager(
        appSwitcher: AppSwitcher { $0.post(tap: .cghidEventTap) },
        fingerCount: savedFingerCount(),
        action: savedAction()
    )

    private let appSwitcher: AppSwitcher
    private let now: () -> Date
    private var fingerCount: Int
    private var action: Action
    private let history: AppHistory

    init(appSwitcher: AppSwitcher, fingerCount: Int = 3, action: Action = .appSwitcher, history: AppHistory = .shared, now: @escaping () -> Date = Date.init) {
        self.appSwitcher = appSwitcher
        self.fingerCount = fingerCount
        self.action = action
        self.history = history
        self.now = now
    }

    static var fingerCount: Int {
        get { shared.fingerCount }
        set {
            shared.fingerCount = newValue
            UserDefaults.standard.set(newValue, forKey: fingerCountKey)
        }
    }

    static var action: Action {
        get { shared.action }
        set {
            shared.action = newValue
            UserDefaults.standard.set(newValue.rawValue, forKey: actionKey)
        }
    }

    static func savedAction(in defaults: UserDefaults = .standard) -> Action {
        defaults.string(forKey: actionKey).flatMap(Action.init) ?? .appSwitcher
    }

    static func savedFingerCount(in defaults: UserDefaults = .standard) -> Int {
        let saved = defaults.integer(forKey: fingerCountKey)
        return supportedFingerCounts.contains(saved) ? saved : 3
    }

    // Event state.
    private var accVelX: Float = 0
    private var prevTouchPositions: [String: NSPoint] = [:]
    // Gesture state. Gesture may consists of multiple events.
    private var startTime: Date? = nil

    //TODO: move it somewhere else?
    private func listener(_ eventType: EventType) {
        if action == .history {
            switch eventType {
            case .startOrContinue(.left): history.goBack()
            case .startOrContinue(.right): history.goForward()
            case .end: break
            }
            return
        }

        switch eventType {
        case .startOrContinue(.left):
            appSwitcher.cmdShiftTab()
        case .startOrContinue(.right):
            appSwitcher.cmdTab()
        case .end:
            appSwitcher.selectInAppSwitcher()
        }
    }

    enum StartupState {
        case needsAccessibility
        case retrying
        case running
    }

    @discardableResult
    static func start(hasAccess: Bool,
                      checkAccess: @escaping () -> Bool = AXIsProcessTrusted,
                      installTap: @escaping () -> Bool = installEventTap,
                      onStateChange: @escaping (StartupState) -> Void) -> Timer? {
        var state: StartupState?
        func attempt(_ trusted: Bool) -> Bool {
            let next: StartupState
            if trusted {
                next = installTap() ? .running : .retrying
            } else {
                next = .needsAccessibility
            }
            if state != next {
                state = next
                onStateChange(next)
            }
            return next == .running
        }

        guard !attempt(hasAccess) else { return nil }
        return Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { timer in
            if attempt(checkAccess()) {
                timer.invalidate()
            }
        }
    }

    private static func installEventTap() -> Bool {
        if eventTap != nil { return true }
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: NSEvent.EventTypeMask.gesture.rawValue,
            callback: { proxy, type, cgEvent, userInfo in
                return SwipeManager.eventHandler(proxy: proxy, eventType: type, cgEvent: cgEvent, userInfo: userInfo)
            },
            userInfo: nil
        ), let source = CFMachPortCreateRunLoopSource(nil, tap, 0) else {
            return false
        }

        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, CFRunLoopMode.commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        guard CGEvent.tapIsEnabled(tap: tap) else {
            CFMachPortInvalidate(tap)
            return false
        }
        eventTap = tap
        return true
    }
    
    private static func eventHandler(proxy: CGEventTapProxy, eventType: CGEventType, cgEvent: CGEvent, userInfo: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
        if eventType.rawValue == NSEvent.EventType.gesture.rawValue, let nsEvent = NSEvent(cgEvent: cgEvent) {
            shared.handle(nsEvent.allTouches())
        } else if (eventType == .tapDisabledByUserInput || eventType == .tapDisabledByTimeout) {
            debugPrint("SwipeManager tap disabled", eventType.rawValue)
            shared.endGesture()
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
        }
        return Unmanaged.passUnretained(cgEvent)
    }
    
    func handle(_ touches: Set<NSTouch>) {
        // Sometimes there are empty touch events that we have to skip. There are no empty touch events if Mission Control or App Expose use 3-finger swipes though.
        if touches.isEmpty {
            return
        }
        if touches.contains(where: { $0.phase == .cancelled }) || touches.allSatisfy({ $0.phase == .ended }) {
            endGesture()
            return
        }

        switch touches.count {
        case fingerCount: processSwipe(touches: touches)
        case 2..<fingerCount: processFewerFingers()
        default: endGesture()
        }
    }

    private func processFewerFingers() {
        // Fingers don't land or lift all at once, so having fewer of them for a moment shouldn't end the gesture.
        // Two fingers scrolling in App Switcher is OK but we shouldn't accumulate gesture velocity here.
        clearEventState()
    }

    private func processSwipe(touches: Set<NSTouch>) {
        let velX = horizontalSwipeVelocity(touches: touches)
        // We don't care about non-horizontal swipes.
        if velX == nil {
            return
        }

        accVelX += velX!
        // Not enough swiping.
        if abs(accVelX) < accVelXThreshold {
            return
        }

        if let startTime = startTime {
            // One swipe is one step in the history.
            if action == .history || now().timeIntervalSince(startTime) < appSwitcherUIDelay {
                // We skip subsequent events until App Switcher UI is shown.
                clearEventState()
                return
            }
        } else {
            startTime = now()
        }

        startOrContinueGesture()
        clearEventState()
    }

    private func endGesture() {
        if startTime != nil {
            listener(.end)
            startTime = nil
        }
        clearEventState()
    }

    private func clearEventState() {
        accVelX = 0
        prevTouchPositions.removeAll()
    }

    private func startOrContinueGesture() {
        let direction: EventType.Direction = accVelX < 0 ? .left : .right
        listener(.startOrContinue(direction: direction))
    }

    private func horizontalSwipeVelocity(touches: Set<NSTouch>) -> Float? {
        var allRight = true
        var allLeft = true
        var sumVelX = Float(0)
        var sumVelY = Float(0)
        for touch in touches {
            let (velX, velY) = touchVelocity(touch)
            allRight = allRight && velX >= 0
            allLeft = allLeft && velX <= 0
            sumVelX += velX
            sumVelY += velY

            if touch.phase == .ended {
                prevTouchPositions.removeValue(forKey: "\(touch.identity)")
            } else {
                prevTouchPositions["\(touch.identity)"] = touch.normalizedPosition
            }
        }
        // All fingers should move in the same direction.
        if !allRight && !allLeft {
            return nil
        }

        let velX = sumVelX / Float(touches.count)
        let velY = sumVelY / Float(touches.count)
        // Only horizontal swipes are interesting.
        if abs(velX) <= abs(velY) {
            return nil
        }

        return velX
    }
    
    private func touchVelocity(_ touch: NSTouch) -> (Float, Float) {
        guard let prevPosition = prevTouchPositions["\(touch.identity)"] else {
            return (0, 0)
        }
        let position = touch.normalizedPosition
        return (Float(position.x - prevPosition.x), Float(position.y - prevPosition.y))
    }

    enum EventType {
        case startOrContinue(direction: Direction)
        case end

        enum Direction {
            case left
            case right
        }
    }
}
