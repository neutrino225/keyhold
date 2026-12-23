import XCTest

final class ChordDetectorTests: XCTestCase {
    private var detector = ChordDetector()

    private func pressBoth(at time: Double = 0) {
        detector.handle(Keys.leftDown, at: time)
        detector.handle(Keys.rightDownAfterLeft, at: time)
    }

    private func releaseBoth(at time: Double) {
        detector.handle(Keys.rightUpLeftHeld, at: time)
        detector.handle(Keys.none, at: time)
    }

    func testFiresOnceAfterHoldDuration() {
        pressBoth()
        XCTAssertTrue(detector.isArming)
        XCTAssertFalse(detector.fire(at: 0.39))
        XCTAssertTrue(detector.fire(at: 0.4))
        XCTAssertFalse(detector.fire(at: 2))
    }

    func testOneCommandKeyNeverArms() {
        detector.handle(Keys.leftDown, at: 0)
        XCTAssertFalse(detector.isArming)
        XCTAssertFalse(detector.fire(at: 5))
    }

    func testReleasingEarlyCancels() {
        pressBoth()
        detector.handle(Keys.rightUpLeftHeld, at: 0.2)
        XCTAssertFalse(detector.isArming)
        XCTAssertFalse(detector.fire(at: 1))
    }

    func testPressingAgainAfterEarlyReleaseRestartsTheHold() {
        pressBoth()
        detector.handle(Keys.rightUpLeftHeld, at: 0.2)
        detector.handle(Keys.rightDownAfterLeft, at: 1)
        XCTAssertFalse(detector.fire(at: 1.3))
        XCTAssertTrue(detector.fire(at: 1.5))
    }

    func testAnotherKeyCancelsUntilBothCommandsAreReleased() {
        pressBoth()
        detector.handle(Keys.aDown, at: 0.1)
        detector.handle(Keys.aUp, at: 0.2)
        XCTAssertFalse(detector.fire(at: 1))

        releaseBoth(at: 1.1)
        pressBoth(at: 2)
        XCTAssertTrue(detector.fire(at: 2.5))
    }

    func testKeyAlreadyHeldPreventsArming() {
        detector.handle(Keys.aDown, at: 0)
        pressBoth(at: 0.1)
        XCTAssertFalse(detector.isArming)
    }

    func testOtherModifierCancels() {
        pressBoth()
        let withShift: Modifiers = [.command, .leftCommand, .rightCommand, .shift]
        detector.handle(.modifiers(withShift, keyCode: 56), at: 0.1)
        XCTAssertFalse(detector.fire(at: 1))
    }

    func testMediaKeyCancels() {
        pressBoth()
        detector.handle(.mediaKey(isDown: true), at: 0.1)
        XCTAssertFalse(detector.fire(at: 1))
    }

    func testCapsLockStateDoesNotBlockTheChord() {
        let capsLock = Modifiers(rawValue: 0x0001_0000)
        detector.handle(.modifiers([.command, .leftCommand, capsLock], keyCode: 55), at: 0)
        detector.handle(.modifiers([.command, .leftCommand, .rightCommand, capsLock], keyCode: 54), at: 0)
        XCTAssertTrue(detector.fire(at: 0.4))
    }

    func testFallsBackToKeyCodesWithoutSideBits() {
        detector.handle(.modifiers(.command, keyCode: CommandKeyCode.left), at: 0)
        detector.handle(.modifiers(.command, keyCode: CommandKeyCode.right), at: 0)
        XCTAssertTrue(detector.fire(at: 0.4))
    }

    func testMissedKeyUpHealsWhenModifiersAreReleased() {
        detector.handle(Keys.aDown, at: 0)  // its key-up never arrives
        pressBoth(at: 1)
        releaseBoth(at: 2)
        pressBoth(at: 3)
        XCTAssertTrue(detector.fire(at: 3.5))
    }

    func testProgress() {
        XCTAssertEqual(detector.progress(at: 0), 0)
        pressBoth()
        XCTAssertEqual(detector.progress(at: 0.2), 0.5, accuracy: 0.001)
        XCTAssertEqual(detector.progress(at: 9), 1)
    }
}
