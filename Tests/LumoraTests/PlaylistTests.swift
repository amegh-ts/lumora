import Foundation
import Testing

@testable import LumoraApp

@MainActor
struct PlaylistStoreTests {
    private func store(_ count: Int) -> PlaylistStore {
        let store = PlaylistStore()
        store.add((0..<count).map { PlaybackItem(url: URL(fileURLWithPath: "/v/\($0).mkv")) })
        return store
    }

    @Test func playsInOrderAndStopsAtTheEnd() {
        let store = store(3)
        #expect(store.currentIndex == 0)
        #expect(store.next(auto: true)?.title == "1")
        #expect(store.next(auto: true)?.title == "2")
        #expect(store.next(auto: true) == nil)
        #expect(store.current?.title == "2")
    }

    @Test func repeatModes() {
        let store = store(2)
        store.repeatMode = .one
        #expect(store.next(auto: true)?.title == "0")
        // Pressing Next moves on even while repeating one item.
        #expect(store.next()?.title == "1")
        store.repeatMode = .all
        #expect(store.next(auto: true)?.title == "0")
        #expect(store.previous()?.title == "1")
    }

    @Test func shufflePlaysEveryItemOnce() {
        let store = store(20)
        store.shuffle = true
        var seen = [store.current!.title]
        while let item = store.next(auto: true) { seen.append(item.title) }
        #expect(seen.count == 20)
        #expect(Set(seen).count == 20)
        // Previous retraces the order played, then Next continues the pass.
        #expect(store.previous()?.title == seen[18])
        #expect(store.previous()?.title == seen[17])
        #expect(store.next()?.title != seen[17])
    }

    @Test func currentItemSurvivesEdits() {
        let store = store(5)
        store.select(at: 2)
        store.remove(at: 0)
        #expect(store.current?.title == "2")
        store.move(from: 0, to: 3)
        #expect(store.current?.title == "2")
        store.insert(PlaybackItem(url: URL(fileURLWithPath: "/v/new.mkv")))
        #expect(store.current?.title == "2")
        #expect(store.next()?.title == "new")
        store.clear()
        #expect(store.current == nil)
        #expect(store.next() == nil)
    }

    @Test func removingTheLastPlayingItem() {
        let store = store(2)
        store.select(at: 1)
        store.remove(at: 1)
        #expect(store.current?.title == "0")
        store.remove(at: 0)
        #expect(store.currentIndex == nil)
    }
}

struct PlaylistImporterTests {
    private let base = URL(fileURLWithPath: "/lists")

    @Test func readsM3U() throws {
        let text = "\u{FEFF}#EXTM3U\r\n#EXTINF:10,First, with comma\r\nsub/a.mkv\r\n\r\nhttps://example.com/b.mp4\r\n/abs/c.mkv\r\n"
        let entries = try #require(PlaylistImporter.parseM3U(text, base: base))
        #expect(entries.map(\.url.absoluteString) == ["file:///lists/sub/a.mkv", "https://example.com/b.mp4", "file:///abs/c.mkv"])
        #expect(entries.map(\.title) == ["First, with comma", nil, nil])
    }

    @Test func streamPlaylistsAreNotLists() {
        #expect(PlaylistImporter.parseM3U("#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=1\nlow.m3u8", base: base) == nil)
        #expect(PlaylistImporter.parseM3U("#EXTM3U\n#EXT-X-TARGETDURATION:4\n#EXTINF:4,\n1.ts", base: base) == nil)
    }

    @Test func readsPLSInNumberOrder() {
        let entries = PlaylistImporter.parsePLS("[playlist]\nFile2=b.mp3\nTitle1=One\nFile1=http://example.com/a\nTitle2=\n", base: base)
        #expect(entries.map(\.url.absoluteString) == ["http://example.com/a", "file:///lists/b.mp3"])
        #expect(entries.map(\.title) == ["One", nil])
    }

    /// mpv reads these as instructions, so a playlist must never pass them on.
    @Test(arguments: [
        "lavfi://testsrc", "edl://a", "memory://x", "av://lavfi:testsrc", "file:lavfi://x", "lavfi:testsrc", "file:///a/edl://b", "javascript://x"
    ])
    func dropsUnsafeEntries(_ entry: String) {
        #expect(PlaylistImporter.parseM3U(entry, base: base)?.isEmpty == true)
    }

    @Test func typedLinks() {
        #expect(PlaylistImporter.normalizedLink("youtube.com/watch?v=1")?.absoluteString == "https://youtube.com/watch?v=1")
        #expect(PlaylistImporter.normalizedLink("rtsp://cam.local/1")?.scheme == "rtsp")
        for text in ["", "hello", "two words.com", "file:///etc/passwd", "lavfi://testsrc", "https://"] {
            #expect(PlaylistImporter.normalizedLink(text) == nil, "\(text)")
        }
    }

    @Test func recognisesYouTubePlaylists() throws {
        let yes = ["https://www.youtube.com/playlist?list=PL1", "https://youtu.be/abc?list=PL1"]
        let no = ["https://www.youtube.com/watch?v=abc", "https://example.com/?list=PL1", "https://www.youtube.com/playlist?list="]
        for link in yes { #expect(PlaylistImporter.isYouTubePlaylist(try #require(URL(string: link))), "\(link)") }
        for link in no { #expect(!PlaylistImporter.isYouTubePlaylist(try #require(URL(string: link))), "\(link)") }
    }
}
