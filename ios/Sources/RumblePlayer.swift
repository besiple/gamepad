import CoreHaptics
import UIKit

/// Plays game rumble (sent by the PC server as IGP3) through the Taptic Engine.
final class RumblePlayer {
    private var engine: CHHapticEngine?
    private var player: CHHapticAdvancedPatternPlayer?
    private var engineStarted = false
    private var playing = false
    private var stopWork: DispatchWorkItem?
    private var fallbackTimer: Timer?
    private var fallbackLevel: Float = 0
    private let generator = UIImpactFeedbackGenerator(style: .heavy)

    func setLevel(_ level: Float) {
        let value = max(0, min(1, level))
        if value <= 0.01 {
            stop()
            return
        }
        // If the server dies while rumbling, stop after 1.5 s without updates.
        stopWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.stop() }
        stopWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)

        if CHHapticEngine.capabilitiesForHardware().supportsHaptics {
            ensureEngine()
            if player == nil { makePlayer() }
            if let p = player {
                if !playing {
                    do {
                        try p.start(atTime: CHHapticTimeImmediate)
                        playing = true
                    } catch {
                        fallback(value)
                        return
                    }
                }
                let params = [
                    CHHapticDynamicParameter(relativeTime: 0,
                                             parameterID: .hapticIntensityControl,
                                             value: value, duration: 0),
                    CHHapticDynamicParameter(relativeTime: 0,
                                             parameterID: .hapticSharpnessControl,
                                             value: 0.5, duration: 0)
                ]
                try? p.sendParameters(params, atTime: CHHapticTimeImmediate)
            } else {
                fallback(value)
            }
        } else {
            fallback(value)
        }
    }

    func stop() {
        stopWork?.cancel()
        stopWork = nil
        if let p = player, playing {
            try? p.stop(atTime: CHHapticTimeImmediate)
            playing = false
        }
        fallbackTimer?.invalidate()
        fallbackTimer = nil
    }

    private func ensureEngine() {
        if engine == nil {
            engine = try? CHHapticEngine()
            engine?.isAutoShutdownEnabled = true
            engine?.resetHandler = { [weak self] in
                guard let self = self else { return }
                self.player = nil
                self.engineStarted = false
                self.playing = false
            }
        }
        if !engineStarted {
            try? engine?.start()
            engineStarted = true
        }
    }

    private func makePlayer() {
        guard let engine = engine else { return }
        let intensity = CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0)
        let sharpness = CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5)
        let event = CHHapticEvent(eventType: .hapticContinuous,
                                  parameters: [intensity, sharpness],
                                  relativeTime: 0, duration: 3600)
        guard let pattern = try? CHHapticPattern(events: [event], parameters: []) else { return }
        player = try? engine.makeAdvancedPlayer(with: pattern)
        player?.loopEnabled = true
    }

    private func fallback(_ level: Float) {
        fallbackLevel = level
        guard fallbackTimer == nil else { return }
        generator.prepare()
        fallbackTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.generator.impactOccurred(intensity: CGFloat(self.fallbackLevel))
        }
    }
}
