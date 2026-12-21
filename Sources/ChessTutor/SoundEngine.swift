#if canImport(SwiftUI) && canImport(AVFoundation)
import AVFoundation

/// Plays the synthesized sounds from `SoundSynth`. The audio engine starts on first use.
@MainActor
final class SoundEngine {
    var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: "soundOn")
            if !isEnabled { player.stop() }
        }
    }

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: SoundSynth.sampleRate, channels: 1)!
    private var buffers: [SoundCue: AVAudioPCMBuffer] = [:]
    private var attached = false
    private var songPlayingUntil = Date.distantPast
    /// Bumped by `stopAll()` so delayed sounds from an abandoned position stay quiet.
    private var token = 0

    init() {
        isEnabled = UserDefaults.standard.object(forKey: "soundOn") as? Bool ?? true
    }

    /// Plays `cue`, optionally after a delay (so a move's sound lands with its animation).
    func play(_ cue: SoundCue, after delay: TimeInterval = 0) {
        guard isEnabled else { return }
        if delay > 0 {
            let t = token
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, self.token == t else { return }
                self.play(cue)
            }
            return
        }
        // Let the victory song finish.
        if cue != .win, Date() < songPlayingUntil { return }
        guard start(), let buffer = buffer(for: cue) else { return }
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: [])
        player.play()
        if cue == .win {
            songPlayingUntil = Date().addingTimeInterval(Double(buffer.frameLength) / SoundSynth.sampleRate)
        }
    }

    /// Cancels delayed sounds and silences the speaker (new game, take back).
    func stopAll() {
        token += 1
        songPlayingUntil = .distantPast
        if attached { player.stop() }
    }

    private func start() -> Bool {
        if !attached {
            #if os(iOS)
            // Respect the silent switch and mix with the user's music.
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
            try? AVAudioSession.sharedInstance().setActive(true)
            #endif
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            attached = true
        }
        if engine.isRunning { return true }
        return (try? engine.start()) != nil
    }

    private func buffer(for cue: SoundCue) -> AVAudioPCMBuffer? {
        if let b = buffers[cue] { return b }
        let samples = SoundSynth.samples(for: cue)
        guard let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = b.floatChannelData?[0] else { return nil }
        samples.withUnsafeBufferPointer { src in
            channel.update(from: src.baseAddress!, count: samples.count)
        }
        b.frameLength = AVAudioFrameCount(samples.count)
        buffers[cue] = b
        return b
    }
}
#endif
