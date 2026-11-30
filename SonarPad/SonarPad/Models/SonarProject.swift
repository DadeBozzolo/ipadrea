import Foundation

public enum TrackKind: String, Codable, CaseIterable, Sendable {
    case audio
    case midi
    case instrument
}

public enum ArrangerSectionType: String, Codable, CaseIterable, Sendable {
    case intro = "Intro"
    case verse = "Strofa"
    case bridge = "Ponte"
    case preChorus = "Pre-ritornello"
    case chorus = "Ritornello"
    case solo = "Assolo"
    case middle8 = "Middle 8"
    case ending = "Finale"

    public var abbreviation: String {
        switch self {
        case .intro: return "I"
        case .verse: return "V"
        case .bridge: return "B"
        case .preChorus: return "P"
        case .chorus: return "C"
        case .solo: return "S"
        case .middle8: return "M"
        case .ending: return "E"
        }
    }

    public var colorHex: String {
        switch self {
        case .intro: return "#8B8E98"
        case .verse: return "#5B8EC9"
        case .bridge: return "#8775B8"
        case .preChorus: return "#4FA89C"
        case .chorus: return "#5CB87A"
        case .solo: return "#D49A45"
        case .middle8: return "#8775B8"
        case .ending: return "#8B8E98"
        }
    }
}

public struct AudioClip: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var audioFileName: String
    public var startBeat: Double
    public var durationBeats: Double
    public var offsetSeconds: TimeInterval
    public var gainDB: Float
    public var fadeInSeconds: TimeInterval
    public var fadeOutSeconds: TimeInterval
    public var pitchSemitones: Float
    public var timeStretchRate: Float

    public init(
        id: UUID = UUID(),
        name: String,
        audioFileName: String,
        startBeat: Double = 0,
        durationBeats: Double = 4,
        offsetSeconds: TimeInterval = 0,
        gainDB: Float = 0,
        fadeInSeconds: TimeInterval = 0,
        fadeOutSeconds: TimeInterval = 0,
        pitchSemitones: Float = 0,
        timeStretchRate: Float = 1.0
    ) {
        self.id = id
        self.name = name
        self.audioFileName = audioFileName
        self.startBeat = startBeat
        self.durationBeats = durationBeats
        self.offsetSeconds = offsetSeconds
        self.gainDB = gainDB
        self.fadeInSeconds = fadeInSeconds
        self.fadeOutSeconds = fadeOutSeconds
        self.pitchSemitones = pitchSemitones
        self.timeStretchRate = timeStretchRate
    }
}

public struct MIDINoteEvent: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var pitch: UInt8
    public var velocity: UInt8
    public var startBeat: Double
    public var durationBeats: Double
    public var channel: UInt8

    public init(
        id: UUID = UUID(),
        pitch: UInt8,
        velocity: UInt8 = 100,
        startBeat: Double,
        durationBeats: Double = 1.0,
        channel: UInt8 = 0
    ) {
        self.id = id
        self.pitch = pitch
        self.velocity = velocity
        self.startBeat = startBeat
        self.durationBeats = durationBeats
        self.channel = channel
    }
}

public struct MIDIClip: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var startBeat: Double
    public var durationBeats: Double
    public var notes: [MIDINoteEvent]

    public init(
        id: UUID = UUID(),
        name: String = "MIDI Clip",
        startBeat: Double = 0,
        durationBeats: Double = 4,
        notes: [MIDINoteEvent] = []
    ) {
        self.id = id
        self.name = name
        self.startBeat = startBeat
        self.durationBeats = durationBeats
        self.notes = notes
    }
}

public struct ProChannelState: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var eqEnabled: Bool
    public var eqLowGainDB: Float
    public var eqMidGainDB: Float
    public var eqHighGainDB: Float
    public var compressorEnabled: Bool
    public var compressorThresholdDB: Float
    public var compressorRatio: Float
    public var saturationAmount: Float

    public init(
        isEnabled: Bool = true,
        eqEnabled: Bool = false,
        eqLowGainDB: Float = 0,
        eqMidGainDB: Float = 0,
        eqHighGainDB: Float = 0,
        compressorEnabled: Bool = false,
        compressorThresholdDB: Float = -18,
        compressorRatio: Float = 4.0,
        saturationAmount: Float = 0
    ) {
        self.isEnabled = isEnabled
        self.eqEnabled = eqEnabled
        self.eqLowGainDB = eqLowGainDB
        self.eqMidGainDB = eqMidGainDB
        self.eqHighGainDB = eqHighGainDB
        self.compressorEnabled = compressorEnabled
        self.compressorThresholdDB = compressorThresholdDB
        self.compressorRatio = compressorRatio
        self.saturationAmount = saturationAmount
    }
}

public struct SonarTrack: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var kind: TrackKind
    public var colorHex: String
    public var volume: Float
    public var pan: Float
    public var isMuted: Bool
    public var isSoloed: Bool
    public var isRecordArmed: Bool
    public var inputMonitoring: Bool
    public var audioClips: [AudioClip]
    public var midiClips: [MIDIClip]
    public var proChannel: ProChannelState

    public init(
        id: UUID = UUID(),
        name: String,
        kind: TrackKind,
        colorHex: String = "#3A8FD6",
        volume: Float = 1.0,
        pan: Float = 0.0,
        isMuted: Bool = false,
        isSoloed: Bool = false,
        isRecordArmed: Bool = false,
        inputMonitoring: Bool = false,
        audioClips: [AudioClip] = [],
        midiClips: [MIDIClip] = [],
        proChannel: ProChannelState = ProChannelState()
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.colorHex = colorHex
        self.volume = volume
        self.pan = pan
        self.isMuted = isMuted
        self.isSoloed = isSoloed
        self.isRecordArmed = isRecordArmed
        self.inputMonitoring = inputMonitoring
        self.audioClips = audioClips
        self.midiClips = midiClips
        self.proChannel = proChannel
    }
}

public struct SonarMarker: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var beat: Double

    public init(id: UUID = UUID(), name: String, beat: Double) {
        self.id = id
        self.name = name
        self.beat = beat
    }
}

public struct ArrangerSection: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var type: ArrangerSectionType
    public var startBeat: Double
    public var lengthBeats: Double

    public init(
        id: UUID = UUID(),
        type: ArrangerSectionType,
        startBeat: Double,
        lengthBeats: Double = 16
    ) {
        self.id = id
        self.type = type
        self.startBeat = startBeat
        self.lengthBeats = lengthBeats
    }
}

public struct SonarProject: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var tempoBPM: Double
    public var timeSignatureNumerator: Int
    public var timeSignatureDenominator: Int
    public var sampleRate: Double
    public var loopEnabled: Bool
    public var loopStartBeats: Double
    public var loopEndBeats: Double
    public var metronomeEnabled: Bool
    public var tracks: [SonarTrack]
    public var markers: [SonarMarker]
    public var arrangerSections: [ArrangerSection]

    public init(
        id: UUID = UUID(),
        name: String = "Nuovo Progetto Sonar",
        tempoBPM: Double = 120.0,
        timeSignatureNumerator: Int = 4,
        timeSignatureDenominator: Int = 4,
        sampleRate: Double = 44100.0,
        loopEnabled: Bool = false,
        loopStartBeats: Double = 0.0,
        loopEndBeats: Double = 16.0,
        metronomeEnabled: Bool = true,
        tracks: [SonarTrack] = [
            SonarTrack(name: "Audio 1", kind: .audio, colorHex: "#3A8FD6"),
            SonarTrack(name: "Synth 1", kind: .instrument, colorHex: "#E88B28")
        ],
        markers: [SonarMarker] = [],
        arrangerSections: [ArrangerSection] = []
    ) {
        self.id = id
        self.name = name
        self.tempoBPM = tempoBPM
        self.timeSignatureNumerator = timeSignatureNumerator
        self.timeSignatureDenominator = timeSignatureDenominator
        self.sampleRate = sampleRate
        self.loopEnabled = loopEnabled
        self.loopStartBeats = loopStartBeats
        self.loopEndBeats = loopEndBeats
        self.metronomeEnabled = metronomeEnabled
        self.tracks = tracks
        self.markers = markers
        self.arrangerSections = arrangerSections
    }

    /// Determina se una traccia deve effettivamente produrre audio considerando stati Mute/Solo del progetto.
    public func isTrackAudible(_ track: SonarTrack) -> Bool {
        let anySoloed = tracks.contains(where: { $0.isSoloed })
        if anySoloed {
            return track.isSoloed && !track.isMuted
        }
        return !track.isMuted
    }
}
