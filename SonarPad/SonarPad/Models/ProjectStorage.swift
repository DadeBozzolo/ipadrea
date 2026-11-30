import Foundation

public enum ProjectStorageError: Error {
    case invalidBundle
    case encodingFailed
    case decodingFailed
}

/// Gestisce il salvataggio e caricamento di progetti `.sonaripad` (cartella bundle con `project.json` + `Audio/`).
public final class ProjectStorage {
    public static let projectFileName = "project.json"
    public static let audioFolderName = "Audio"

    public static func defaultProjectsRootURL() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("SonarPadProjects", isDirectory: true)
    }

    public static func bundleURL(for project: SonarProject, in rootURL: URL = defaultProjectsRootURL()) -> URL {
        let safeName = project.name
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        return rootURL.appendingPathComponent("\(safeName)-\(project.id.uuidString.prefix(8)).sonaripad", isDirectory: true)
    }

    public static func audioDirectoryURL(for bundleURL: URL) -> URL {
        bundleURL.appendingPathComponent(audioFolderName, isDirectory: true)
    }

    public static func save(_ project: SonarProject, to bundleURL: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: bundleURL, withIntermediateDirectories: true)
        try fm.createDirectory(at: audioDirectoryURL(for: bundleURL), withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(project)
        let jsonURL = bundleURL.appendingPathComponent(projectFileName)
        try data.write(to: jsonURL, options: .atomic)
    }

    public static func load(from bundleURL: URL) throws -> SonarProject {
        let jsonURL = bundleURL.appendingPathComponent(projectFileName)
        let data = try Data(contentsOf: jsonURL)
        let decoder = JSONDecoder()
        return try decoder.decode(SonarProject.self, from: data)
    }

    public static func listSavedProjects(in rootURL: URL = defaultProjectsRootURL()) -> [URL] {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(
            at: rootURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return items.filter { $0.pathExtension == "sonaripad" }
    }
}
