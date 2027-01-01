# Lumora: a free, open-source video player for Mac

Lumora is a fast, native macOS video player. It plays MKV, MP4, HEVC, AV1, HDR and almost any other video or audio file,
with full subtitle support and a clean interface that stays out of the way.

[**Download the latest version**](https://github.com/amegh-ts/lumora/releases/latest) ·
[Features](docs/FEATURES.md) · [Keyboard shortcuts](docs/KEYBOARD_SHORTCUTS.md) · [Documentation](docs/README.md)

![Lumora playing a video on a Mac, with its floating control bar](docs/images/player.jpg)

## Why Lumora

- **Plays almost anything.** MKV, MP4, MOV, WebM, AVI, H.264, HEVC (H.265), AV1, VP9, 10-bit and HDR, without converting.
- **Made for the Mac.** Written in Swift and AppKit, with hardware decoding and Metal rendering. No Electron.
- **Proper subtitles.** Styled ASS/SSA, SRT, VTT, PGS and VobSub, plus OpenSubtitles search.
- **Private.** No accounts, ads, analytics or tracking. [What it stores and sends](docs/PRIVACY.md).
- **Small.** About 41 MB installed. Extras such as Live TV are optional [plugins](docs/PLUGINS.md).
- **Free and open source,** under the MIT License.

## Install

You need a Mac with Apple Silicon (M1 or later) and macOS 27.

1. Download `Lumora-x.y.z.dmg` from [Releases](https://github.com/amegh-ts/lumora/releases/latest).
2. Open it and drag **Lumora** into **Applications**.
3. **First launch only:** Lumora isn't notarized by Apple yet, so macOS shows
   *"Apple could not verify 'Lumora' is free of malware"*. Click **Done**, then open
   **System Settings → Privacy & Security**, scroll down to the Lumora message and click **Open Anyway**.

After that Lumora opens normally and updates itself. Updates are signed and checked before they're installed.

## Features

- Picture in Picture, mini player, full screen, keep on top
- Timeline with chapter marks and thumbnail previews
- Continue Watching, library, bookmarks, playlists
- Speed 0.25× to 4×, A-B loop, frame stepping, screenshots
- Audio and subtitle track menus, delay, 10-band equalizer, volume boost
- Aspect ratio, crop, rotate, deinterlace, brightness, contrast and saturation
- HTTP, HLS and RTSP streams, and YouTube links with [yt-dlp](https://github.com/yt-dlp/yt-dlp) (`brew install yt-dlp`)
- Media keys, AirPods controls and Control Center

[All features](docs/FEATURES.md)

## Plugins

**Live TV** adds a channel panel for M3U lists that you choose, with favourites, search and channel numbers. Install it in
Settings → Plugins. It comes with no channels of its own. [How plugins work](docs/PLUGINS.md)

## Questions

**Can it play MKV files on a Mac?** Yes, directly, including several audio tracks, chapters and styled subtitles.

**Does it work on Intel Macs or older macOS?** Not now. It needs Apple Silicon and macOS 27.

**Is it free?** Yes. There is no paid version.

**What is it built on?** [mpv](https://mpv.io) and [FFmpeg](https://ffmpeg.org) for playback, with its own native Mac
interface.

**Something doesn't work.** See [Troubleshooting](docs/TROUBLESHOOTING.md) or
[report a bug](https://github.com/amegh-ts/lumora/issues/new/choose).

## Build from source

To try a code change:

```bash
brew install mpv
Scripts/fetch-sparkle.sh
swift build
LUMORA_RENDERER=opengl .build/debug/Lumora   # Metal needs the full build below
```

To build the complete app and DMG, see [docs/BUILDING.md](docs/BUILDING.md).

## Contributing

Bug reports and pull requests are welcome. Start with [CONTRIBUTING.md](CONTRIBUTING.md) and follow the
[code of conduct](CODE_OF_CONDUCT.md). Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## License

Lumora's own code is under the [MIT License](LICENSE). The bundled libraries keep their own licenses, listed in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

The screenshot shows *Sintel*, © Blender Foundation, [durian.blender.org](https://durian.blender.org),
[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/).
