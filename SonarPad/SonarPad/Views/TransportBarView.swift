import SwiftUI

struct TransportBarView: View {
    @EnvironmentObject var audioManager: AudioEngineManager
    var onSave: () -> Void
    var onExport: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            // Logo & Nome Progetto
            HStack(spacing: 8) {
                Image(systemName: "waveform.path.ecg")
                    .font(.title3.bold())
                    .foregroundColor(SonarTheme.accentOrange)
                VStack(alignment: .leading, spacing: 1) {
                    Text("SONARPAD")
                        .font(.caption.bold())
                        .tracking(1.5)
                        .foregroundColor(SonarTheme.accentOrange)
                    Text(audioManager.project.name)
                        .font(.caption2)
                        .foregroundColor(SonarTheme.textSecondary)
                        .lineLimit(1)
                }
            }
            .padding(.trailing, 8)

            Divider().frame(height: 28).background(SonarTheme.borderSubtle)

            // Pulsanti Trasporto
            HStack(spacing: 6) {
                TransportButton(systemName: "backward.end.fill", isActive: false, activeColor: SonarTheme.accentBlue) {
                    audioManager.rewindToZero()
                }
                TransportButton(systemName: "stop.fill", isActive: !audioManager.isPlaying, activeColor: SonarTheme.textSecondary) {
                    audioManager.stop()
                }
                TransportButton(
                    systemName: audioManager.isPlaying ? "pause.fill" : "play.fill",
                    isActive: audioManager.isPlaying,
                    activeColor: SonarTheme.playGreen
                ) {
                    audioManager.togglePlay()
                }
                TransportButton(
                    systemName: "record.circle.fill",
                    isActive: audioManager.isRecording,
                    activeColor: SonarTheme.recordRed
                ) {
                    audioManager.toggleRecord()
                }
            }

            // Display LCD Bar:Beat:Tick & Tempo
            let musicalTime = MusicalTime.from(
                beats: audioManager.currentBeat,
                numerator: audioManager.project.timeSignatureNumerator
            )
            let seconds = MusicalTime.beatsToSeconds(audioManager.currentBeat, bpm: audioManager.project.tempoBPM)

            HStack(spacing: 12) {
                VStack(alignment: .trailing, spacing: 1) {
                    Text(musicalTime.formatted)
                        .font(.system(size: 16, weight: .bold, design: .monospaced))
                        .foregroundColor(SonarTheme.accentOrange)
                    Text(MusicalTime.formatSeconds(seconds))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(SonarTheme.textSecondary)
                }

                Divider().frame(height: 24).background(SonarTheme.borderSubtle)

                // BPM & Time Signature
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text("\(Int(audioManager.project.tempoBPM)) BPM")
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundColor(SonarTheme.textPrimary)
                        Stepper("", value: $audioManager.project.tempoBPM, in: 40...240, step: 1)
                            .labelsHidden()
                            .scaleEffect(0.75)
                            .frame(width: 68, height: 22)
                    }
                    Text("\(audioManager.project.timeSignatureNumerator)/\(audioManager.project.timeSignatureDenominator)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(SonarTheme.textSecondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(SonarTheme.backgroundPrimary)
            .cornerRadius(6)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(SonarTheme.borderSubtle, lineWidth: 1))

            // Loop & Metronomo
            HStack(spacing: 6) {
                TogglePillButton(
                    title: "LOOP",
                    systemName: "repeat",
                    isOn: audioManager.project.loopEnabled,
                    color: SonarTheme.accentBlue
                ) {
                    audioManager.project.loopEnabled.toggle()
                }

                TogglePillButton(
                    title: "CLICK",
                    systemName: "metronome.fill",
                    isOn: audioManager.project.metronomeEnabled,
                    color: SonarTheme.accentOrange
                ) {
                    audioManager.project.metronomeEnabled.toggle()
                    audioManager.applyMixerStates()
                }
            }

            Spacer()

            // Master Peak Meter
            VStack(alignment: .leading, spacing: 3) {
                Text("MASTER")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(SonarTheme.textSecondary)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(SonarTheme.backgroundPrimary)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(
                                LinearGradient(
                                    colors: [SonarTheme.playGreen, SonarTheme.muteAmber, SonarTheme.recordRed],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: geo.size.width * CGFloat(audioManager.masterPeakLevel))
                    }
                }
                .frame(width: 90, height: 8)
            }

            // Salva & Export
            HStack(spacing: 8) {
                Button(action: onSave) {
                    Label("Salva", systemImage: "square.and.arrow.down")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)
                .tint(SonarTheme.accentBlue)

                Button(action: onExport) {
                    Label("Esporta", systemImage: "waveform.badge.plus")
                        .font(.caption.bold())
                }
                .buttonStyle(.borderedProminent)
                .tint(SonarTheme.accentOrange)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(SonarTheme.backgroundSecondary)
        .overlay(
            Rectangle()
                .frame(height: 1)
                .foregroundColor(SonarTheme.borderSubtle),
            alignment: .bottom
        )
    }
}

private struct TransportButton: View {
    let systemName: String
    let isActive: Bool
    let activeColor: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(isActive ? .white : SonarTheme.textPrimary)
                .frame(width: 34, height: 32)
                .background(isActive ? activeColor : SonarTheme.backgroundPanel)
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(SonarTheme.borderSubtle, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

private struct TogglePillButton: View {
    let title: String
    let systemName: String
    let isOn: Bool
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: systemName)
                    .font(.caption2)
                Text(title)
                    .font(.system(size: 10, weight: .bold))
            }
            .foregroundColor(isOn ? .white : SonarTheme.textSecondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(isOn ? color : SonarTheme.backgroundPanel)
            .cornerRadius(6)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(SonarTheme.borderSubtle, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
