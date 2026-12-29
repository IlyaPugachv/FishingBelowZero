import Foundation
import AVFAudio
import CoreHaptics
import UIKit

nonisolated enum LakeCue: CaseIterable, Sendable {
    case tap
    case select
    case map
    case journal
    case mira
    case hint
    case find
    case miss
    case soft
    case win
    case badge
    case warning
    case error

    var duration: Double {
        switch self {
        case .tap: 0.06
        case .select: 0.08
        case .map: 0.24
        case .journal: 0.205
        case .mira: 0.10
        case .hint: 0.17
        case .find: 0.245
        case .miss: 0.09
        case .soft: 0.055
        case .win: 0.65
        case .badge: 1.05
        case .warning: 0.12
        case .error: 0.16
        }
    }
}

@MainActor
final class LakeSoundscape {
    private var wind: AVAudioPlayer?
    private var effects: [LakeCue: AVAudioPlayer] = [:]
    private var settling: Task<Void, Never>?
    private var warming: Task<Void, Never>?
    private var isEnabled = false
    private var requestedWind = false
    private var previousMiss = -TimeInterval.infinity
    private let touch = FieldFeedback()

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        warming?.cancel()
        if !enabled {
            silence()
            effects.removeAll()
            wind = nil
            return
        }
        let audio = AVAudioSession.sharedInstance()
        try? audio.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        warming = Task { [weak self] in
            for event in LakeCue.allCases {
                guard !Task.isCancelled, self?.isEnabled == true else { return }
                let data = await Task.detached(priority: .utility) {
                    FieldFoley.record(event)
                }.value
                guard !Task.isCancelled, let self else { return }
                if self.effects[event] == nil {
                    self.effects[event] = try? AVAudioPlayer(data: data)
                }
            }
        }
    }

    func respond(_ event: LakeCue, sound: Bool, haptics: Bool) {
        if event == .miss {
            let time = ProcessInfo.processInfo.systemUptime
            guard time - previousMiss >= 0.25 else { return }
            previousMiss = time
        }
        if haptics { touch.emit(event) }
        guard sound, isEnabled else { return }
        if effects[event] == nil {
            effects[event] = try? AVAudioPlayer(data: FieldFoley.record(event))
        }
        guard let player = effects[event] else { return }
        player.currentTime = 0
        player.volume = 0.8
        player.play()
    }

    func ambience(_ enabled: Bool) {
        settling?.cancel()
        requestedWind = enabled && isEnabled
        if requestedWind {
            if wind == nil,
               let url = Bundle.main.url(forResource: "LakeWind", withExtension: "m4a")
                ?? Bundle.main.url(forResource: "LakeWind", withExtension: "m4a", subdirectory: "Audio") {
                wind = try? AVAudioPlayer(contentsOf: url)
                wind?.numberOfLoops = -1
                wind?.volume = 0
            }
            guard let wind else { return }
            if !wind.isPlaying { wind.play() }
            wind.setVolume(0.09, fadeDuration: 0.5)
        } else if let wind, wind.isPlaying {
            wind.setVolume(0, fadeDuration: 0.3)
            settling = Task { [weak self] in
                do {
                    try await Task.sleep(for: .milliseconds(310))
                } catch { return }
                guard let self, !self.requestedWind else { return }
                self.wind?.pause()
            }
        }
    }

    func silence() {
        requestedWind = false
        settling?.cancel()
        wind?.stop()
        wind?.volume = 0
        for player in effects.values where player.isPlaying {
            player.stop()
        }
        touch.stop()
    }
}

private final class FieldFeedback {
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let firm = UIImpactFeedbackGenerator(style: .medium)
    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private let selection = UISelectionFeedbackGenerator()
    private var engine: CHHapticEngine?
    private var pulse: CHHapticPatternPlayer?

    func emit(_ cue: LakeCue) {
        switch cue {
        case .select, .mira:
            selection.selectionChanged()
        case .tap, .map, .journal, .hint:
            light.impactOccurred(intensity: 0.65)
        case .find:
            firm.impactOccurred(intensity: 0.76)
        case .miss:
            soft.impactOccurred(intensity: 0.32)
        case .soft:
            break
        case .win, .badge, .warning, .error:
            signal(cue)
        }
    }

    private func signal(_ cue: LakeCue) {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            if engine == nil {
                let unit = try CHHapticEngine()
                unit.playsHapticsOnly = true
                unit.isAutoShutdownEnabled = true
                engine = unit
            }
            guard let engine else { return }
            let events: [CHHapticEvent]
            switch cue {
            case .warning:
                events = [hit(0, 0.66, 0.25), hit(0.08, 0.45, 0.33)]
            case .error:
                events = [hit(0, 0.8, 0.3), hit(0.072, 0.6, 0.25), hit(0.145, 0.45, 0.25)]
            default:
                events = [hit(0, 0.55, 0.42), hit(0.092, 0.92, 0.72)]
            }
            let pattern = try CHHapticPattern(events: events, parameters: [])
            try engine.start()
            let player = try engine.makePlayer(with: pattern)
            pulse = player
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            engine = nil
            firm.impactOccurred()
        }
    }

    private func hit(_ offset: Double, _ force: Float, _ edge: Float) -> CHHapticEvent {
        CHHapticEvent(eventType: .hapticTransient, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: force),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: edge)
        ], relativeTime: offset)
    }

    func stop() {
        try? pulse?.stop(atTime: CHHapticTimeImmediate)
        pulse = nil
        engine?.stop(completionHandler: nil)
    }
}
