import SwiftUI

struct TimelineView: View {
    @EnvironmentObject var audioManager: AudioEngineManager
    let pixelsPerBeat: CGFloat = 44.0
    let totalBars: Int = 32

    private var beatsPerBar: Int {
        max(1, audioManager.project.timeSignatureNumerator)
    }

    private var totalBeats: Int {
        totalBars * beatsPerBar
    }

    private var canvasWidth: CGFloat {
        CGFloat(totalBeats) * pixelsPerBeat
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: true) {
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    // Righello battute (Bar Ruler)
                    TimelineRulerView(
                        totalBars: totalBars,
                        beatsPerBar: beatsPerBar,
                        pixelsPerBeat: pixelsPerBeat,
                        loopEnabled: audioManager.project.loopEnabled,
                        loopStart: audioManager.project.loopStartBeats,
                        loopEnd: audioManager.project.loopEndBeats
                    )
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let targetBeat = max(0.0, Double(value.location.x / pixelsPerBeat))
                                audioManager.seek(toBeat: targetBeat)
                            }
                    )

                    // Tracce & Clip
                    ForEach(audioManager.project.tracks) { track in
                        TrackLaneView(
                            track: track,
                            totalBeats: totalBeats,
                            beatsPerBar: beatsPerBar,
                            pixelsPerBeat: pixelsPerBeat
                        )
                    }
                }
                .frame(width: canvasWidth, alignment: .topLeading)

                // Playhead verticale
                Rectangle()
                    .fill(SonarTheme.accentOrange)
                    .frame(width: 2)
                    .offset(x: CGFloat(audioManager.currentBeat) * pixelsPerBeat)
                    .allowsHitTesting(false)
            }
        }
        .background(SonarTheme.backgroundPrimary)
    }
}

private struct TimelineRulerView: View {
    let totalBars: Int
    let beatsPerBar: Int
    let pixelsPerBeat: CGFloat
    let loopEnabled: Bool
    let loopStart: Double
    let loopEnd: Double

    var body: some View {
        ZStack(alignment: .topLeading) {
            if loopEnabled && loopEnd > loopStart {
                Rectangle()
                    .fill(SonarTheme.accentBlue.opacity(0.28))
                    .frame(width: CGFloat(loopEnd - loopStart) * pixelsPerBeat, height: 14)
                    .offset(x: CGFloat(loopStart) * pixelsPerBeat)
            }

            HStack(spacing: 0) {
                ForEach(0..<totalBars, id: \.self) { barIndex in
                    ZStack(alignment: .bottomLeading) {
                        Rectangle()
                            .fill(Color.clear)
                            .frame(width: CGFloat(beatsPerBar) * pixelsPerBeat, height: 36)
                            .overlay(
                                Rectangle().frame(width: 1).foregroundColor(SonarTheme.borderSubtle),
                                alignment: .leading
                            )
                        Text("\(barIndex + 1)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(SonarTheme.textSecondary)
                            .padding(.leading, 5)
                            .padding(.bottom, 4)
                    }
                }
            }
        }
        .frame(height: 36)
        .background(SonarTheme.backgroundSecondary)
        .overlay(Rectangle().frame(height: 1).foregroundColor(SonarTheme.borderSubtle), alignment: .bottom)
    }
}

private struct TrackLaneView: View {
    let track: SonarTrack
    let totalBeats: Int
    let beatsPerBar: Int
    let pixelsPerBeat: CGFloat

    var body: some View {
        ZStack(alignment: .leading) {
            // Griglia verticale battute
            HStack(spacing: 0) {
                ForEach(0..<totalBeats, id: \.self) { beatIdx in
                    let isBarLine = (beatIdx % beatsPerBar) == 0
                    Rectangle()
                        .fill(Color.clear)
                        .frame(width: pixelsPerBeat, height: 92)
                        .overlay(
                            Rectangle()
                                .frame(width: isBarLine ? 1.0 : 0.5)
                                .foregroundColor(
                                    isBarLine ? SonarTheme.borderSubtle : SonarTheme.borderSubtle.opacity(0.35)
                                ),
                            alignment: .leading
                        )
                }
            }

            // Clip Audio
            ForEach(track.audioClips) { clip in
                ClipBlockView(
                    title: clip.name,
                    color: Color(hex: track.colorHex),
                    width: max(20, CGFloat(clip.durationBeats) * pixelsPerBeat),
                    isAudio: true
                )
                .offset(x: CGFloat(clip.startBeat) * pixelsPerBeat)
            }

            // Clip MIDI
            ForEach(track.midiClips) { clip in
                ClipBlockView(
                    title: clip.name,
                    color: Color(hex: track.colorHex),
                    width: max(20, CGFloat(clip.durationBeats) * pixelsPerBeat),
                    isAudio: false
                )
                .offset(x: CGFloat(clip.startBeat) * pixelsPerBeat)
            }
        }
        .frame(height: 92)
        .background(SonarTheme.backgroundPrimary)
        .overlay(Rectangle().frame(height: 1).foregroundColor(SonarTheme.borderSubtle), alignment: .bottom)
    }
}

private struct ClipBlockView: View {
    let title: String
    let color: Color
    let width: CGFloat
    let isAudio: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: isAudio ? "waveform" : "pianokeys")
                    .font(.system(size: 10))
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color.opacity(0.85))

            Spacer()
        }
        .frame(width: width, height: 82)
        .background(color.opacity(0.28))
        .cornerRadius(5)
        .overlay(RoundedRectangle(cornerRadius: 5).stroke(color, lineWidth: 1.2))
    }
}
