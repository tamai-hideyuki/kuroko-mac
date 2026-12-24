import AppKit
import Domain
import Ports

/// アプリケーションフォルダの直下だけを探す。ダウンロードしたままのアプリなどは対象にしない。
public struct ApplicationFolders: InstalledApps {
    private let folders = [
        "/Applications",
        "/Applications/Utilities",
        "/System/Applications",
        "/System/Applications/Utilities",
        "/System/Cryptexes/App/System/Applications",
    ]

    public init() {}

    public func all() -> [InstalledApp] {
        let files = FileManager.default
        let paths = folders.flatMap { folder in
            ((try? files.contentsOfDirectory(atPath: folder)) ?? [])
                .filter { $0.hasSuffix(".app") }
                .map { "\(folder)/\($0)" }
        }
        return (paths + ["/System/Library/CoreServices/Finder.app"]).map(InstalledApp.init(at:))
    }
}

extension InstalledApp {
    init(at path: String) {
        let names = [FileManager.default.displayName(atPath: path), (path as NSString).lastPathComponent].map {
            $0.hasSuffix(".app") ? String($0.dropLast(4)) : $0
        }
        self.init(names: names, path: path)
    }
}

public struct OpenCommand: AppOpener, WebOpener {
    public init() {}

    public func open(_ app: InstalledApp) -> Bool { run(["-a", app.path]) }

    public func open(_ address: WebAddress, with browser: InstalledApp?) -> Bool {
        run((browser.map { ["-a", $0.path] } ?? []) + [address.text])
    }

    public func browsers() -> [InstalledApp] {
        guard let page = URL(string: "https://example.com") else { return [] }
        return NSWorkspace.shared.urlsForApplications(toOpen: page).map { InstalledApp(at: $0.path) }
    }

    private func run(_ arguments: [String]) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = arguments
        do { try process.run() } catch { return false }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }
}
