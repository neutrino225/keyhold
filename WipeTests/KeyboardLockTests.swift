import XCTest

private final class FakeClock {
    var time = 100.0
}

@MainActor
final class KeyboardLockTests: XCTestCase {
    private let clock = FakeClock()
    /// Slightly over the hold duration, to stay clear of floating-point error.
    private let hold = 0.41

    private func makeLock(autoUnlock: Double? = nil) -> KeyboardLock {
        KeyboardLock(autoUnlockDelay: autoUnlock) { [clock] in clock.time }
    }

    private func advance(_ seconds: Double, _ lock: KeyboardLock) {
        clock.time += seconds
        lock.tick()
    }

    /// Presses both ⌘ keys and returns whether each press was delivered.
    @discardableResult
    private func pressBoth(_ lock: KeyboardLock) -> [Bool] {
        [lock.handle(Keys.leftDown), lock.handle(Keys.rightDownAfterLeft)]
    }

    @discardableResult
    private func releaseBoth(_ lock: KeyboardLock) -> [Bool] {
        [lock.handle(Keys.rightUpLeftHeld), lock.handle(Keys.none)]
    }

    func testHoldingBothCommandsLocksAndUnlocks() {
        let lock = makeLock()
        pressBoth(lock)
        XCTAssertEqual(lock.phase, .arming)
        advance(hold, lock)
        XCTAssertEqual(lock.phase, .locked)
        releaseBoth(lock)

        pressBoth(lock)
        XCTAssertEqual(lock.phase, .disarming)
        advance(0.2, lock)
        XCTAssertEqual(lock.holdProgress, 0.5, accuracy: 0.001)
        advance(0.21, lock)
        XCTAssertEqual(lock.phase, .idle)
    }

    func testContinuingToHoldDoesNotToggleAgain() {
        let lock = makeLock()
        pressBoth(lock)
        advance(hold, lock)
        advance(5, lock)
        XCTAssertTrue(lock.isLocked)
    }

    func testReleasingEarlyCancels() {
        let lock = makeLock()
        pressBoth(lock)
        clock.time += 0.3
        releaseBoth(lock)
        advance(1, lock)
        XCTAssertEqual(lock.phase, .idle)
    }

    func testOtherKeyDuringHoldCancels() {
        let lock = makeLock()
        pressBoth(lock)
        XCTAssertTrue(lock.handle(Keys.aDown))
        advance(1, lock)
        XCTAssertFalse(lock.isLocked)
    }

    func testOtherKeyDuringUnlockHoldCancels() {
        let lock = makeLock()
        lock.lock()
        pressBoth(lock)
        XCTAssertFalse(lock.handle(Keys.aDown))
        advance(1, lock)
        XCTAssertTrue(lock.isLocked)
    }

    func testAutoUnlockFiresAfterDelay() {
        let lock = makeLock(autoUnlock: 30)
        lock.lock()
        XCTAssertEqual(lock.secondsRemaining, 30)
        advance(29.5, lock)
        XCTAssertTrue(lock.isLocked)
        XCTAssertEqual(lock.secondsRemaining, 1)
        advance(0.5, lock)
        XCTAssertFalse(lock.isLocked)
        XCTAssertNil(lock.secondsRemaining)
    }

    func testNoAutoUnlockWhenOff() {
        let lock = makeLock()
        lock.lock()
        advance(100_000, lock)
        XCTAssertTrue(lock.isLocked)
        XCTAssertNil(lock.secondsRemaining)
    }

    func testChangingDelayWhileLockedCountsFromLockTime() {
        let lock = makeLock(autoUnlock: 300)
        lock.lock()
        advance(40, lock)
        lock.autoUnlockDelay = 60
        XCTAssertEqual(lock.secondsRemaining, 20)
        lock.autoUnlockDelay = 30
        lock.tick()
        XCTAssertFalse(lock.isLocked)
    }

    func testUnlockByButton() {
        let lock = makeLock(autoUnlock: 120)
        lock.lock()
        lock.unlock()
        XCTAssertEqual(lock.phase, .idle)
        XCTAssertTrue(lock.handle(Keys.aDown))
    }

    func testPhaseChangesAreReported() {
        let lock = makeLock()
        var phases: [KeyboardLock.Phase] = []
        lock.onPhaseChange = { _, new in phases.append(new) }
        pressBoth(lock)
        advance(hold, lock)
        releaseBoth(lock)
        XCTAssertEqual(phases, [.arming, .locked])
    }

    func testLockedSwallowsEverythingNewAndCountsPresses() {
        let lock = makeLock()
        lock.lock()
        XCTAssertFalse(lock.handle(Keys.aDown))
        XCTAssertFalse(lock.handle(Keys.aRepeat))
        XCTAssertFalse(lock.handle(Keys.aUp))
        XCTAssertFalse(lock.handle(.mediaKey(isDown: true)))
        XCTAssertFalse(lock.handle(.mediaKey(isDown: false)))
        XCTAssertFalse(lock.handle(Keys.leftDown))
        XCTAssertFalse(lock.handle(Keys.none))
        XCTAssertEqual(lock.blockedCount, 3)
    }

    func testCountResetsOnNextLock() {
        let lock = makeLock()
        lock.lock()
        _ = lock.handle(Keys.aDown)
        lock.unlock()
        lock.lock()
        XCTAssertEqual(lock.blockedCount, 0)
    }

    func testReleasesOfDeliveredKeysStillPassAfterLocking() {
        let lock = makeLock()
        XCTAssertEqual(pressBoth(lock), [true, true])
        advance(hold, lock)
        // Otherwise the system would believe ⌘ is still held.
        XCTAssertEqual(releaseBoth(lock), [true, true])
        XCTAssertEqual(pressBoth(lock), [false, false])
        XCTAssertEqual(releaseBoth(lock), [false, false])
    }

    func testKeyHeldWhileLockingIsReleased() {
        let lock = makeLock()
        _ = lock.handle(Keys.aDown)
        lock.lock()
        XCTAssertFalse(lock.handle(Keys.aRepeat))
        XCTAssertTrue(lock.handle(Keys.aUp))
    }

    func testResetChordAbandonsTheHoldButStaysLocked() {
        let lock = makeLock()
        lock.lock()
        pressBoth(lock)
        lock.resetChord()
        advance(1, lock)
        XCTAssertEqual(lock.phase, .locked)
    }
}
