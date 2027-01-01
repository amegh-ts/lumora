import AppKit
import LumoraPluginAPI

/// What the player knows about live TV: the channel on screen, the list channel up/down moves
/// through, and the channel before it (for "previous channel").
struct LiveTVState {
    var ring: [Channel] = []
    var ringTitle = ""
    var current: Channel?
    var previous: Channel?
    /// +1 / -1 while switching with channel up/down, 0 after a direct pick.
    var direction = 0
    var skipped = 0
}

/// Live TV in one player window: the channel panel, the banner and everything about tuning.
/// The player itself is reached only through `LumoraPlayerHost`.
@MainActor
final class LiveTVController: NSObject, LumoraLiveTVPlayer, ChannelPanelDelegate {
    /// Every window's controller; the channel lists are shared by all of them.
    private static let all = NSHashTable<LiveTVController>.weakObjects()

    private weak var host: (any LumoraPlayerHost)?
    private let channelPanel = ChannelPanel()
    private let channelBanner = ChannelBanner(frame: .zero)
    private var liveTV = LiveTVState()
    private var channelDigits = ""
    private var channelDigitWork: DispatchWorkItem?
    private var channelSkipWork: DispatchWorkItem?
    private var unloadWork: DispatchWorkItem?

    private var isWatchingChannel: Bool { host?.isPlayingChannel ?? false }

    init(host: any LumoraPlayerHost) {
        self.host = host
        super.init()
        Self.all.add(self)
        // Nothing loads at launch: Live TV reads its lists only when opened or used.
        channelPanel.delegate = self
        channelPanel.isHidden = true
        channelBanner.onStar = { [weak self] in self?.toggleFavourite() }
        channelBanner.onCancelSkip = { [weak self] in self?.cancelSkip() }
        #if DEBUG
            runDebugSteps()
        #endif
    }

    // MARK: State for the app

    var panelView: NSView { channelPanel }
    var bannerView: NSView { channelBanner }
    var isPanelVisible: Bool { !channelPanel.isHidden }
    var canGoToPreviousChannel: Bool { liveTV.previous != nil }
    var isCurrentChannelFavourite: Bool { liveTV.current.map(ChannelStore.shared.isFavourite) ?? false }

    func tearDown() {
        channelDigitWork?.cancel()
        channelSkipWork?.cancel()
        channelPanel.isHidden = true
        Self.all.remove(self)
        // The last window using the lists frees them.
        if !Self.all.allObjects.contains(where: { $0.isPanelVisible || $0.isWatchingChannel }) {
            ChannelStore.shared.unload()
        }
    }

    private func show(_ text: String, symbol: String, duration: TimeInterval) {
        host?.showMessage(text, symbol: symbol, duration: duration)
    }

    // MARK: Panel

    func setPanelVisible(_ visible: Bool) {
        if visible {
            host?.leaveMiniPlayer()
            channelPanel.playingKey = isWatchingChannel ? liveTV.current?.key : nil
            channelPanel.prepareToShow()
        }
        channelPanel.isHidden = !visible
        scheduleUnload()
        host?.channelPanelDidChange(visible)
    }

    func showAddListSheet() {
        channelPanel.addList(nil)
    }

    func addChannelList(from url: URL, data: Data, completion: @escaping (Bool) -> Void) {
        nonisolated(unsafe) let completion = completion
        Task { [weak self] in
            guard case .success(let channels) = await ChannelStore.parse(data, from: url), channels.count > 1 else {
                completion(false)
                return
            }
            DebugTimeline.log("channel list \(channels.count) channels")
            ChannelStore.shared.addSource(url: url, channels: channels)
            // Stay in the player: the Live TV panel opens with the new channels.
            self?.setPanelVisible(true)
            self?.show("Added \(ChannelStore.defaultName(for: url)) · \(channels.count.formatted()) channels", symbol: "tv", duration: 2.5)
            completion(true)
        }
    }

    func channelPanelDidClose(_ panel: ChannelPanel) {
        setPanelVisible(false)
    }

    func channelPanel(_ panel: ChannelPanel, play channel: Channel, ring: [Channel], ringTitle: String) {
        liveTV.ring = ring
        liveTV.ringTitle = ringTitle
        liveTV.direction = 0
        tune(to: channel)
    }

    // MARK: Tuning

    /// Plays a channel without touching the playlist of files.
    private func tune(to channel: Channel) {
        cancelSkip(keepDirection: true)
        if let current = liveTV.current, current.key != channel.key {
            liveTV.previous = current
        }
        liveTV.current = channel
        host?.playChannel(channel.url, title: channel.name, userAgent: channel.userAgent, referrer: channel.referrer)
        channelPanel.playingKey = channel.key
        updateChannelControls()
        channelBanner.show(channel, number: ChannelStore.shared.number(of: channel), favourite: ChannelStore.shared.isFavourite(channel))
    }

    /// Channel up (+1) / down (-1) within the list the channel was picked from.
    func stepChannel(_ delta: Int) {
        ChannelStore.shared.loadIfNeeded()
        let ring = liveTV.ring.isEmpty ? ChannelStore.shared.all : liveTV.ring
        guard !ring.isEmpty else { return }
        let start = liveTV.current.flatMap { current in ring.firstIndex { $0.key == current.key } } ?? (delta > 0 ? -1 : 0)
        // Skip channels already known to be down this session.
        var index = start
        for _ in 0..<ring.count {
            index = (index + delta + ring.count) % ring.count
            if !ChannelStore.shared.isUnavailable(ring[index]) { break }
        }
        liveTV.direction = delta
        tune(to: ring[index])
    }

    /// Back to the channel watched before this one.
    func goToPreviousChannel() {
        guard let previous = liveTV.previous else { return }
        liveTV.direction = 0
        tune(to: previous)
    }

    func toggleFavourite() {
        guard let channel = liveTV.current, isWatchingChannel else { return }
        ChannelStore.shared.toggleFavourite(channel)
        let favourite = ChannelStore.shared.isFavourite(channel)
        channelBanner.show(channel, number: ChannelStore.shared.number(of: channel), favourite: favourite, duration: 2)
        show(favourite ? "Added to Favourites" : "Removed from Favourites", symbol: favourite ? "star.fill" : "star", duration: 1.2)
    }

    func showChannelInfo() {
        guard let channel = liveTV.current, isWatchingChannel || ChannelStore.shared.isUnavailable(channel) else { return }
        let detail = ChannelStore.shared.isUnavailable(channel) ? "Unavailable right now" : nil
        channelBanner.show(
            channel, number: ChannelStore.shared.number(of: channel), favourite: ChannelStore.shared.isFavourite(channel), detail: detail, duration: 5)
    }

    private func updateChannelControls() {
        guard isWatchingChannel else {
            host?.setChannelMode(false, previousName: nil, nextName: nil)
            return
        }
        let ring = liveTV.ring.isEmpty ? ChannelStore.shared.all : liveTV.ring
        let index = liveTV.current.flatMap { current in ring.firstIndex { $0.key == current.key } }
        let previous = index.flatMap { ring.isEmpty ? nil : ring[($0 - 1 + ring.count) % ring.count].name }
        let next = index.flatMap { ring.isEmpty ? nil : ring[($0 + 1) % ring.count].name }
        host?.setChannelMode(true, previousName: previous, nextName: next)
    }

    /// When the panel is closed and no channel is playing, drop the lists from memory after a
    /// minute; reopening reads them back from disk.
    private func scheduleUnload() {
        unloadWork?.cancel()
        guard !isPanelVisible, !isWatchingChannel, ChannelStore.shared.isLoaded else { return }
        let work = DispatchWorkItem { [weak self] in
            // The lists are shared by every window: keep them while any window still uses them.
            let players = Self.all.allObjects
            guard let self, !players.contains(where: { $0.isPanelVisible || $0.isWatchingChannel }) else { return }
            for player in players {
                player.liveTV.ring = []
                player.channelPanel.clear()
            }
            ChannelStore.shared.unload()
            ChannelLogoLoader.shared.purgeMemory()
            self.host?.releaseFreeMemory()
        }
        unloadWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 60, execute: work)
    }

    // MARK: Number entry

    /// Typing a number tunes to that channel after a short pause, like a TV remote.
    func enterDigit(_ digit: String) -> Bool {
        guard !ChannelStore.shared.all.isEmpty else { return false }
        channelDigits.append(digit)
        if channelDigits.count > 5 {
            channelDigits = String(channelDigits.suffix(5))
        }
        show("Channel \(channelDigits)", symbol: "number", duration: 1.6)
        channelDigitWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let number = Int(self.channelDigits) ?? 0
            self.channelDigits = ""
            guard let channel = ChannelStore.shared.channel(number: number) else {
                self.show("No channel \(number)", symbol: "exclamationmark.triangle", duration: 1.5)
                return
            }
            self.liveTV.direction = 0
            if self.liveTV.ring.isEmpty || !self.liveTV.ring.contains(where: { $0.key == channel.key }) {
                self.liveTV.ring = ChannelStore.shared.all
                self.liveTV.ringTitle = "All"
            }
            self.tune(to: channel)
        }
        channelDigitWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3, execute: work)
        return true
    }

    // MARK: Results

    func channelDidStartLoading() {
        updateChannelControls()
    }

    func playbackDidLeaveChannels() {
        liveTV.direction = 0
        scheduleUnload()
        channelBanner.hide()
        channelPanel.playingKey = nil
    }

    func channelDidLoad() {
        guard let channel = liveTV.current, isWatchingChannel else { return }
        ChannelStore.shared.markWatched(channel)
        liveTV.skipped = 0
    }

    /// A channel failed. Picked directly: say so and stay. Reached by channel up/down: count
    /// down and move on, unless the user chooses to stay.
    func channelDidFail() {
        guard let channel = liveTV.current else { return }
        host?.showPlaybackError(
            "“\(channel.name)” isn't available right now. Free channels often go offline or are blocked in some countries. Try another with ⌘↑ / ⌘↓ or the Live TV panel (⇧⌘T)."
        )
        ChannelStore.shared.markUnavailable(channel)
        let number = ChannelStore.shared.number(of: channel)
        guard liveTV.direction != 0, liveTV.skipped < 25 else {
            channelBanner.show(
                channel, number: number, favourite: ChannelStore.shared.isFavourite(channel),
                detail: "Unavailable right now · free channels often go offline or are blocked in some countries", duration: 6)
            return
        }
        liveTV.skipped += 1
        countDownSkip(channel, number: number, seconds: 3)
    }

    private func countDownSkip(_ channel: Channel, number: Int?, seconds: Int) {
        channelBanner.showSkipping(channel, number: number, seconds: seconds)
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.liveTV.current?.key == channel.key else { return }
            if seconds > 1 {
                self.countDownSkip(channel, number: number, seconds: seconds - 1)
            } else {
                self.channelBanner.hide()
                self.stepChannel(self.liveTV.direction)
            }
        }
        channelSkipWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
    }

    private func cancelSkip(keepDirection: Bool = false) {
        guard channelSkipWork != nil else { return }
        channelSkipWork?.cancel()
        channelSkipWork = nil
        if !keepDirection {
            liveTV.direction = 0
            channelBanner.hide()
            if let channel = liveTV.current {
                show("Staying on \(channel.name)", symbol: "hand.raised", duration: 1.5)
            }
        }
    }
}

#if DEBUG
    extension LiveTVController {
        /// Test switches, read by debug builds only:
        /// LUMORA_TV_LIST=<link or path> adds a list (with LUMORA_BACKGROUND nothing is saved),
        /// LUMORA_TV_STEPS="2:panel,6:category:News,8:play:0,12:up,16:close" then drives Live TV.
        fileprivate func runDebugSteps() {
            let environment = ProcessInfo.processInfo.environment
            if let list = environment["LUMORA_TV_LIST"] {
                ChannelStore.shared.addSource(url: list.hasPrefix("http") ? URL(string: list)! : URL(fileURLWithPath: list), name: "Test")
            }
            for entry in (environment["LUMORA_TV_STEPS"] ?? "").split(separator: ",") {
                let parts = entry.split(separator: ":", maxSplits: 1).map(String.init)
                guard parts.count == 2, let delay = Double(parts[0]) else { continue }
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                    guard let self else { return }
                    var result = ""
                    switch parts[1] {
                    case "panel": self.setPanelVisible(true)
                    case "close": self.setPanelVisible(false)
                    case "all": self.channelPanel.debugSelectAllTab()
                    case "up": self.stepChannel(1)
                    case "down": self.stepChannel(-1)
                    default: result = self.channelPanel.debugStep(parts[1])
                    }
                    print(
                        "[tv] \(parts[1]) \(result) channels=\(ChannelStore.shared.all.count) watching=\(self.liveTV.current?.name ?? "-") playing=\(self.isWatchingChannel)"
                    )
                    fflush(stdout)
                }
            }
        }
    }
#endif
