import Cocoa
import XCTest

final class SwipeManagerTests: XCTestCase {
    private final class Finger: NSTouch, @unchecked Sendable {
        private let id: NSNumber
        private let point: NSPoint
        private let ended: Bool

        init(id: Int, x: CGFloat, y: CGFloat, ended: Bool) {
            self.id = NSNumber(value: id)
            self.point = NSPoint(x: x, y: y)
            self.ended = ended
            super.init()
        }

        override var identity: NSCopying & NSObjectProtocol { id }
        override var normalizedPosition: NSPoint { point }
        override var phase: NSTouch.Phase { ended ? .ended : .moved }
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
    private lazy var manager = SwipeManager(
        appSwitcher: AppSwitcher { [unowned self] event in
            events.append(KeyEvent(key: event.getIntegerValueField(.keyboardEventKeycode),
                                   type: event.type, flags: event.flags))
        },
        now: { [unowned self] in time }
    )

    private func frame(_ x: CGFloat, y: CGFloat = 0.5, count: Int = 3, ended: Bool = false, firstID: Int = 0) {
        manager.handle(Set((0..<count).map {
            Finger(id: firstID + $0, x: x, y: y, ended: ended)
        }))
    }

    func testRightSwipePressesCommandTabUntilLift() {
        frame(0.5)
        frame(0.6)
        XCTAssertEqual(events, forward)
        frame(0.6, ended: true)
        XCTAssertEqual(events, forward + release)
    }

    func testLeftSwipePressesCommandShiftTabUntilLift() {
        frame(0.5)
        frame(0.4)
        XCTAssertEqual(events, backward)
        frame(0.4, ended: true)
        XCTAssertEqual(events, backward + release)
    }

    func testShortSwipeDoesNotSwitch() {
        frame(0.5)
        frame(0.54)
        frame(0.54, ended: true)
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
            Finger(id: 0, x: 0.4, y: 0.5, ended: false),
            Finger(id: 1, x: 0.8, y: 0.5, ended: false),
            Finger(id: 2, x: 0.8, y: 0.5, ended: false)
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

    func testEmptyFrameDoesNotEndGesture() {
        frame(0.5)
        frame(0.6)
        manager.handle([])
        XCTAssertEqual(events, forward)
        frame(0.6, ended: true)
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
        frame(0.5, ended: true)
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
        frame(0.6, count: 1, ended: true)
        XCTAssertEqual(events, forward + release)
    }

    func testSeparateShortSwipesDoNotAccumulate() {
        frame(0.5)
        frame(0.54)
        frame(0.54, ended: true)
        XCTAssertTrue(events.isEmpty)

        frame(0.5, firstID: 3)
        frame(0.54, firstID: 3)
        frame(0.54, ended: true, firstID: 3)
        XCTAssertEqual(events, [])
    }

    func testShortSwipeDoesNotReduceNextSwipeInOppositeDirection() {
        frame(0.5)
        frame(0.54)
        frame(0.54, ended: true)

        frame(0.5, firstID: 3)
        frame(0.41, firstID: 3)
        frame(0.41, ended: true, firstID: 3)
        XCTAssertEqual(events, backward + release)
    }

    func testReusedTouchIDsDoNotCarryOverPreviousPositions() {
        frame(0.3)
        frame(0.3, ended: true)

        frame(0.6)
        frame(0.6, ended: true)
        XCTAssertEqual(events, [])
    }
}
