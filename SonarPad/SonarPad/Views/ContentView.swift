import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var audioManager: AudioEngineManager
    @State private var importTargetTrackID: UUID?
    @State private var showAudioImporter = false
    @State private var showExportAlert = false
    @State private var exportAlertMessage = ""

    var body: some View {
        VStack(spacing: 0) {
            TransportBarView(
                onSave: {
                    audioManager.saveProject()
                },
                onExport: {
                    exportProjectMixdown()
                }
            )

            ScrollView(.vertical, showsIndicators: true) {
                HStack(alignment: .top, spacing: 0) {
                    TrackListView { trackID in
                        importTargetTrackID = trackID
                        showAudioImporter = true
                    }

                    TimelineView()
                }
            }

            // Barra di stato inferiore stile Sonar
            HStack {
                Circle()
                    .fill(audioManager.isPlaying ? SonarTheme.playGreen : SonarTheme.textSecondary)
                    .frame(width: 8, height: 8)
                Text(audioManager.statusMessage)
                    .font(.caption)
                    .foregroundColor(SonarTheme.textSecondary)

                Spacer()

                if let err = audioManager.lastErrorMessage {
                    Text(err)
                        .font(.caption)
                        .foregroundColor(SonarTheme.recordRed)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(SonarTheme.backgroundSecondary)
            .overlay(Rectangle().frame(height: 1).foregroundColor(SonarTheme.borderSubtle), alignment: .top)
        }
        .background(SonarTheme.backgroundPrimary)
        .fileImporter(
            isPresented: $showAudioImporter,
            allowedContentTypes: [.audio],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result,
               let url = urls.first,
               let trackID = importTargetTrackID {
                audioManager.importAudioFile(from: url, intoTrackID: trackID)
            }
        }
        .alert("Esportazione Mixdown", isPresented: $showExportAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(exportAlertMessage)
        }
    }

    private func exportProjectMixdown() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let outURL = docs.appendingPathComponent("\(audioManager.project.name)_Mixdown.wav")
        do {
            try audioManager.exportMixdown(to: outURL)
            exportAlertMessage = "Mixdown salvato in:\n\(outURL.lastPathComponent)"
        } catch {
            exportAlertMessage = error.localizedDescription
        }
        showExportAlert = true
    }
}
