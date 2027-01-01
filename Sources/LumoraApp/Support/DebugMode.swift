import Foundation

/// Timestamped event log for stream timing tests (DEBUG only, LUMORA_TIMELINE=1).
enum DebugTimeline {
    nonisolated(unsafe) static let start = Date()
    static func log(_ event: String) {
        #if DEBUG
            guard ProcessInfo.processInfo.environment["LUMORA_TIMELINE"] != nil else { return }
            print(String(format: "[time %6.2fs] ", Date().timeIntervalSince(start)) + event)
            fflush(stdout)
        #endif
    }
}

/// Test-only switches. Always false in release builds.
enum DebugMode {
    /// LUMORA_KEEP_CONTROLS=1: never auto-hide the control bar (for screenshots).
    static var keepControls: Bool {
        #if DEBUG
            return ProcessInfo.processInfo.environment["LUMORA_KEEP_CONTROLS"] != nil
        #else
            return false
        #endif
    }
    /// LUMORA_BACKGROUND=1: never activate or bring windows forward, keep rendering while covered.
    static var background: Bool {
        #if DEBUG
            return ProcessInfo.processInfo.environment["LUMORA_BACKGROUND"] != nil
        #else
            return false
        #endif
    }
}
