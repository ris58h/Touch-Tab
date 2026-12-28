import Cocoa
import XCTest

final class SwipeManagerTests: XCTestCase {
    private final class Finger: NSTouch, @unchecked Sendable {
        private let id: NSNumber
        private let point: NSPoint
        private let touchPhase: NSTouch.Phase

        init(id: Int, x: CGFloat, y: CGFloat, phase: NSTouch.Phase = .moved) {
            self.id = NSNumber(value: id)
            self.point = NSPoint(x: x, y: y)
            self.touchPhase = phase
            super.init()
        }

        override var identity: NSCopying & NSObjectProtocol { id }
        override var normalizedPosition: NSPoint { point }
        override var phase: NSTouch.Phase { touchPhase }
    }

    private struct KeyEvent: Equatable, CustomStringConvertible {
        let key: Int64
        let type: CGEventType
        let flags: CGEventFlags

        var description: String {
            "key=\(key) type=\(type.rawValue) flags=\(flags.rawValue)"
        }
    }

    private let forward = [
        KeyEvent(key: 0x30, type: .keyDown, flags: .maskCommand),
        KeyEvent(key: 0x30, type: .keyUp, flags: .maskCommand)
    ]
    private let backward = [
        KeyEvent(key: 0x30, type: .keyDown, flags: [.maskCommand, .maskShift]),
        KeyEvent(key: 0x30, type: .keyUp, flags: [.maskCommand, .maskShift])
    ]
    private let release = [KeyEvent(key: 0x37, type: .flagsChanged, flags: [])]

    private var events: [KeyEvent] = []
    private var time = Date(timeIntervalSinceReferenceDate: 0)
    private lazy var manager = makeManager(fingerCount: 3)

    private func makeManager(fingerCount: Int) -> SwipeManager {
        SwipeManager(
            appSwitcher: AppSwitcher { [unowned self] event in
                events.append(KeyEvent(key: event.getIntegerValueField(.keyboardEventKeycode),
                                       type: event.type, flags: event.flags))
            },
            fingerCount: fingerCount,
            now: { [unowned self] in time }
        )
    }

    private func frame(_ x: CGFloat, y: CGFloat = 0.5, count: Int = 3, phase: NSTouch.Phase = .moved, firstID: Int = 0) {
        manager.handle(Set((0..<count).map {
            Finger(id: firstID + $0, x: x, y: y, phase: phase)
        }))
    }

    func testRightSwipePressesCommandTabUntilLift() {
        frame(0.5)
        frame(0.6)
        XCTAssertEqual(events, forward)
        frame(0.6, phase: .ended)
        XCTAssertEqual(events, forward + release)
    }

    func testLeftSwipePressesCommandShiftTabUntilLift() {
        frame(0.5)
        frame(0.4)
        XCTAssertEqual(events, backward)
        frame(0.4, phase: .ended)
        XCTAssertEqual(events, backward + release)
    }

    func testShortSwipeDoesNotSwitch() {
        frame(0.5)
        frame(0.54)
        frame(0.54, phase: .ended)
        XCTAssertTrue(events.isEmpty)
    }

    func testSmallMovementsAccumulateWithinOneSwipe() {
        frame(0.5)
        frame(0.54)
        XCTAssertTrue(events.isEmpty)
        frame(0.58)
        XCTAssertEqual(events, forward)
    }

    func testVerticalMotionIsIgnored() {
        frame(0.5)
        frame(0.61, y: 0.72)
        XCTAssertTrue(events.isEmpty)
    }

    func testDiagonalMotionIsIgnored() {
        frame(0.5)
        frame(0.625, y: 0.625)
        XCTAssertTrue(events.isEmpty)
    }

    func testFingersMustMoveInTheSameDirection() {
        frame(0.5)
        manager.handle([
            Finger(id: 0, x: 0.4, y: 0.5),
            Finger(id: 1, x: 0.8, y: 0.5),
            Finger(id: 2, x: 0.8, y: 0.5)
        ])
        XCTAssertTrue(events.isEmpty)
    }

    func testTwoAndFourFingersDoNotStartSwitching() {
        for count in [2, 4] {
            frame(0.5, count: count)
            frame(0.7, count: count)
        }
        XCTAssertTrue(events.isEmpty)
    }

    func testFourFingerSwipeSwitchesWhenSelected() {
        manager = makeManager(fingerCount: 4)
        frame(0.5, count: 4)
        frame(0.6, count: 4)
        XCTAssertEqual(events, forward)
        frame(0.6, count: 4, phase: .ended)
        XCTAssertEqual(events, forward + release)
    }

    func testOtherFingerCountsDoNotStartSwitchingWhenFourSelected() {
        manager = makeManager(fingerCount: 4)
        for count in [2, 3, 5] {
            frame(0.5, count: count)
            frame(0.7, count: count)
        }
        XCTAssertTrue(events.isEmpty)
    }

    func testFourFingerGestureSurvivesFingersLandingAndLiftingOneAtATime() {
        manager = makeManager(fingerCount: 4)
        frame(0.5, count: 2)
        frame(0.5, count: 3)
        frame(0.5, count: 4)
        frame(0.6, count: 4)
        frame(0.6, count: 3)
        frame(0.9, count: 3)
        frame(0.9, count: 2)
        XCTAssertEqual(events, forward)
        frame(0.9, count: 1)
        XCTAssertEqual(events, forward + release)
    }

    func testSavedFingerCountFallsBackToThree() throws {
        let suite = "SwipeManagerTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertEqual(SwipeManager.savedFingerCount(in: defaults), 3)
        defaults.set(4, forKey: "FingerCount")
        XCTAssertEqual(SwipeManager.savedFingerCount(in: defaults), 4)
        defaults.set(7, forKey: "FingerCount")
        XCTAssertEqual(SwipeManager.savedFingerCount(in: defaults), 3)
    }

    func testEmptyFrameDoesNotEndGesture() {
        frame(0.5)
        frame(0.6)
        manager.handle([])
        XCTAssertEqual(events, forward)
        frame(0.6, phase: .ended)
        XCTAssertEqual(events, forward + release)
    }

    func testCancellationReleasesCommandOnceAndAllowsImmediateNextSwipe() {
        frame(0.5)
        frame(0.6)
        frame(0.6, phase: .cancelled)
        XCTAssertEqual(events, forward + release)

        frame(0.6, phase: .ended)
        frame(0.6)
        frame(0.5)
        frame(0.5, phase: .ended)
        XCTAssertEqual(events, forward + release + backward + release)
    }

    func testCancellationDiscardsPartialMovementAndTouchPositions() {
        frame(0.5)
        frame(0.54)
        frame(0.54, phase: .cancelled)
        frame(0.7)
        frame(0.74)
        frame(0.74, phase: .ended)
        XCTAssertEqual(events, [])
    }

    func testCancelledTouchCannotCompleteASwipe() {
        frame(0.5)
        manager.handle([
            Finger(id: 0, x: 0.6, y: 0.5, phase: .cancelled),
            Finger(id: 1, x: 0.6, y: 0.5),
            Finger(id: 2, x: 0.6, y: 0.5)
        ])
        XCTAssertEqual(events, [])
    }

    func testCancellationDuringTwoFingerScrollReleasesCommand() {
        frame(0.5)
        frame(0.6)
        frame(0.6, count: 2)
        frame(0.6, count: 2, phase: .cancelled)
        XCTAssertEqual(events, forward + release)
    }

    func testRepeatIsSuppressedUntilSwitcherAppears() {
        frame(0.5)
        frame(0.6)
        time.addTimeInterval(0.19)
        frame(0.61)
        frame(0.74)
        XCTAssertEqual(events, forward)
    }

    func testCanReverseDirectionAfterDelay() {
        frame(0.5)
        frame(0.6)
        time.addTimeInterval(0.25)
        frame(0.6)
        frame(0.5)
        frame(0.5, phase: .ended)
        XCTAssertEqual(events, forward + backward + release)
    }

    func testTwoFingerScrollKeepsSwitcherOpen() {
        frame(0.5)
        frame(0.6)
        frame(0.6, count: 2)
        frame(0.9, count: 2)
        XCTAssertEqual(events, forward)
    }

    func testLiftingFingersOneAtATimeReleasesCommandOnce() {
        frame(0.5)
        frame(0.6)
        frame(0.6, count: 1)
        XCTAssertEqual(events, forward + release)
        frame(0.6, count: 1, phase: .ended)
        XCTAssertEqual(events, forward + release)
    }

    func testSeparateShortSwipesDoNotAccumulate() {
        frame(0.5)
        frame(0.54)
        frame(0.54, phase: .ended)
        XCTAssertTrue(events.isEmpty)

        frame(0.5, firstID: 3)
        frame(0.54, firstID: 3)
        frame(0.54, phase: .ended, firstID: 3)
        XCTAssertEqual(events, [])
    }

    func testShortSwipeDoesNotReduceNextSwipeInOppositeDirection() {
        frame(0.5)
        frame(0.54)
        frame(0.54, phase: .ended)

        frame(0.5, firstID: 3)
        frame(0.41, firstID: 3)
        frame(0.41, phase: .ended, firstID: 3)
        XCTAssertEqual(events, backward + release)
    }

    func testReusedTouchIDsDoNotCarryOverPreviousPositions() {
        frame(0.3)
        frame(0.3, phase: .ended)

        frame(0.6)
        frame(0.6, phase: .ended)
        XCTAssertEqual(events, [])
    }
}

final class SwipeManagerStartupTests: XCTestCase {
    private var trusted = true
    private var tapAvailable = false
    private var attempts = 0
    private var states: [SwipeManager.StartupState] = []
    private var timer: Timer?

    override func tearDown() {
        timer?.invalidate()
        super.tearDown()
    }

    private func start() {
        timer = SwipeManager.start(
            hasAccess: trusted,
            checkAccess: { self.trusted },
            installTap: {
                self.attempts += 1
                return self.tapAvailable
            },
            onStateChange: { self.states.append($0) }
        )
    }

    func testImmediateSuccessDoesNotSchedulePolling() {
        tapAvailable = true
        start()
        XCTAssertEqual(states, [.running])
        XCTAssertEqual(attempts, 1)
        XCTAssertNil(timer)
    }

    func testTapFailureRetriesUntilSuccessAndStopsPolling() throws {
        start()
        XCTAssertEqual(states, [.retrying])
        let timer = try XCTUnwrap(timer)
        timer.fire()
        XCTAssertEqual(attempts, 2)
        XCTAssertEqual(states, [.retrying])

        tapAvailable = true
        timer.fire()
        XCTAssertEqual(attempts, 3)
        XCTAssertEqual(states, [.retrying, .running])
        XCTAssertFalse(timer.isValid)
    }

    func testPermissionGrantAloneDoesNotClearWarning() throws {
        trusted = false
        start()
        let timer = try XCTUnwrap(timer)
        timer.fire()
        XCTAssertEqual(attempts, 0)
        XCTAssertEqual(states, [.needsAccessibility])

        trusted = true
        timer.fire()
        XCTAssertEqual(states, [.needsAccessibility, .retrying])
        XCTAssertTrue(timer.isValid)

        tapAvailable = true
        timer.fire()
        XCTAssertEqual(states, [.needsAccessibility, .retrying, .running])
        XCTAssertFalse(timer.isValid)
    }

    func testLosingPermissionWhileRetryingPausesTapCreation() throws {
        start()
        let timer = try XCTUnwrap(timer)
        trusted = false
        timer.fire()
        XCTAssertEqual(attempts, 1)
        XCTAssertEqual(states, [.retrying, .needsAccessibility])

        trusted = true
        tapAvailable = true
        timer.fire()
        XCTAssertEqual(states, [.retrying, .needsAccessibility, .running])
        XCTAssertFalse(timer.isValid)
    }
}
