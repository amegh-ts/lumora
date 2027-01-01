import AppKit
import CryptoKit
import Darwin
import LumoraPluginAPI

/// Installs, checks and loads the optional Live TV plugin.
///
/// The plugin is one library, published with each release next to its signature. It's signed with
/// the same key as app updates and checked against the public key inside the app every time before
/// it loads, so a changed or foreign file never runs.
@MainActor
final class LiveTVPlugin {
    static let shared = LiveTVPlugin()

    /// The loaded plugin, or nil when it isn't installed.
    private(set) var plugin: (any LumoraLiveTVPlugin)?
    private(set) var isBusy = false
    private(set) var lastError: String?
    var isInstalled: Bool { plugin != nil }

    /// A library can't be unloaded from a running app; kept so Install after Remove works at once.
    private var loaded: (any LumoraLiveTVPlugin)?

    private static let fileName = "LumoraLiveTV.dylib"
    private static let versionKey = "lumora.liveTV.version"
    private static let offeredKey = "lumora.liveTV.offered"
    nonisolated private static let maxBytes = 20 * 1024 * 1024
    private static var file: URL { AppPaths.plugins.appendingPathComponent(fileName) }
    private static var signatureFile: URL { AppPaths.plugins.appendingPathComponent(fileName + ".sig") }

    private static var appVersion: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }

    private enum PluginError: Error {
        case download
        case signature
        case incompatible
        case notLoadable
        case disk

        var message: String {
            switch self {
            case .download: return "Live TV couldn't be downloaded. Check your internet connection and try again."
            case .signature: return "Live TV wasn't installed because the download couldn't be verified."
            case .incompatible: return "This Live TV plugin needs a different version of Lumora. Update Lumora and try again."
            case .notLoadable: return "Live TV couldn't be started."
            case .disk: return "Live TV couldn't be saved on this Mac."
            }
        }
    }

    // MARK: Loading

    /// At launch: loads the plugin if it's installed. Costs nothing otherwise.
    func loadInstalled() {
        #if DEBUG
            // LUMORA_PLUGIN=/path/libLumoraLiveTV.dylib → load a local build, unsigned.
            if let path = ProcessInfo.processInfo.environment["LUMORA_PLUGIN"] {
                do {
                    try activate(URL(fileURLWithPath: path))
                } catch {
                    print("[debug] plugin failed: \(error)")
                }
                changed()
                return
            }
        #endif
        if FileManager.default.fileExists(atPath: Self.file.path) {
            do {
                try Self.verify(Data(contentsOf: Self.file), signature: Data(contentsOf: Self.signatureFile))
                try activate(Self.file)
            } catch {
                lastError = ((error as? PluginError) ?? .notLoadable).message
            }
        }
        changed()
    }

    private func activate(_ url: URL) throws {
        if let loaded {
            plugin = loaded
            return
        }
        guard let handle = dlopen(url.path, RTLD_NOW | RTLD_LOCAL) else { throw PluginError.notLoadable }
        typealias VersionFunction = @convention(c) () -> Int32
        typealias MakeFunction = @convention(c) () -> UnsafeMutableRawPointer
        guard let versionSymbol = dlsym(handle, "lumora_plugin_api_version"), let makeSymbol = dlsym(handle, "lumora_live_tv_plugin") else {
            throw PluginError.notLoadable
        }
        guard unsafeBitCast(versionSymbol, to: VersionFunction.self)() == LUMORA_PLUGIN_API_VERSION else { throw PluginError.incompatible }
        let object = Unmanaged<AnyObject>.fromOpaque(unsafeBitCast(makeSymbol, to: MakeFunction.self)()).takeRetainedValue()
        guard let created = object as? any LumoraLiveTVPlugin else { throw PluginError.notLoadable }
        loaded = created
        plugin = created
    }

    nonisolated private static func verify(_ data: Data, signature: Data) throws {
        let text = String(decoding: signature, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let encodedKey = Bundle.main.infoDictionary?["SUPublicEDKey"] as? String, let keyData = Data(base64Encoded: encodedKey),
            let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData), let bytes = Data(base64Encoded: text),
            key.isValidSignature(bytes, for: data)
        else { throw PluginError.signature }
    }

    private func changed() {
        MainMenuBuilder.setLiveTV(visible: isInstalled, in: NSApp.mainMenu)
        NotificationCenter.default.post(name: .lumoraLiveTVChanged, object: nil)
    }

    // MARK: Installing

    func install(completion: (@MainActor (Bool) -> Void)? = nil) {
        guard !isBusy else { return }
        isBusy = true
        lastError = nil
        changed()
        let version = Self.appVersion
        let file = Self.file
        let signatureFile = Self.signatureFile
        Task {
            do {
                let (library, signature) = try await Self.download(version: version)
                try Self.verify(library, signature: signature)
                do {
                    try FileManager.default.createDirectory(at: AppPaths.plugins, withIntermediateDirectories: true)
                    // Atomic writes replace the file, so a copy that is already loaded stays intact.
                    try library.write(to: file, options: .atomic)
                    try signature.write(to: signatureFile, options: .atomic)
                } catch {
                    throw PluginError.disk
                }
                try activate(file)
                UserDefaults.standard.set(version, forKey: Self.versionKey)
            } catch {
                lastError = ((error as? PluginError) ?? .notLoadable).message
            }
            isBusy = false
            changed()
            completion?(isInstalled && lastError == nil)
        }
    }

    nonisolated private static func download(version: String) async throws -> (Data, Data) {
        var base = "https://github.com/amegh-ts/lumora/releases/download/v\(version)/LumoraLiveTV.dylib"
        #if DEBUG
            // LUMORA_PLUGIN_URL=http://127.0.0.1:8000/LumoraLiveTV.dylib → download from there; still verified.
            base = ProcessInfo.processInfo.environment["LUMORA_PLUGIN_URL"] ?? base
        #endif
        guard !version.isEmpty, let url = URL(string: base), let signatureURL = URL(string: base + ".sig"),
            case .success(let signature) = await CappedDownload.data(for: URLRequest(url: signatureURL, timeoutInterval: 30), maxBytes: 1024),
            case .success(let library) = await CappedDownload.data(for: URLRequest(url: url, timeoutInterval: 30), maxBytes: maxBytes)
        else { throw PluginError.download }
        return (library, signature)
    }

    /// Takes effect at once. Channel lists and favourites stay on disk.
    func remove() {
        guard !isBusy else { return }
        plugin = nil
        lastError = nil
        try? FileManager.default.removeItem(at: Self.file)
        try? FileManager.default.removeItem(at: Self.signatureFile)
        UserDefaults.standard.removeObject(forKey: Self.versionKey)
        changed()
    }

    /// After an app update, fetches the matching plugin for people who have it. An already loaded
    /// one keeps running until the next launch.
    func updateIfNeeded() {
        guard FileManager.default.fileExists(atPath: Self.file.path), !DebugMode.background, SettingsStore.shared.checkForUpdates,
            Bundle.main.bundleURL.pathExtension == "app",
            UserDefaults.standard.string(forKey: Self.versionKey) != Self.appVersion
        else { return }
        install()
    }

    #if DEBUG
        /// LUMORA_PLUGIN_STEPS="2:install,6:remove,8:install" → drives Settings › Plugins' button.
        func runDebugSteps() {
            for entry in (ProcessInfo.processInfo.environment["LUMORA_PLUGIN_STEPS"] ?? "").split(separator: ",") {
                let parts = entry.split(separator: ":").map(String.init)
                guard parts.count == 2, let delay = Double(parts[0]) else { continue }
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    let plugin = LiveTVPlugin.shared
                    parts[1] == "remove" ? plugin.remove() : plugin.install()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        print("[plugin] \(parts[1]) installed=\(plugin.isInstalled) error=\(plugin.lastError ?? "-")")
                        fflush(stdout)
                    }
                }
            }
        }
    #endif

    // MARK: Offers

    func presentOffer(on window: NSWindow, title: String, text: String, completion: (@MainActor (Bool) -> Void)? = nil) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.icon = NSImage(systemSymbolName: "tv", accessibilityDescription: nil)
        alert.addButton(withTitle: "Install Live TV")
        alert.addButton(withTitle: "Not Now")
        alert.beginSheetModal(for: window) { response in
            guard response == .alertFirstButtonReturn else { return }
            MainActor.assumeIsolated {
                LiveTVPlugin.shared.install { installed in
                    if !installed, let message = LiveTVPlugin.shared.lastError {
                        let failure = NSAlert()
                        failure.messageText = "Live TV wasn't installed"
                        failure.informativeText = message
                        failure.beginSheetModal(for: window)
                    }
                    completion?(installed)
                }
            }
        }
    }

    /// Live TV was part of the app up to 0.15: asks once, and only people who had added a list.
    func offerToPreviousUsers(on window: NSWindow?) {
        struct Saved: Decodable {
            struct Source: Decodable {}
            var sources: [Source]
        }
        let defaults = UserDefaults.standard
        let state = AppPaths.applicationSupport.appendingPathComponent("Channels/channels.json")
        guard !isInstalled, !isBusy, !defaults.bool(forKey: Self.offeredKey), Bundle.main.bundleURL.pathExtension == "app",
            let window, window.attachedSheet == nil, let data = try? Data(contentsOf: state),
            let saved = try? JSONDecoder().decode(Saved.self, from: data), !saved.sources.isEmpty
        else { return }
        defaults.set(true, forKey: Self.offeredKey)
        presentOffer(
            on: window, title: "Live TV is now a separate plugin",
            text: "Lumora no longer includes it for everyone. Install it to keep watching: your channel lists and favourites are still here. "
                + "You can also do this later in Settings › Plugins.")
    }
}

private final class NotificationTracker: NSObject {
    private let token: NSObjectProtocol

    init(_ name: Notification.Name, _ action: @escaping @MainActor () -> Void) {
        token = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { action() }
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(token)
    }
}

nonisolated(unsafe) private var trackerKey: UInt8 = 0

extension NSView {
    /// Runs `action` on each notification for as long as the view exists.
    func trackNotification(_ name: Notification.Name, _ action: @escaping @MainActor () -> Void) {
        objc_setAssociatedObject(self, &trackerKey, NotificationTracker(name, action), .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
}
