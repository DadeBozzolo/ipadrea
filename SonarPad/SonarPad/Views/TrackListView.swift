import SwiftUI

struct TrackListView: View {
    @EnvironmentObject var audioManager: AudioEngineManager
    var onImportAudio: (UUID) -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Header colonna tracce
            HStack {
                Text("TRACCE")
                    .font(.caption.bold())
                    .foregroundColor(SonarTheme.textSecondary)
                Spacer()
                Menu {
                    Button {
                        audioManager.addTrack(kind: .audio)
                    } label: {
                        Label("Nuova Traccia Audio", systemImage: "waveform")
                    }
                    Button {
                        audioManager.addTrack(kind: .instrument)
                    } label: {
                        Label("Nuova Traccia Synth/MIDI", systemImage: "pianokeys")
                    }
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundColor(SonarTheme.accentOrange)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(SonarTheme.backgroundSecondary)
            .overlay(Rectangle().frame(height: 1).foregroundColor(SonarTheme.borderSubtle), alignment: .bottom)

            ForEach($audioManager.project.tracks) { $track in
                TrackHeaderRow(
                    track: $track,
                    onImport: { onImportAudio(track.id) },
                    onDelete: { audioManager.deleteTrack(id: track.id) },
                    onMixChanged: { audioManager.applyMixerStates() }
                )
            }
        }
        .frame(width: 280)
        .background(SonarTheme.backgroundSecondary)
        .overlay(Rectangle().frame(width: 1).foregroundColor(SonarTheme.borderSubtle), alignment: .trailing)
    }
}

private struct TrackHeaderRow: View {
    @Binding var track: SonarTrack
    var onImport: () -> Void
    var onDelete: () -> Void
    var onMixChanged: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            // Barra colore traccia stile Sonar
            Rectangle()
                .fill(Color(hex: track.colorHex))
                .frame(width: 6)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: track.kind == .audio ? "waveform" : "pianokeys")
                        .font(.caption)
                        .foregroundColor(Color(hex: track.colorHex))

                    TextField("Nome", text: $track.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(SonarTheme.textPrimary)
                        .textFieldStyle(.plain)

                    Spacer()

                    if track.kind == .audio {
                        Button(action: onImport) {
                            Image(systemName: "folder.badge.plus")
                                .font(.caption)
                                .foregroundColor(SonarTheme.textSecondary)
                        }
                        .buttonStyle(.plain)
                    }

                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .font(.caption2)
                            .foregroundColor(SonarTheme.textSecondary.opacity(0.7))
                    }
                    .buttonStyle(.plain)
                }

                // Pulsanti M / S / R
                HStack(spacing: 6) {
                    ChannelFlagButton(label: "M", isOn: track.isMuted, color: SonarTheme.muteAmber) {
                        track.isMuted.toggle()
                        onMixChanged()
                    }
                    ChannelFlagButton(label: "S", isOn: track.isSoloed, color: SonarTheme.soloGreen) {
                        track.isSoloed.toggle()
                        onMixChanged()
                    }
                    if track.kind == .audio {
                        ChannelFlagButton(label: "R", isOn: track.isRecordArmed, color: SonarTheme.recordRed) {
                            track.isRecordArmed.toggle()
                        }
                    }

                    Spacer()

                    Text("Vol \(Int(track.volume * 100))%")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(SonarTheme.textSecondary)
                }

                // Fader Volume & Pan
                HStack(spacing: 8) {
                    Slider(value: $track.volume, in: 0...1.25) { _ in
                        onMixChanged()
                    }
                    .tint(Color(hex: track.colorHex))

                    Slider(value: $track.pan, in: -1...1) { _ in
                        onMixChanged()
                    }
                    .frame(width: 64)
                    .tint(SonarTheme.accentOrange)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
        .frame(height: 92)
        .background(SonarTheme.backgroundPanel)
        .overlay(Rectangle().frame(height: 1).foregroundColor(SonarTheme.borderSubtle), alignment: .bottom)
    }
}

private struct ChannelFlagButton: View {
    let label: String
    let isOn: Bool
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(isOn ? .black : SonarTheme.textSecondary)
                .frame(width: 24, height: 22)
                .background(isOn ? color : SonarTheme.backgroundPrimary)
                .cornerRadius(4)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(SonarTheme.borderSubtle, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
