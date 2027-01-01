import AppKit
import LumoraPluginAPI

/// The player's side of the Live TV plugin: places its views, forwards menus and keys, and gives
/// it the few player functions it needs. Without the plugin nothing here shows or runs.
extension PlayerViewController: LumoraPlayerHost {
    var isWatchingChannel: Bool { engine.currentItem?.kind == .channel }
    var isChannelPanelVisible: Bool { liveTV?.isPanelVisible ?? false }

    // MARK: Attaching

    func installLiveTV() {
        attachLiveTV()
        liveTVObserver = NotificationCenter.default.addObserver(forName: .lumoraLiveTVChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.attachLiveTV() }
        }
    }

    /// Matches this window to whether the plugin is installed.
    private func attachLiveTV() {
        let plugin = LiveTVPlugin.shared.plugin
        if let plugin, liveTV == nil {
            let player = plugin.makePlayer(for: self)
            liveTV = player
            place(panel: player.panelView, banner: player.bannerView)
        } else if plugin == nil, liveTV != nil {
            if isWatchingChannel { engine.stop() }
            detachLiveTV()
        }
        controls.liveTVAvailable = liveTV != nil
        emptyState.setLiveTV(available: liveTV != nil)
    }

    private func detachLiveTV() {
        guard let liveTV else { return }
        liveTV.tearDown()
        controlsLeadingForPanel = nil
        bannerLeadingForPanel = nil
        liveTV.panelView.removeFromSuperview()
        liveTV.bannerView.removeFromSuperview()
        self.liveTV = nil
        controls.setChannelMode(false)
        controls.setChannelsButtonActive(false)
    }

    func removeLiveTV() {
        if let liveTVObserver {
            NotificationCenter.default.removeObserver(liveTVObserver)
        }
        liveTVObserver = nil
        detachLiveTV()
    }

    private func place(panel: NSView, banner: NSView) {
        for view in [panel, banner] {
            view.translatesAutoresizingMaskIntoConstraints = false
            rootView.addSubview(view, positioned: .below, relativeTo: toast)
        }
        controlsLeadingForPanel = controls.leadingAnchor.constraint(greaterThanOrEqualTo: panel.trailingAnchor, constant: 12)
        bannerLeadingForPanel = banner.leadingAnchor.constraint(equalTo: panel.trailingAnchor, constant: 14)
        let bannerLeading = banner.leadingAnchor.constraint(equalTo: rootView.leadingAnchor, constant: 18)
        bannerLeading.priority = .defaultHigh
        let panelBottom = panel.bottomAnchor.constraint(equalTo: rootView.bottomAnchor, constant: -10)
        panelBottom.priority = NSLayoutConstraint.Priority(450)
        NSLayoutConstraint.activate([
            panel.leadingAnchor.constraint(equalTo: rootView.leadingAnchor, constant: 10),
            panel.topAnchor.constraint(equalTo: rootView.topAnchor, constant: 40),
            panelBottom,
            panel.widthAnchor.constraint(equalToConstant: 360),
            bannerLeading,
            banner.bottomAnchor.constraint(equalTo: controls.topAnchor, constant: -12),
            banner.trailingAnchor.constraint(lessThanOrEqualTo: rootView.trailingAnchor, constant: -18)
        ])
    }

    // MARK: Commands

    @objc func toggleChannelPanel(_ sender: Any?) {
        setChannelPanel(visible: !isChannelPanelVisible)
    }

    func setChannelPanel(visible: Bool) {
        liveTV?.setPanelVisible(visible)
    }

    @objc func channelUp(_ sender: Any?) { liveTV?.stepChannel(1) }
    @objc func channelDown(_ sender: Any?) { liveTV?.stepChannel(-1) }
    @objc func previousChannel(_ sender: Any?) { liveTV?.goToPreviousChannel() }
    @objc func toggleCurrentFavourite(_ sender: Any?) { liveTV?.toggleFavourite() }
    @objc func showChannelInfo(_ sender: Any?) { liveTV?.showChannelInfo() }

    // MARK: LumoraPlayerHost

    var isPlayingChannel: Bool { isWatchingChannel }
    var playerWindow: NSWindow? { view.window }

    /// Plays a channel without touching the playlist of files.
    func playChannel(_ url: URL, title: String, userAgent: String?, referrer: String?) {
        saveProgress(force: true)
        engine.load(PlaybackItem(url: url, title: title, kind: .channel, userAgent: userAgent, referrer: referrer))
    }

    func showMessage(_ text: String, symbol: String, duration: TimeInterval) {
        osd.show(text, symbol: symbol, duration: duration)
    }

    func showPlaybackError(_ text: String) {
        emptyState.setError(text)
    }

    func setChannelMode(_ on: Bool, previousName previous: String?, nextName next: String?) {
        controls.setChannelMode(on, previousName: previous, nextName: next)
    }

    func channelPanelDidChange(_ visible: Bool) {
        controlsLeadingForPanel?.isActive = visible
        // The banner moves beside the panel instead of covering it.
        bannerLeadingForPanel?.isActive = visible
        controls.setChannelsButtonActive(visible)
        if !visible {
            view.window?.makeFirstResponder(view)
        }
    }

    func leaveMiniPlayer() {
        leaveMiniPlayerIfNeeded()
    }

    func releaseFreeMemory() {
        PlaybackEngine.releaseFreeMemory(after: 0.5)
    }
}
