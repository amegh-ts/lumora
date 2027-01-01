import Foundation
import Testing

@testable import LumoraApp

@MainActor
struct PlaybackTargetTests {
    @Test func onlySafeTargetsReachThePlayer() {
        #expect(PlaybackEngine.isSafeTarget("/Movies/a.mkv", isFile: true))
        #expect(PlaybackEngine.isSafeTarget("https://example.com/a.mp4", isFile: false))
        #expect(!PlaybackEngine.isSafeTarget("edl://a", isFile: true))
        #expect(!PlaybackEngine.isSafeTarget("/Movies/lavfi://a", isFile: true))
        #expect(!PlaybackEngine.isSafeTarget("lavfi://testsrc", isFile: false))
        #expect(!PlaybackEngine.isSafeTarget("file:///etc/passwd", isFile: false))
    }

    @Test func webPagesGoThroughYtdlp() throws {
        #expect(PlaybackEngine.isDirectMediaURL(try #require(URL(string: "https://example.com/a.MKV?x=1"))))
        #expect(PlaybackEngine.isDirectMediaURL(try #require(URL(string: "rtsp://example.com/live"))))
        #expect(!PlaybackEngine.isDirectMediaURL(try #require(URL(string: "https://example.com/watch?v=1"))))
    }

    @Test func languageLists() {
        #expect(PlaybackEngine.languageList(" EN, ja  es ") == "en,ja,es")
    }
}

struct StreamVariantTests {
    @Test func readsResolutionAndCodec() throws {
        let variant = try #require(StreamVariant(id: 3, title: "401 - 3840x2160 (2160p60) (av1 60 fps 8981 kbps)", isSelected: false))
        #expect(variant.height == 2160)
        #expect(variant.label == "2160p60")
        #expect(variant.detail == "AV1 · 9.0 Mbps")
        #expect(StreamVariant(id: 0, title: "audio only", isSelected: false) == nil)
    }

    @Test func menuHasOneEntryPerResolution() throws {
        let titles = ["1920x1080 (h264 30 fps 4000 kbps)", "1920x1080 (h264 60 fps 6000 kbps)", "1280x720 (h264 30 fps 2000 kbps)"]
        let variants = try titles.enumerated().map { try #require(StreamVariant(id: $0, title: $1, isSelected: false)) }
        let menu = StreamVariant.menuChoices(from: variants)
        #expect(Set(menu.map(\.id)) == [1, 2])
    }

    @Test func formatAlwaysFallsBack() {
        #expect(StreamQuality.ytdlFormat(maxHeight: 720).contains("[height<=?720]"))
        #expect(StreamQuality.ytdlFormat(maxHeight: 720).hasSuffix("/best"))
        #expect(!StreamQuality.ytdlFormat(maxHeight: nil).contains("height"))
    }
}

struct SubtitleNameTests {
    @Test func downloadedNamesStayInTheirFolder() {
        #expect(!SubtitleService.sanitizedComponent("../../etc/passwd").contains("/"))
        #expect(!SubtitleService.sanitizedComponent("../../etc/passwd").contains(".."))
        #expect(SubtitleService.sanitizedComponent("...") == "subtitle" || !SubtitleService.sanitizedComponent("...").contains("."))
        #expect(SubtitleService.sanitizedComponent(String(repeating: "a", count: 500)).count == 80)
        #expect(SubtitleService.sanitizedLanguage("PT-br") == "pt-br")
        #expect(SubtitleService.sanitizedLanguage("../x") == "und")
    }

    @Test func recognisesSubtitleFiles() {
        #expect(SubtitleService.isSubtitleFile(URL(fileURLWithPath: "/a/b.SRT")))
        #expect(!SubtitleService.isSubtitleFile(URL(fileURLWithPath: "/a/b.mkv")))
    }
}

struct LibraryDataTests {
    @Test func oneDamagedRecordDoesNotLoseTheLibrary() throws {
        let json = #"[{"url":"file:///a.mkv","title":"A","resumeTime":42},{"broken":true},7,{"url":"file:///b.mkv"}]"#
        let records = try JSONDecoder().decode(LossyArray<LibraryRecord>.self, from: Data(json.utf8)).elements
        #expect(records.map(\.title) == ["A", "b.mkv"])
        #expect(records[0].resumeTime == 42)
        #expect(records[1].bookmarks.isEmpty)
    }

    @Test func times() {
        #expect(TimeFormatter.string(3661) == "1:01:01")
        #expect(TimeFormatter.string(59.9) == "0:59")
        #expect(TimeFormatter.string(nil) == "0:00")
        #expect(TimeFormatter.string(.infinity) == "0:00")
    }
}

/// Crash reports become public GitHub issues, so nothing personal may be left in them.
struct CrashReportPrivacyTests {
    @Test(arguments: [
        "open /Users/someone/Movies/Secret Show/S01.mkv", "url https://tv.example.com/user/pass/1.m3u8",
        "Opening Secret.Show.S01E02.mkv", "Failed to resolve hostname secret-iptv.example", "connect 192.168.1.20:8080",
        "Couldn't play “Secret Show”"
    ])
    func removesPersonalDetails(_ message: String) {
        let result = CrashReporter.scrubPlayerMessage(message).lowercased()
        for word in ["secret", "someone", "example", "pass", "192.168"] {
            #expect(!result.contains(word), "\(result)")
        }
    }

    @Test func keepsUsefulText() {
        #expect(CrashReporter.scrubPlayerMessage("vo/gpu-next: failed to create swapchain") == "vo/gpu-next: failed to create swapchain")
    }
}
