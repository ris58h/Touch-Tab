import Cocoa

class SwipeManager {
    private let accVelXThreshold: Float = 0.07
    // TODO: figure out the real value of the delay.
    private let appSwitcherUIDelay: Double = 0.2

    private static var eventTap: CFMachPort? = nil
    private static let shared = SwipeManager(appSwitcher: AppSwitcher { $0.post(tap: .cghidEventTap) })

    private let appSwitcher: AppSwitcher
    private let now: () -> Date

    init(appSwitcher: AppSwitcher, now: @escaping () -> Date = Date.init) {
        self.appSwitcher = appSwitcher
        self.now = now
    }

    // Event state.
    private var accVelX: Float = 0
    private var prevTouchPositions: [String: NSPoint] = [:]
    // Gesture state. Gesture may consists of multiple events.
    private var startTime: Date? = nil

    //TODO: move it somewhere else?
    private func listener(_ eventType: EventType) {
        switch eventType {
        case .startOrContinue(.left):
            appSwitcher.cmdShiftTab()
        case .startOrContinue(.right):
            appSwitcher.cmdTab()
        case .end:
            appSwitcher.selectInAppSwitcher()
        }
    }

    static func start() {
        if eventTap != nil {
            debugPrint("SwipeManager is already started")
            return
        }
        debugPrint("SwipeManager start")
        eventTap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: NSEvent.EventTypeMask.gesture.rawValue,
            callback: { proxy, type, cgEvent, userInfo in
                return SwipeManager.eventHandler(proxy: proxy, eventType: type, cgEvent: cgEvent, userInfo: userInfo)
            },
            userInfo: nil
        )
        if eventTap == nil {
            debugPrint("SwipeManager couldn't create event tap")
            return
        }
        
        let runLoopSource = CFMachPortCreateRunLoopSource(nil, eventTap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, CFRunLoopMode.commonModes)
        CGEvent.tapEnable(tap: eventTap!, enable: true)
    }
    
    private static func eventHandler(proxy: CGEventTapProxy, eventType: CGEventType, cgEvent: CGEvent, userInfo: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
        if eventType.rawValue == NSEvent.EventType.gesture.rawValue, let nsEvent = NSEvent(cgEvent: cgEvent) {
            shared.handle(nsEvent.allTouches())
        } else if (eventType == .tapDisabledByUserInput || eventType == .tapDisabledByTimeout) {
            debugPrint("SwipeManager tap disabled", eventType.rawValue)
            shared.endGesture()
            CGEvent.tapEnable(tap: eventTap!, enable: true)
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
        case 2: processTwoFingers()
        case 3: processThreeFingers(touches: touches)
        default: endGesture()
        }
    }

    private func processTwoFingers() {
        // Two fingers scrolling in App Switcher is OK but we shouldn't accumulate gesture velocity here.
        clearEventState()
    }

    private func processThreeFingers(touches: Set<NSTouch>) {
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
            if now().timeIntervalSince(startTime) < appSwitcherUIDelay {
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
