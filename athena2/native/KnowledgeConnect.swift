import AppKit
import Foundation

final class AthenaServices: NSObject {
    private func dispatch(_ pasteboard: NSPasteboard, action: String, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        let objects = pasteboard.readObjects(forClasses: [NSURL.self], options: options) ?? []
        var paths = objects.compactMap { ($0 as? NSURL)?.path }
        if paths.isEmpty {
            paths = pasteboard.propertyList(forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")) as? [String] ?? []
        }
        guard !paths.isEmpty else { error.pointee = "Select one or more files or folders in Finder."; return }
        guard let config = Bundle.main.url(forResource: "AthenaConfig", withExtension: "plist"),
              let data = try? Data(contentsOf: config),
              let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let settings = obj as? [String: String],
              let python = settings["Python"], let profile = settings["Profile"],
              let script = Bundle.main.url(forResource: "Athena.v10", withExtension: "py")
        else { error.pointee = "Athena installation configuration is missing."; return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: python)
        process.arguments = [script.path, "--data-dir", profile, action] + paths
        let errPipe = Pipe()
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errPipe
        do {
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus != 0 {
                let reason = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                error.pointee = ("Athena could not queue the request. " + String(reason.prefix(300))) as NSString
            }
        } catch { error.pointee = "Could not start Athena's queue helper. Check Python installation." }
    }

    @objc func addToAthena(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        dispatch(pasteboard, action: "--connect-path", error: error)
    }
    @objc func snapshotInAthena(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        dispatch(pasteboard, action: "--snapshot-path", error: error)
    }
    @objc func removeFromAthena(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        dispatch(pasteboard, action: "--disconnect-path", error: error)
    }
}
let app = NSApplication.shared
let provider = AthenaServices()
app.setActivationPolicy(.accessory)
app.servicesProvider = provider
NSUpdateDynamicServices()
app.run()
