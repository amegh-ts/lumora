import CryptoKit
import Foundation
import Testing

@testable import LumoraApp
@testable import LumoraLiveTV

/// A plugin runs inside the app, so only files signed with Lumora's key may load.
struct PluginSignatureTests {
    private let key = Curve25519.Signing.PrivateKey()
    private let library = Data("library".utf8)
    private var publicKey: String { key.publicKey.rawRepresentation.base64EncodedString() }

    private func signature(_ version: String, name: String = "LumoraLiveTV", claimed: String? = nil) throws -> Data {
        let bytes = try key.signature(for: Data("\(name) \(version)\n".utf8) + library)
        return Data("\(claimed ?? version)\n\(bytes.base64EncodedString())\n".utf8)
    }

    @Test func acceptsASignedPlugin() throws {
        #expect(try LiveTVPlugin.verify(library, signature: signature("9.0.0"), publicKey: publicKey) == "9.0.0")
        #expect(try LiveTVPlugin.verify(library, signature: signature(LiveTVPlugin.minimumVersion), publicKey: publicKey) == LiveTVPlugin.minimumVersion)
    }

    @Test func refusesAnythingElse() throws {
        let good = try signature("9.0.0")
        #expect(throws: LiveTVPlugin.PluginError.signature) { try LiveTVPlugin.verify(library + Data([0]), signature: good, publicKey: publicKey) }
        let other = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation.base64EncodedString()
        #expect(throws: LiveTVPlugin.PluginError.signature) { try LiveTVPlugin.verify(library, signature: good, publicKey: other) }
        #expect(throws: LiveTVPlugin.PluginError.signature) { try LiveTVPlugin.verify(library, signature: good, publicKey: nil) }
        #expect(throws: LiveTVPlugin.PluginError.signature) { try LiveTVPlugin.verify(library, signature: Data(), publicKey: publicKey) }
        let renamed = try signature("9.0.0", name: "LumoraOther")
        #expect(throws: LiveTVPlugin.PluginError.signature) { try LiveTVPlugin.verify(library, signature: renamed, publicKey: publicKey) }
    }

    @Test func refusesOldPlugins() throws {
        let old = try signature("0.9.0")
        #expect(throws: LiveTVPlugin.PluginError.outdated) { try LiveTVPlugin.verify(library, signature: old, publicKey: publicKey) }
        let relabelled = try signature("0.9.0", claimed: "9.0.0")
        #expect(throws: LiveTVPlugin.PluginError.signature) { try LiveTVPlugin.verify(library, signature: relabelled, publicKey: publicKey) }
    }
}

struct ChannelListTests {
    private let list = """
        #EXTM3U
        #EXTINF:-1 tvg-id="News.in@HD" tvg-logo="https://example.com/n.png" group-title="News;World",News Live (720p)
        #EXTVLCOPT:http-user-agent=Agent/1.0
        #EXTVLCOPT:http-referrer=https://example.com/
        https://example.com/news.m3u8
        #EXTINF:-1 tvg-logo="file:///etc/passwd" group-title="Undefined",Plain
        http://example.com/plain
        #EXTINF:-1,Duplicate
        http://example.com/plain
        """

    @Test func readsChannels() throws {
        let channels = ChannelListParser.parse(list)
        #expect(channels.map(\.name) == ["News Live (720p)", "Plain"])
        let news = try #require(channels.first)
        #expect(news.group == "News")
        #expect(news.country == "in")
        #expect(news.userAgent == "Agent/1.0")
        #expect(news.referrer == "https://example.com/")
        #expect(channels[1].group == "Other")
        #expect(channels[1].logo == nil)
        // Headers belong to one channel only.
        #expect(channels[1].userAgent == nil)
    }

    @Test func namesKeepTheirCommas() {
        #expect(ChannelListParser.parse("#EXTINF:-1,News, Live\nhttp://a/1").first?.name == "News, Live")
        #expect(ChannelListParser.parse("#EXTINF:-1 group-title=\"A, B\",He said \"hi\", twice\nhttp://a/1").first?.name == "He said \"hi\", twice")
    }

    @Test func favouritesFollowTheFullName() {
        let old: Set = ["name:live", "name:sport", "name:gone"]
        let channels = ChannelListParser.parse("#EXTINF:-1,News, Live\nhttp://a/1\n#EXTINF:-1,Big, Sport\nhttp://a/2\n#EXTINF:-1,Sport\nhttp://a/3")
        // "Sport" is still a channel of its own, so its favourite stays where it is.
        #expect(Channel.keysMovedByCommaFix(in: channels, stored: old) == ["name:live": "name:newslive"])
        let withID = ChannelListParser.parse("#EXTINF:-1 tvg-id=\"n.in\",News, Live\nhttp://a/1")
        #expect(Channel.keysMovedByCommaFix(in: withID, stored: old).isEmpty)
    }

    @Test func webListsCannotOpenLocalFiles() {
        let text = "#EXTM3U\n#EXTINF:-1,A\n/etc/passwd\n#EXTINF:-1,B\nfile:///etc/passwd\n#EXTINF:-1,C\nlavfi://testsrc"
        #expect(ChannelListParser.parse(text).isEmpty)
    }

    @Test func channelsKeepTheirIdentity() {
        func channel(_ name: String, _ url: String, id: String? = nil) -> Channel {
            Channel(url: URL(string: url)!, name: name, group: "", logo: nil, country: nil, userAgent: nil, referrer: nil, tvgID: id)
        }
        #expect(channel("News (720p)", "http://a/1").key == channel("News [Geo-blocked]", "http://b/2").key)
        #expect(channel("A", "http://a/1", id: "X.in").key == channel("B", "http://b/2", id: "x.in").key)
        #expect(channel("News", "http://a/1").key != channel("Sport", "http://a/1").key)
    }

    @Test func streamPlaylistsAreNotChannelLists() {
        #expect(ChannelListParser.isStreamPlaylist("#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=1\na.m3u8"))
        #expect(!ChannelListParser.isStreamPlaylist(list))
    }
}
