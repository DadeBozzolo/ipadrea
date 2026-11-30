import XCTest
@testable import SonarPad

final class SonarPadTests: XCTestCase {

    func testMusicalTimeConversion() {
        let t0 = MusicalTime.from(beats: 0.0, numerator: 4)
        XCTAssertEqual(t0, MusicalTime(bar: 1, beat: 1, tick: 0))
        XCTAssertEqual(t0.formatted, "001:01:000")

        let t4 = MusicalTime.from(beats: 4.0, numerator: 4)
        XCTAssertEqual(t4, MusicalTime(bar: 2, beat: 1, tick: 0))
        XCTAssertEqual(t4.formatted, "002:01:000")

        let tHalf = MusicalTime.from(beats: 1.5, numerator: 4)
        XCTAssertEqual(tHalf, MusicalTime(bar: 1, beat: 2, tick: 480))
    }

    func testBeatsAndSecondsRoundTrip() {
        let bpm = 120.0
        let seconds = MusicalTime.beatsToSeconds(8.0, bpm: bpm)
        XCTAssertEqual(seconds, 4.0, accuracy: 0.0001)

        let beats = MusicalTime.secondsToBeats(seconds, bpm: bpm)
        XCTAssertEqual(beats, 8.0, accuracy: 0.0001)
    }

    func testTrackMuteSoloLogic() {
        let t1 = SonarTrack(name: "Audio 1", kind: .audio, isMuted: false, isSoloed: false)
        let t2 = SonarTrack(name: "Audio 2", kind: .audio, isMuted: false, isSoloed: true)
        let t3 = SonarTrack(name: "Audio 3", kind: .audio, isMuted: true, isSoloed: true)

        let project = SonarProject(tracks: [t1, t2, t3])
        XCTAssertFalse(project.isTrackAudible(t1))
        XCTAssertTrue(project.isTrackAudible(t2))
        XCTAssertFalse(project.isTrackAudible(t3))
    }

    func testProjectBundleSaveAndLoadRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SonarPadTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        var project = SonarProject(name: "Test Session", tempoBPM: 128.0)
        project.arrangerSections.append(ArrangerSection(type: .chorus, startBeat: 16, lengthBeats: 16))
        project.markers.append(SonarMarker(name: "Drop", beat: 32))

        let bundleURL = ProjectStorage.bundleURL(for: project, in: tempDir)
        try ProjectStorage.save(project, to: bundleURL)

        let loaded = try ProjectStorage.load(from: bundleURL)
        XCTAssertEqual(loaded, project)
        XCTAssertTrue(FileManager.default.fileExists(atPath: ProjectStorage.audioDirectoryURL(for: bundleURL).path))
    }

    func testMetronomeBufferGenerator() {
        let buffer = MetronomeBufferGenerator.makeClickBuffer(frequency: 1200.0, durationSeconds: 0.04, sampleRate: 44100.0)
        XCTAssertNotNil(buffer)
        XCTAssertGreaterThan(buffer?.frameLength ?? 0, 0)
        XCTAssertEqual(buffer?.format.channelCount, 2)
    }
}
