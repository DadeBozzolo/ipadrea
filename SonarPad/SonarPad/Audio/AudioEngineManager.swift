import AVFoundation
import Combine
import Foundation

public enum AudioEngineError: LocalizedError {
    case audioSessionFailed(String)
    case engineStartFailed(String)
    case noRecordArmedTrack
    case exportFailed(String)

    public var errorDescription: String? {
        switch self {
        case .audioSessionFailed(let msg): return "Errore sessione audio: \(msg)"
        case .engineStartFailed(let msg): return "Errore avvio motore audio: \(msg)"
        case .noRecordArmedTrack: return "Nessuna traccia audio armata per la registrazione (premi R su una traccia)."
        case .exportFailed(let msg): return "Errore export mixdown: \(msg)"
        }
    }
}

/// Nodo runtime per una singola traccia all'interno di AVAudioEngine.
private final class TrackAudioChain {
    let playerNode = AVAudioPlayerNode()
    let mixerNode = AVAudioMixerNode()
}

/// Motore audio multi-traccia basato su AVAudioEngine, progettato per rispecchiare il routing di Cakewalk Sonar.
@MainActor
public final class AudioEngineManager: ObservableObject {
    @Published public var project: SonarProject
    @Published public private(set) var currentProjectURL: URL
    @Published public private(set) var isPlaying: Bool = false
    @Published public private(set) var isRecording: Bool = false
    @Published public var currentBeat: Double = 0.0
    @Published public private(set) var masterPeakLevel: Float = 0.0
    @Published public var statusMessage: String = "Pronto"
    @Published public var lastErrorMessage: String?

    private let engine = AVAudioEngine()
    private let masterMixer = AVAudioMixerNode()
    private let metronomePlayer = AVAudioPlayerNode()
    private var trackChains: [UUID: TrackAudioChain] = [:]

    private var accentClickBuffer: AVAudioPCMBuffer?
    private var beatClickBuffer: AVAudioPCMBuffer?

    private var playheadTimer: Timer?
    private var playStartDate: Date?
    private var playStartBeat: Double = 0.0
    private var lastScheduledMetronomeBeat: Int = -1

    private var activeRecordingFile: AVAudioFile?
    private var recordingTrackID: UUID?
    private var recordingFileName: String?
    private var recordingStartBeat: Double = 0.0
    private var isInputTapInstalled = false

    public init(project: SonarProject = SonarProject()) {
        self.project = project
        self.currentProjectURL = ProjectStorage.bundleURL(for: project)
        setupEngine()
        rebuildAudioGraph()
    }

    // MARK: - Setup & Graph

    private func setupEngine() {
        #if os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetooth]
            )
            try session.setPreferredIOBufferDuration(0.005)
            try session.setActive(true)
        } catch {
            lastErrorMessage = AudioEngineError.audioSessionFailed(error.localizedDescription).localizedDescription
        }
        #endif

        engine.attach(masterMixer)
        engine.attach(metronomePlayer)

        let stereoFormat = AVAudioFormat(standardFormatWithSampleRate: project.sampleRate, channels: 2)
        engine.connect(metronomePlayer, to: masterMixer, format: stereoFormat)
        engine.connect(masterMixer, to: engine.mainMixerNode, format: stereoFormat)

        accentClickBuffer = MetronomeBufferGenerator.makeClickBuffer(
            frequency: 1500.0,
            amplitude: 0.7,
            sampleRate: project.sampleRate
        )
        beatClickBuffer = MetronomeBufferGenerator.makeClickBuffer(
            frequency: 950.0,
            amplitude: 0.45,
            sampleRate: project.sampleRate
        )

        installMasterMeterTap()
    }

    private func installMasterMeterTap() {
        let format = masterMixer.outputFormat(forBus: 0)
        guard format.channelCount > 0 else { return }

        masterMixer.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let channelData = buffer.floatChannelData else { return }
            let frameLength = Int(buffer.frameLength)
            guard frameLength > 0 else { return }

            var peak: Float = 0.0
            let channelCount = Int(buffer.format.channelCount)
            for ch in 0..<channelCount {
                let samples = channelData[ch]
                for i in stride(from: 0, to: frameLength, by: 4) {
                    let absVal = abs(samples[i])
                    if absVal > peak {
                        peak = absVal
                    }
                }
            }

            Task { @MainActor [weak self] in
                self?.masterPeakLevel = min(1.0, peak)
            }
        }
    }

    public func rebuildAudioGraph() {
        let wasPlaying = isPlaying
        if wasPlaying {
            stop()
        }

        for chain in trackChains.values {
            chain.playerNode.stop()
            engine.detach(chain.playerNode)
            engine.detach(chain.mixerNode)
        }
        trackChains.removeAll()

        let stereoFormat = AVAudioFormat(standardFormatWithSampleRate: project.sampleRate, channels: 2)

        for track in project.tracks {
            let chain = TrackAudioChain()
            engine.attach(chain.playerNode)
            engine.attach(chain.mixerNode)
            engine.connect(chain.playerNode, to: chain.mixerNode, format: stereoFormat)
            engine.connect(chain.mixerNode, to: masterMixer, format: stereoFormat)
            trackChains[track.id] = chain
        }

        applyMixerStates()
    }

    public func applyMixerStates() {
        for track in project.tracks {
            guard let chain = trackChains[track.id] else { continue }
            let audible = project.isTrackAudible(track)
            chain.mixerNode.outputVolume = audible ? track.volume : 0.0
            chain.mixerNode.pan = track.pan
        }
        metronomePlayer.volume = project.metronomeEnabled ? 0.8 : 0.0
    }

    private func ensureEngineRunning() throws {
        if !engine.isRunning {
            try engine.start()
        }
    }

    // MARK: - Transport Controls

    public func togglePlay() {
        if isPlaying {
            stop()
        } else {
            play()
        }
    }

    public func play() {
        guard !isPlaying else { return }
        do {
            try ensureEngineRunning()
        } catch {
            lastErrorMessage = AudioEngineError.engineStartFailed(error.localizedDescription).localizedDescription
            return
        }

        applyMixerStates()
        scheduleAllClips(fromBeat: currentBeat)

        if !metronomePlayer.isPlaying {
            metronomePlayer.play()
        }

        playStartBeat = currentBeat
        playStartDate = Date()
        lastScheduledMetronomeBeat = Int(floor(currentBeat)) - 1
        isPlaying = true
        statusMessage = isRecording ? "Registrazione..." : "Riproduzione"

        startPlayheadTimer()
    }

    public func stop() {
        if isRecording {
            stopRecording()
        }

        playheadTimer?.invalidate()
        playheadTimer = nil
        playStartDate = nil

        for chain in trackChains.values {
            chain.playerNode.stop()
        }
        metronomePlayer.stop()

        isPlaying = false
        masterPeakLevel = 0.0
        statusMessage = "Fermo"
    }

    public func seek(toBeat beat: Double) {
        let clamped = max(0.0, beat)
        let wasPlaying = isPlaying
        if wasPlaying {
            for chain in trackChains.values {
                chain.playerNode.stop()
            }
            metronomePlayer.stop()
        }
        currentBeat = clamped
        if wasPlaying {
            playStartBeat = clamped
            playStartDate = Date()
            lastScheduledMetronomeBeat = Int(floor(clamped)) - 1
            scheduleAllClips(fromBeat: clamped)
            metronomePlayer.play()
        }
    }

    public func rewindToZero() {
        seek(toBeat: 0.0)
    }

    // MARK: - Scheduling

    private func scheduleAllClips(fromBeat beat: Double) {
        let audioDir = ProjectStorage.audioDirectoryURL(for: currentProjectURL)
        let playheadSeconds = MusicalTime.beatsToSeconds(beat, bpm: project.tempoBPM)
        let renderSampleRate = masterMixer.outputFormat(forBus: 0).sampleRate

        guard let lastRenderTime = engine.outputNode.lastRenderTime ?? Optional(AVAudioTime(sampleTime: 0, atRate: renderSampleRate)) else {
            return
        }
        let baseSampleTime = lastRenderTime.sampleTime

        for track in project.tracks where track.kind == .audio {
            guard let chain = trackChains[track.id] else { continue }
            chain.playerNode.stop()

            for clip in track.audioClips {
                let clipStartSeconds = MusicalTime.beatsToSeconds(clip.startBeat, bpm: project.tempoBPM)
                let clipDurationSeconds = MusicalTime.beatsToSeconds(clip.durationBeats, bpm: project.tempoBPM)
                let clipEndSeconds = clipStartSeconds + clipDurationSeconds

                guard playheadSeconds < clipEndSeconds else { continue }

                let fileURL = audioDir.appendingPathComponent(clip.audioFileName)
                guard FileManager.default.fileExists(atPath: fileURL.path),
                      let audioFile = try? AVAudioFile(forReading: fileURL) else {
                    continue
                }

                let fileSampleRate = audioFile.fileFormat.sampleRate
                let skipSeconds = max(0.0, playheadSeconds - clipStartSeconds)
                let startFrame = AVAudioFramePosition((clip.offsetSeconds + skipSeconds) * fileSampleRate)
                let remainingSeconds = max(0.0, clipEndSeconds - max(playheadSeconds, clipStartSeconds))
                let frameCount = AVAudioFrameCount(remainingSeconds * fileSampleRate)

                guard startFrame < audioFile.length, frameCount > 0 else { continue }
                let safeFrameCount = min(frameCount, AVAudioFrameCount(audioFile.length - startFrame))

                let delaySeconds = max(0.0, clipStartSeconds - playheadSeconds)
                let delaySamples = AVAudioFramePosition(delaySeconds * renderSampleRate)
                let scheduleTime = AVAudioTime(sampleTime: baseSampleTime + delaySamples, atRate: renderSampleRate)

                chain.playerNode.scheduleSegment(
                    audioFile,
                    startingFrame: startFrame,
                    frameCount: safeFrameCount,
                    at: scheduleTime,
                    completionHandler: nil
                )
            }

            chain.playerNode.play()
        }
    }

    private func startPlayheadTimer() {
        playheadTimer?.invalidate()
        playheadTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updatePlayheadTick()
            }
        }
    }

    private func updatePlayheadTick() {
        guard isPlaying, let startDate = playStartDate else { return }
        let elapsedSeconds = Date().timeIntervalSince(startDate)
        let elapsedBeats = MusicalTime.secondsToBeats(elapsedSeconds, bpm: project.tempoBPM)
        var nextBeat = playStartBeat + elapsedBeats

        if project.loopEnabled,
           project.loopEndBeats > project.loopStartBeats,
           nextBeat >= project.loopEndBeats {
            seek(toBeat: project.loopStartBeats)
            return
        }

        currentBeat = nextBeat

        if project.metronomeEnabled {
            let currentIntBeat = Int(floor(nextBeat))
            if currentIntBeat > lastScheduledMetronomeBeat {
                lastScheduledMetronomeBeat = currentIntBeat
                triggerMetronomeClick(beatIndex: currentIntBeat)
            }
        }
    }

    private func triggerMetronomeClick(beatIndex: Int) {
        let num = max(1, project.timeSignatureNumerator)
        let isDownbeat = (beatIndex % num) == 0
        guard let buffer = isDownbeat ? accentClickBuffer : beatClickBuffer else { return }
        metronomePlayer.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    // MARK: - Recording

    public func toggleRecord() {
        if isRecording {
            stop()
        } else {
            startRecording()
        }
    }

    public func startRecording() {
        guard let armedTrack = project.tracks.first(where: { $0.kind == .audio && $0.isRecordArmed }) else {
            lastErrorMessage = AudioEngineError.noRecordArmedTrack.localizedDescription
            return
        }

        let audioDir = ProjectStorage.audioDirectoryURL(for: currentProjectURL)
        do {
            try FileManager.default.createDirectory(at: audioDir, withIntermediateDirectories: true)
            let inputNode = engine.inputNode
            let inputFormat = inputNode.outputFormat(forBus: 0)
            guard inputFormat.channelCount > 0 else {
                lastErrorMessage = "Nessun ingresso microfono disponibile."
                return
            }

            let fileName = "rec_\(UUID().uuidString.prefix(8)).wav"
            let fileURL = audioDir.appendingPathComponent(fileName)
            let audioFile = try AVAudioFile(forWriting: fileURL, settings: inputFormat.settings)

            activeRecordingFile = audioFile
            recordingTrackID = armedTrack.id
            recordingFileName = fileName
            recordingStartBeat = currentBeat

            inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, _ in
                guard let file = self?.activeRecordingFile else { return }
                try? file.write(from: buffer)
            }
            isInputTapInstalled = true
            isRecording = true

            if !isPlaying {
                play()
            } else {
                statusMessage = "Registrazione..."
            }
        } catch {
            lastErrorMessage = "Impossibile avviare registrazione: \(error.localizedDescription)"
        }
    }

    private func stopRecording() {
        if isInputTapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            isInputTapInstalled = false
        }

        if let trackID = recordingTrackID,
           let fileName = recordingFileName,
           let idx = project.tracks.firstIndex(where: { $0.id == trackID }) {
            let durationBeats = max(0.25, currentBeat - recordingStartBeat)
            let clip = AudioClip(
                name: "Take \(project.tracks[idx].audioClips.count + 1)",
                audioFileName: fileName,
                startBeat: recordingStartBeat,
                durationBeats: durationBeats
            )
            project.tracks[idx].audioClips.append(clip)
        }

        activeRecordingFile = nil
        recordingTrackID = nil
        recordingFileName = nil
        isRecording = false
    }

    // MARK: - Track & File Management

    public func addTrack(kind: TrackKind) {
        let count = project.tracks.filter { $0.kind == kind }.count + 1
        let prefix = kind == .audio ? "Audio" : (kind == .instrument ? "Synth" : "MIDI")
        let color = SonarTheme.trackColors[project.tracks.count % SonarTheme.trackColors.count]
        let newTrack = SonarTrack(name: "\(prefix) \(count)", kind: kind, colorHex: color)
        project.tracks.append(newTrack)
        rebuildAudioGraph()
    }

    public func deleteTrack(id: UUID) {
        project.tracks.removeAll { $0.id == id }
        rebuildAudioGraph()
    }

    public func importAudioFile(from sourceURL: URL, intoTrackID trackID: UUID) {
        let audioDir = ProjectStorage.audioDirectoryURL(for: currentProjectURL)
        do {
            try FileManager.default.createDirectory(at: audioDir, withIntermediateDirectories: true)
            let accessing = sourceURL.startAccessingSecurityScopedResource()
            defer {
                if accessing { sourceURL.stopAccessingSecurityScopedResource() }
            }

            let destFileName = "\(UUID().uuidString.prefix(6))_\(sourceURL.lastPathComponent)"
            let destURL = audioDir.appendingPathComponent(destFileName)
            if FileManager.default.fileExists(atPath: destURL.path) {
                try FileManager.default.removeItem(at: destURL)
            }
            try FileManager.default.copyItem(at: sourceURL, to: destURL)

            let file = try AVAudioFile(forReading: destURL)
            let durationSeconds = Double(file.length) / file.fileFormat.sampleRate
            let durationBeats = max(0.5, MusicalTime.secondsToBeats(durationSeconds, bpm: project.tempoBPM))

            if let idx = project.tracks.firstIndex(where: { $0.id == trackID }) {
                let clip = AudioClip(
                    name: sourceURL.deletingPathExtension().lastPathComponent,
                    audioFileName: destFileName,
                    startBeat: currentBeat,
                    durationBeats: durationBeats
                )
                project.tracks[idx].audioClips.append(clip)
                statusMessage = "Importato: \(clip.name)"
            }
        } catch {
            lastErrorMessage = "Errore importazione audio: \(error.localizedDescription)"
        }
    }

    // MARK: - Save / Load / Export

    public func saveProject() {
        do {
            try ProjectStorage.save(project, to: currentProjectURL)
            statusMessage = "Progetto salvato"
        } catch {
            lastErrorMessage = "Errore salvataggio: \(error.localizedDescription)"
        }
    }

    public func loadProject(from url: URL) {
        do {
            stop()
            let loaded = try ProjectStorage.load(from: url)
            self.project = loaded
            self.currentProjectURL = url
            self.currentBeat = 0.0
            rebuildAudioGraph()
            statusMessage = "Caricato: \(loaded.name)"
        } catch {
            lastErrorMessage = "Errore caricamento: \(error.localizedDescription)"
        }
    }

    /// Esporta il mixdown stereo offline in formato WAV usando AVAudioEngine Manual Rendering Mode.
    public func exportMixdown(to outputURL: URL) throws {
        let offlineEngine = AVAudioEngine()
        let renderFormat = AVAudioFormat(standardFormatWithSampleRate: project.sampleRate, channels: 2)!
        let maxFrames: AVAudioFrameCount = 4096

        try offlineEngine.enableManualRenderingMode(.offline, format: renderFormat, maximumFrameCount: maxFrames)

        let audioDir = ProjectStorage.audioDirectoryURL(for: currentProjectURL)
        var maxEndBeat: Double = 4.0

        for track in project.tracks where track.kind == .audio && project.isTrackAudible(track) {
            let player = AVAudioPlayerNode()
            let mixer = AVAudioMixerNode()
            offlineEngine.attach(player)
            offlineEngine.attach(mixer)
            offlineEngine.connect(player, to: mixer, format: renderFormat)
            offlineEngine.connect(mixer, to: offlineEngine.mainMixerNode, format: renderFormat)
            mixer.outputVolume = track.volume
            mixer.pan = track.pan

            for clip in track.audioClips {
                maxEndBeat = max(maxEndBeat, clip.startBeat + clip.durationBeats)
                let fileURL = audioDir.appendingPathComponent(clip.audioFileName)
                guard FileManager.default.fileExists(atPath: fileURL.path),
                      let file = try? AVAudioFile(forReading: fileURL) else { continue }

                let startSec = MusicalTime.beatsToSeconds(clip.startBeat, bpm: project.tempoBPM)
                let startSample = AVAudioFramePosition(startSec * renderFormat.sampleRate)
                let startTime = AVAudioTime(sampleTime: startSample, atRate: renderFormat.sampleRate)

                let durSec = MusicalTime.beatsToSeconds(clip.durationBeats, bpm: project.tempoBPM)
                let startFrame = AVAudioFramePosition(clip.offsetSeconds * file.fileFormat.sampleRate)
                let count = min(
                    AVAudioFrameCount(durSec * file.fileFormat.sampleRate),
                    AVAudioFrameCount(max(0, file.length - startFrame))
                )
                if count > 0 {
                    player.scheduleSegment(file, startingFrame: startFrame, frameCount: count, at: startTime, completionHandler: nil)
                }
            }
            player.play()
        }

        try offlineEngine.start()

        let totalSeconds = MusicalTime.beatsToSeconds(maxEndBeat, bpm: project.tempoBPM)
        let totalFrames = AVAudioFramePosition(totalSeconds * renderFormat.sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: offlineEngine.manualRenderingFormat, frameCapacity: maxFrames) else {
            throw AudioEngineError.exportFailed("Impossibile allocare buffer di rendering")
        }

        let outFile = try AVAudioFile(forWriting: outputURL, settings: renderFormat.settings)
        var renderedFrames: AVAudioFramePosition = 0

        while renderedFrames < totalFrames {
            let framesToRender = AVAudioFrameCount(min(AVAudioFramePosition(maxFrames), totalFrames - renderedFrames))
            let status = try offlineEngine.renderOffline(framesToRender, to: buffer)
            switch status {
            case .success:
                try outFile.write(from: buffer)
                renderedFrames += AVAudioFramePosition(buffer.frameLength)
            case .insufficientDataFromInputNode, .cannotDoInCurrentContext:
                break
            case .error:
                throw AudioEngineError.exportFailed("Errore durante il rendering offline")
            @unknown default:
                break
            }
        }

        offlineEngine.stop()
        statusMessage = "Mixdown esportato"
    }
}
