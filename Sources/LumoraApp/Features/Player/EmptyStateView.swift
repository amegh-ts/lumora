import AppKit

@MainActor
final class EmptyStateView: NSView {
    var onOpenFile: (() -> Void)?
    var onOpenURL: (() -> Void)?
    var onOpenRecent: ((URL) -> Void)?
    var onLiveTV: (() -> Void)?
    var onContinueChannel: (() -> Void)?
    private let continueChannelButton = NSButton(title: "", target: nil, action: nil)

    private let iconView = NSImageView()
    private let titleLabel = HUD.label(size: 22, weight: .semibold)
    private let subtitleLabel = HUD.label(size: 13, color: HUD.secondaryText)
    private let errorLabel = HUD.label(size: 12.5, weight: .medium, color: NSColor.systemRed.blended(withFraction: 0.35, of: .white) ?? .systemRed)
    private let recentStack = NSStackView()
    private let recentHeader = HUD.label(size: 11, weight: .semibold, color: HUD.secondaryText)
    private let errorCard = NSView()
    private let hintLabel = HUD.label(size: 11, color: HUD.secondaryText.withAlphaComponent(0.8))
    private var isDropTarget = false {
        didSet { needsDisplay = true }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        build()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func build() {
        translatesAutoresizingMaskIntoConstraints = false
        appearance = NSAppearance(named: .darkAqua)

        iconView.image = HUD.symbol("play.rectangle.on.rectangle", size: 44, weight: .light)
        iconView.contentTintColor = HUD.secondaryText
        iconView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.stringValue = "Drop a video here"
        titleLabel.alignment = .center
        subtitleLabel.stringValue = "Lumora plays almost any video or audio file, folder or stream."
        subtitleLabel.alignment = .center
        errorLabel.alignment = .center
        errorLabel.maximumNumberOfLines = 4
        errorLabel.lineBreakMode = .byWordWrapping
        errorLabel.preferredMaxLayoutWidth = 440
        errorLabel.isHidden = true
        // Errors sit in a soft red card instead of loose red text.
        errorCard.wantsLayer = true
        errorCard.layer?.cornerRadius = 12
        errorCard.layer?.backgroundColor = NSColor.systemRed.withAlphaComponent(0.14).cgColor
        errorCard.layer?.borderColor = NSColor.systemRed.withAlphaComponent(0.35).cgColor
        errorCard.layer?.borderWidth = 1
        errorLabel.translatesAutoresizingMaskIntoConstraints = false
        errorCard.addSubview(errorLabel)
        NSLayoutConstraint.activate([
            errorLabel.leadingAnchor.constraint(equalTo: errorCard.leadingAnchor, constant: 16),
            errorLabel.trailingAnchor.constraint(equalTo: errorCard.trailingAnchor, constant: -16),
            errorLabel.topAnchor.constraint(equalTo: errorCard.topAnchor, constant: 10),
            errorLabel.bottomAnchor.constraint(equalTo: errorCard.bottomAnchor, constant: -10)
        ])
        errorCard.isHidden = true

        let openButton = NSButton(title: "Open File…", target: self, action: #selector(openFile))
        openButton.bezelStyle = .rounded
        openButton.controlSize = .large
        openButton.keyEquivalent = "\r"
        let urlButton = NSButton(title: "Open URL…", target: self, action: #selector(openURL))
        urlButton.bezelStyle = .rounded
        urlButton.controlSize = .large
        let tvButton = NSButton(title: "Live TV", target: self, action: #selector(liveTV))
        tvButton.bezelStyle = .rounded
        tvButton.controlSize = .large
        tvButton.image = NSImage(systemSymbolName: "tv", accessibilityDescription: nil)
        tvButton.imagePosition = .imageLeading
        continueChannelButton.bezelStyle = .inline
        continueChannelButton.image = NSImage(systemSymbolName: "tv", accessibilityDescription: "Live TV")
        continueChannelButton.imagePosition = .imageLeading
        continueChannelButton.target = self
        continueChannelButton.action = #selector(continueChannel)
        continueChannelButton.isHidden = true
        let buttons = NSStackView(views: [openButton, urlButton, tvButton])
        hintLabel.stringValue = "⌘O Open   ·   ⌘U Link   ·   ⇧⌘T Live TV   ·   ⌘/ Shortcuts"
        hintLabel.alignment = .center
        buttons.spacing = 10

        recentHeader.stringValue = "CONTINUE WATCHING"
        recentStack.orientation = .vertical
        recentStack.alignment = .leading
        recentStack.spacing = 2

        let stack = NSStackView(views: [iconView, titleLabel, subtitleLabel, errorCard, buttons, hintLabel, continueChannelButton, recentHeader, recentStack])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 10
        stack.setCustomSpacing(18, after: iconView)
        stack.setCustomSpacing(20, after: errorCard)
        stack.setCustomSpacing(8, after: buttons)
        stack.setCustomSpacing(26, after: hintLabel)
        stack.setCustomSpacing(6, after: recentHeader)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        // Margins give way when the window is smaller than the text (e.g. the mini player,
        // where this view is hidden) instead of setting the window's minimum width.
        let leading = stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 24)
        let trailing = stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -24)
        leading.priority = NSLayoutConstraint.Priority(450)
        trailing.priority = NSLayoutConstraint.Priority(450)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -10),
            leading,
            trailing,
            errorCard.widthAnchor.constraint(lessThanOrEqualToConstant: 480)
        ])
    }

    func setError(_ message: String?) {
        errorLabel.stringValue = message ?? ""
        errorLabel.isHidden = message == nil
        errorCard.isHidden = message == nil
    }

    /// "Continue watching <channel>" under the buttons, when a channel was watched before.
    func setLastChannel(_ name: String?) {
        continueChannelButton.isHidden = name == nil
        continueChannelButton.title = name.map { "Back to \($0)" } ?? ""
    }

    @objc private func liveTV() {
        onLiveTV?()
    }

    @objc private func continueChannel() {
        onContinueChannel?()
    }

    func setDropTarget(_ active: Bool) {
        isDropTarget = active
    }

    /// Unfinished items to continue, with the time left and a progress bar.
    func setRecent(_ records: [LibraryRecord]) {
        recentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let items = records.prefix(4)
        recentHeader.isHidden = items.isEmpty
        recentStack.isHidden = items.isEmpty
        for record in items {
            let progress = record.duration > 0 ? min(max(record.resumeTime / record.duration, 0), 1) : 0
            let button = RecentRowButton(
                title: FriendlyTitle.make(record.title),
                fullTitle: record.title,
                detail: "\(Self.timeLeft(record.duration - record.resumeTime)) left",
                progress: progress
            )
            let url = record.url
            button.onClick = { [weak self] in self?.onOpenRecent?(url) }
            recentStack.addArrangedSubview(button)
        }
    }

    /// "1 h 41 min", "41 min", "1 min".
    private static func timeLeft(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        if minutes < 60 { return "\(minutes) min" }
        let rest = minutes % 60
        return rest == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(rest) min"
    }

    override func draw(_ dirtyRect: NSRect) {
        guard isDropTarget else { return }
        let rect = bounds.insetBy(dx: 18, dy: 18)
        let path = NSBezierPath(roundedRect: rect, xRadius: 18, yRadius: 18)
        path.lineWidth = 2
        path.setLineDash([8, 6], count: 2, phase: 0)
        HUD.accent.withAlphaComponent(0.9).setStroke()
        path.stroke()
        HUD.accent.withAlphaComponent(0.08).setFill()
        path.fill()
    }

    @objc private func openFile() {
        onOpenFile?()
    }

    @objc private func openURL() {
        onOpenURL?()
    }
}

@MainActor
private final class RecentRowButton: NSView {
    var onClick: (() -> Void)?
    private var trackingArea: NSTrackingArea?

    init(title: String, fullTitle: String, detail: String, progress: Double) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 8
        toolTip = fullTitle
        let icon = NSImageView(image: HUD.symbol("play.circle", size: 15) ?? NSImage())
        icon.contentTintColor = HUD.secondaryText
        // The icon keeps its size; a long title truncates instead of pushing it out.
        icon.setContentCompressionResistancePriority(.required, for: .horizontal)
        icon.setContentHuggingPriority(.required, for: .horizontal)
        let titleLabel = HUD.label(size: 13, weight: .medium)
        titleLabel.stringValue = title
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        // The title takes the free width, so every row's detail lines up on the right.
        titleLabel.setContentHuggingPriority(.init(1), for: .horizontal)
        let detailLabel = HUD.label(size: 11.5, color: HUD.secondaryText)
        detailLabel.stringValue = detail
        detailLabel.alignment = .right
        detailLabel.setContentHuggingPriority(.required, for: .horizontal)
        detailLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        let stack = NSStackView(views: [icon, titleLabel, detailLabel])
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 7),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -9),
            widthAnchor.constraint(equalToConstant: 420)
        ])
        // A thin progress line under the title for unfinished items.
        if progress > 0 {
            let track = NSView()
            track.wantsLayer = true
            track.layer?.cornerRadius = 1
            track.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.12).cgColor
            let fill = NSView()
            fill.wantsLayer = true
            fill.layer?.cornerRadius = 1
            fill.layer?.backgroundColor = HUD.accent.cgColor
            track.translatesAutoresizingMaskIntoConstraints = false
            fill.translatesAutoresizingMaskIntoConstraints = false
            addSubview(track)
            track.addSubview(fill)
            NSLayoutConstraint.activate([
                track.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
                track.trailingAnchor.constraint(equalTo: detailLabel.trailingAnchor),
                track.topAnchor.constraint(equalTo: stack.bottomAnchor, constant: 3),
                track.heightAnchor.constraint(equalToConstant: 2),
                fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
                fill.topAnchor.constraint(equalTo: track.topAnchor),
                fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
                fill.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: progress)
            ])
        }
        setAccessibilityRole(.button)
        setAccessibilityLabel("Resume \(title), \(detail)")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var mouseDownCanMoveWindow: Bool { false }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(rect: bounds, options: [.activeAlways, .mouseEnteredAndExited, .inVisibleRect], owner: self)
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        layer?.backgroundColor = NSColor.white.withAlphaComponent(0.08).cgColor
    }

    override func mouseExited(with event: NSEvent) {
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    override func mouseDown(with event: NSEvent) {}

    override var acceptsFirstResponder: Bool { true }

    override func accessibilityPerformPress() -> Bool {
        onClick?()
        return true
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 36 || event.keyCode == 49 {
            onClick?()
        } else {
            super.keyDown(with: event)
        }
    }

    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) {
            onClick?()
        }
    }
}

/// A readable name from a release-style file name, for the Recent list only:
/// "@CiNEWOD_Thilakkam_2003_Malayalam_JC_WEB-DL_x265_HEVC" becomes "Thilakkam (2003)".
/// Names that don't look like that are returned unchanged.
enum FriendlyTitle {
    private static let tags: Set<String> = [
        "480p", "576p", "720p", "1080p", "1080i", "2160p", "4k", "uhd", "hdr", "hdr10", "dv", "sdr",
        "x264", "x265", "h264", "h265", "hevc", "avc", "av1", "vp9", "10bit", "8bit",
        "web", "webrip", "web-dl", "webdl", "bluray", "blu-ray", "brrip", "bdrip", "dvdrip", "hdrip", "hdtv", "remux",
        "aac", "ac3", "eac3", "dts", "ddp", "dd", "atmos", "mp3", "opus", "esub", "esubs", "hc", "proper", "repack",
        "mkv", "mp4", "avi", "mov", "webm", "m4v"
    ]

    static func make(_ name: String) -> String {
        // A link saved before its real title was known.
        if let url = URL(string: name), let host = url.host?.lowercased(), url.scheme?.hasPrefix("http") == true {
            if host.hasSuffix("youtube.com") || host == "youtu.be" { return "YouTube video" }
            return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        }
        var words =
            name
            .replacingOccurrences(of: "[_.]+", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\[[^\\]]*\\]", with: " ", options: .regularExpression)
            .split(separator: " ")
            .map(String.init)
        // Uploader tags: "@Group" at the start.
        while let first = words.first, first.hasPrefix("@") { words.removeFirst() }
        guard !words.isEmpty else { return name }
        // Everything from the first quality or source tag on is dropped.
        let end = words.indices.dropFirst().first { tags.contains(words[$0].lowercased()) } ?? words.endIndex
        // "Title 2003 Malayalam ..." or "Title (2003) ...": keep the title and the last year before the
        // tags ("Blade Runner 2049 2017" stays "Blade Runner 2049 (2017)").
        if let index = words[..<end].indices.dropFirst().last(where: { isYear(words[$0]) }) {
            let year = words[index].trimmingCharacters(in: CharacterSet(charactersIn: "()"))
            return words[..<index].joined(separator: " ") + " (\(year))"
        }
        return words[..<end].joined(separator: " ")
    }

    private static func isYear(_ word: String) -> Bool {
        let digits = word.trimmingCharacters(in: CharacterSet(charactersIn: "()"))
        guard digits.count == 4, let value = Int(digits) else { return false }
        return (1920...2100).contains(value)
    }
}
