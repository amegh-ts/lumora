import AppKit
import LumoraPluginAPI

/// Entry points the app looks up after loading this library (see LumoraPluginAPI.h).
@_cdecl("lumora_plugin_api_version")
public func lumoraPluginAPIVersion() -> Int32 {
    LUMORA_PLUGIN_API_VERSION
}

@_cdecl("lumora_live_tv_plugin")
public func lumoraLiveTVPlugin() -> UnsafeMutableRawPointer {
    nonisolated(unsafe) var pointer: UnsafeMutableRawPointer?
    MainActor.assumeIsolated {
        pointer = Unmanaged.passRetained(Plugin()).toOpaque()
    }
    return pointer!
}

@MainActor
private final class Plugin: NSObject, LumoraLiveTVPlugin {
    func makePlayer(for host: any LumoraPlayerHost) -> any LumoraLiveTVPlayer {
        LiveTVController(host: host)
    }
}
