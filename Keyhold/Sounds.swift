import AVFoundation

/// Keyhold's sounds, synthesized at launch so there are no audio files to ship.
///
/// A soft note for each ⌘ key (a third apart, so both together sound like a chord),
/// a tone that climbs while the ring fills, and a two-note chime when it completes.
@MainActor
final class Sounds {
    enum Side { case left, right }

    private let engine = AVAudioEngine()
    private let keys = [AVAudioPlayerNode(), AVAudioPlayerNode()]
    private let hold = AVAudioPlayerNode()
    private let chime = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    private let leftKey: AVAudioPCMBuffer
    private let rightKey: AVAudioPCMBuffer
    private let rising: AVAudioPCMBuffer
    private let falling: AVAudioPCMBuffer
    private let locked: AVAudioPCMBuffer
    private let unlocked: AVAudioPCMBuffer
    private var holdToken = 0

    init(holdDuration: TimeInterval) {
        leftKey = Self.note(440, length: 0.16, level: 0.22, format: format)
        rightKey = Self.note(554.37, length: 0.16, level: 0.22, format: format)
        rising = Self.sweep(from: 220, to: 440, length: holdDuration, format: format)
        falling = Self.sweep(from: 440, to: 220, length: holdDuration, format: format)
        locked = Self.chime([659.25, 987.77], format: format)
        unlocked = Self.chime([987.77, 659.25], format: format)
        for node in keys + [hold, chime] {
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
        }
        engine.prepare()
    }

    /// One ⌘ key went down.
    func keyDown(_ side: Side) {
        play(side == .left ? leftKey : rightKey, on: keys[side == .left ? 0 : 1])
    }

    /// The ring started filling (to lock) or draining (to unlock).
    func holdBegan(unlocking: Bool) {
        holdToken += 1
        hold.volume = 1
        play(unlocking ? falling : rising, on: hold)
    }

    /// The keys were let go early. Fades out so the tone doesn't click.
    func holdCancelled() {
        guard hold.isPlaying else { return }
        holdToken += 1
        let token = holdToken
        hold.volume = 0
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self, self.holdToken == token else { return }
            self.hold.stop()
        }
    }

    /// The hold completed, or the keyboard locked or unlocked some other way.
    func finished(locked isLocked: Bool) {
        holdToken += 1
        hold.stop()
        play(isLocked ? locked : unlocked, on: chime)
    }

    private func play(_ buffer: AVAudioPCMBuffer, on node: AVAudioPlayerNode) {
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        node.scheduleBuffer(buffer, at: nil, options: .interrupts)
        node.play()
    }

    // MARK: - Synthesis

    private static func buffer(length: TimeInterval, format: AVAudioFormat,
                               sample: (_ time: Double, _ index: Int) -> Double) -> AVAudioPCMBuffer {
        let count = AVAudioFrameCount(length * format.sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!
        buffer.frameLength = count
        let samples = buffer.floatChannelData![0]
        for index in 0..<Int(count) {
            samples[index] = Float(sample(Double(index) / format.sampleRate, index))
        }
        return buffer
    }

    /// A plucked sine: a quick attack, then it dies away.
    private static func pluck(_ frequency: Double, at time: Double, level: Double, decay: Double) -> Double {
        guard time >= 0 else { return 0 }
        let attack = min(time / 0.004, 1)
        let tone = sin(2 * .pi * frequency * time) + 0.25 * sin(4 * .pi * frequency * time)
        return level * attack * exp(-time / decay) * tone
    }

    private static func note(_ frequency: Double, length: TimeInterval, level: Double,
                             format: AVAudioFormat) -> AVAudioPCMBuffer {
        buffer(length: length, format: format) { time, _ in
            pluck(frequency, at: time, level: level, decay: 0.035)
        }
    }

    /// A tone that glides between two pitches and swells slightly, like something winding up.
    private static func sweep(from start: Double, to end: Double, length: TimeInterval,
                              format: AVAudioFormat) -> AVAudioPCMBuffer {
        var phase = 0.0
        return buffer(length: length, format: format) { time, _ in
            let progress = time / length
            let frequency = start * pow(end / start, progress)
            phase += 2 * .pi * frequency / format.sampleRate
            let fade = min(time / 0.04, 1) * min((length - time) / 0.03, 1)
            let level = 0.05 + 0.07 * progress
            return level * fade * (sin(phase) + 0.2 * sin(2 * phase))
        }
    }

    private static func chime(_ notes: [Double], format: AVAudioFormat) -> AVAudioPCMBuffer {
        buffer(length: 0.6, format: format) { time, _ in
            notes.enumerated().reduce(0) { sum, entry in
                sum + pluck(entry.element, at: time - Double(entry.offset) * 0.09, level: 0.2, decay: 0.14)
            }
        }
    }
}
