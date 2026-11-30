import Foundation

/// Utilità pure per conversioni tra tempo musicale (battute/beat/tick) e tempo assoluto in secondi.
public struct MusicalTime: Equatable, Sendable {
    public let bar: Int
    public let beat: Int
    public let tick: Int

    public static let ticksPerBeat: Int = 960

    public init(bar: Int, beat: Int, tick: Int) {
        self.bar = bar
        self.beat = beat
        self.tick = tick
    }

    /// Converte una posizione in beat (0-based) in Bar:Beat:Tick (1-based per bar e beat).
    public static func from(beats: Double, numerator: Int) -> MusicalTime {
        let safeBeats = max(0.0, beats)
        let safeNum = max(1, numerator)
        let totalTicks = Int((safeBeats * Double(ticksPerBeat)).rounded())
        let ticksPerBar = safeNum * ticksPerBeat

        let bar = (totalTicks / ticksPerBar) + 1
        let remBar = totalTicks % ticksPerBar
        let beat = (remBar / ticksPerBeat) + 1
        let tick = remBar % ticksPerBeat
        return MusicalTime(bar: bar, beat: beat, tick: tick)
    }

    /// Converte beat in secondi dato il tempo in BPM (quarter-note BPM).
    public static func beatsToSeconds(_ beats: Double, bpm: Double) -> TimeInterval {
        let safeBPM = max(20.0, bpm)
        return (beats * 60.0) / safeBPM
    }

    /// Converte secondi in beat dato il tempo in BPM.
    public static func secondsToBeats(_ seconds: TimeInterval, bpm: Double) -> Double {
        let safeBPM = max(20.0, bpm)
        return (seconds * safeBPM) / 60.0
    }

    /// Formatta in stile Sonar "001:01:000".
    public var formatted: String {
        String(format: "%03d:%02d:%03d", bar, beat, tick)
    }

    /// Formatta un intervallo in secondi come "00:00.00".
    public static func formatSeconds(_ seconds: TimeInterval) -> String {
        let safe = max(0.0, seconds)
        let mins = Int(safe) / 60
        let secs = Int(safe) % 60
        let hundredths = Int((safe - floor(safe)) * 100)
        return String(format: "%02d:%02d.%02d", mins, secs, hundredths)
    }
}
