# Architecture

Lumora is a Swift 6 AppKit app around libmpv. It is one SwiftPM executable with no SwiftUI. Sparkle is the only
Swift-side dependency; everything about playing media comes from libmpv and FFmpeg.

```text
AppDelegate
  ├─ MainMenu
  ├─ MainWindowController          one per player window
  │   ├─ PlaybackEngine            one libmpv instance
  │   ├─ PlaylistStore
  │   └─ PlayerViewController
  │       ├─ VideoView             Metal, or OpenGLVideoView as fallback
  │       ├─ ControlsOverlay, TimelineView, MiniControlsView
  │       ├─ PlaylistSidebar
  │       ├─ LumoraLiveTVPlayer    only with the Live TV plugin
  │       └─ PictureInPicture
  └─ Settings, Library, Subtitle Search, Converter, Media Info, Shortcuts windows

Shared by all windows: SettingsStore, LibraryStore, LiveTVPlugin, ThumbnailService, NowPlayingService, Updater
```

## Where things are

| Folder | Contents |
|---|---|
| `Sources/CMPV` | Module map that exposes libmpv's C headers to Swift |
| `Sources/LumoraApp/App` | App lifecycle, main menu, player window |
| `.../Features/Player` | Engine, video output, controls, Picture in Picture, Media Info |
| `.../Features/Plugins` | Installs, checks and loads the Live TV plugin |
| `.../Features/Playlist` | Playlist, sidebar, M3U/PLS and YouTube playlist import |
| `.../Features/Library` | Watch history, resume points, bookmarks |
| `.../Features/Subtitles`, `.../Features/Network` | Subtitle files, OpenSubtitles |
| `.../Features/Settings`, `.../Features/Converter`, `.../Features/Thumbnails`, `.../Features/Updates`, `.../Features/Help` | One feature each |
| `.../Support` | File locations, Keychain, crash reports, size-capped downloads, debug switches |
| `Sources/LumoraPluginAPI` | Objective-C header: the contract between app and plugin |
| `Sources/LumoraLiveTV` | The Live TV plugin: list parsing, storage, panel, banner, logos, tuning |
| `Resources` | `Info.plist`, entitlements |
| `Scripts` | Library builds, packaging, checks |

## Startup

1. `main.swift` creates the application and `AppDelegate`.
2. `AppDelegate` creates the data folders, installs crash handling, loads settings and library, builds the menu and
   opens a player window.
3. Sparkle starts if the app has an update feed. Builds run with `swift build` don't.
4. After 1.5 s Lumora offers to report a previous crash, or on first launch to become the default player.

## Opening media

Finder, drag and drop, menus and Open URL all go through `MainWindowController.open(_:)`:

- Subtitle files attach to the video that is playing, or to the one opened with them.
- YouTube playlist links are listed with yt-dlp, up to 500 videos.
- Web `.m3u`/`.m3u8` links are checked for being a channel list.
- Anything else is expanded in the background (folders, playlist files), added to `PlaylistStore` and played.

`PlaybackEngine.load` is the last gate: only absolute file paths and allowed network links reach mpv, because mpv would
treat other `proto://` strings as special protocols. Keep that check when you add a way to open media.

## Playback engine

`PlaybackEngine` owns the mpv handle. It sets options at creation, observes mpv properties and publishes them through
Combine for the UI.

Rules:

- **Never make a blocking libmpv call on the main thread.** mpv's macOS video output waits for the main thread itself,
  so a blocking call can deadlock. Set and read properties asynchronously through the engine.
- mpv's wakeup callback arrives on any thread. `EngineWakeup` turns many wakeups into one event drain on the main thread.
- `mpv_terminate_destroy` runs on a background queue. Quitting waits up to 3 s for it.
- mpv reads the video view by pointer, so the engine keeps that view alive until mpv is gone.
- The user's own mpv configuration and mpv's built-in scripts are off, apart from the yt-dlp hook.

## Video output

- **Metal (default):** mpv's `gpu-next` renders through Vulkan and MoltenVK into a layer inside `VideoView`. This needs
  the patch in `Scripts/patches`.
- **OpenGL:** mpv's render API draws into a `CAOpenGLLayer`. Chosen in Settings, or used automatically if Metal fails.
- **Picture in Picture:** mpv's Metal output can't move into the system's floating window. While PiP is open, mpv renders
  in software into pixel buffers for an `AVSampleBufferDisplayLayer`, then goes back to Metal.

When a window is hidden, the video output is released after a few seconds and audio keeps playing.

## Online video

mpv's yt-dlp hook resolves links from YouTube and other sites. Available resolutions appear as mpv editions, so
switching quality doesn't reload the video (`StreamQuality.swift`).

## Live TV

`ChannelStore` holds the lists the user added, favourites, recents and channel numbers. Lists are cached on disk and
refreshed once a day. It loads only when Live TV is used, so it costs nothing otherwise.
`LiveTVController` handles tuning, channel up/down and skipping dead channels.

Live TV is a separate library, `LumoraLiveTV.dylib`, which people install from Settings › Plugins:

- App and plugin talk only through the Objective-C protocols in `LumoraPluginAPI.h`, and share no Swift code at run
  time. Raise `LUMORA_PLUGIN_API_VERSION` when you change or remove something there; the app refuses other versions.
- Helpers both need are symlinked in `Sources/LumoraLiveTV/Shared`, so each side compiles its own copy.
- Each release carries the plugin and its signature, made with the app update key. `LiveTVPlugin` checks the signature
  after the download and again at every launch, before loading. It covers the version too: a download must match the app's
  version, and plugins older than `minimumVersion` never load.
- In the app, `PlayerViewController+LiveTV.swift` places the plugin's views and forwards menus and keys.

## Thumbnails

`ThumbnailService` uses a separate short-lived mpv instance to make timeline previews of local files. Only the latest
hover position is rendered. Images are kept in memory and on disk, and pruned after 14 days.

## Data

| What | Where |
|---|---|
| Settings | `settings.json` in `~/Library/Application Support/Lumora` |
| Library | `library.json`, up to 500 items |
| Live TV | `Channels/` |
| OpenSubtitles API key | login Keychain |
| Small UI state | UserDefaults |

The full list is in [PRIVACY.md](PRIVACY.md). Writes are debounced and atomic. A file that can't be read is set aside,
not overwritten, and fields that are missing or unknown fall back to defaults. When you add a setting, add it to
`Snapshot`, its decoder, `load`, `resetToDefaults` and `writeSettings` in `SettingsStore`.

## Threads

UI and stores are `@MainActor`. Heavy work (folder listing, thumbnails, library writes, conversion) runs in the
background. System callbacks from MediaPlayer and AVKit can arrive on other threads, so they read from locked or
immutable snapshots instead of main-actor state.

## Principles

- Stay small. Load features when they are first used, and prefer Apple frameworks to new dependencies.
- Treat files, playlists, channel lists and links as untrusted. Limit download sizes with `CappedDownload`.
- Never link GPL or nonfree code.
