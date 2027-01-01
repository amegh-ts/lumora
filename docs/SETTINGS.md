# Settings

Open with ⌘, (Lumora → Settings). Changes save automatically to
`~/Library/Application Support/Lumora/settings.json`. The OpenSubtitles API key is kept in the macOS Keychain instead.

## General

| Setting | Default | What it does |
|---|---|---|
| Resume where you left off | On | Continues a file from its last position |
| Clear History | | Forgets played items, positions and bookmarks. Your files aren't touched |
| Play next item automatically | On | Moves on through the playlist |
| Repeat | Off | Off, All items or Current item |
| Shuffle | Off | Plays the playlist in random order |
| Video size | Fit | Fit, Fill (crop edges) or Stretch |
| Resize window to the video | Every file | Every file, First file only or Never |
| Open videos with Lumora | | Makes Lumora the default player; macOS asks you to confirm |
| Check for updates automatically | On | Signed updates from GitHub Releases |

## Video

| Setting | Default | What it does |
|---|---|---|
| Brightness, Contrast, Saturation | Neutral | Apply at once to every open player |
| Renderer | Metal | Metal has HDR and better scaling. OpenGL is for compatibility. Applies to new windows |
| Hardware decoding | On | Lower CPU use and longer battery life |
| Starting quality | Auto | For online videos. Auto matches your display; or Best available, or 2160p to 360p |

## Audio

| Setting | Default | What it does |
|---|---|---|
| Default volume | 100% | For new player windows |
| Volume boost | Off | Allows up to 200%. Loud files may distort |
| Preferred languages | File default | Audio track to pick, for example `en, ja` |
| Equalizer | Flat | Ten bands from 31 Hz to 16 kHz, ±12 dB, with presets |

## Subtitles

| Setting | Default | What it does |
|---|---|---|
| Text size | 24 pt | 14 to 48 pt |
| Default delay | 0 s | For each new file. Z / X adjust only the current file |
| Font, Colour | System, white | Look of text subtitles |
| Background | Outline | Outline, Drop shadow or Dark box |
| Position | Bottom | Raises subtitles, up to 50% |
| Preferred languages | File default | Subtitle track to turn on, for example `en, es` |
| Download subtitles automatically | Off | Searches OpenSubtitles by file name when a file has no subtitles |
| Languages | `en` | Languages to search for |
| API key | Empty | Needed for OpenSubtitles; free from their website |

## Tools

| Setting | Default | What it does |
|---|---|---|
| yt-dlp location | `/opt/homebrew/bin/yt-dlp` | Plays links from YouTube and other sites |
| ffmpeg location | `/opt/homebrew/bin/ffmpeg` | Used by Convert Media |

Neither tool is included. Install them with `brew install yt-dlp ffmpeg`.

## Plugins

| Setting | What it does |
|---|---|
| Live TV | Installs or removes the TV panel for channel lists. Removing it keeps your lists and favourites |

More in [PLUGINS.md](PLUGINS.md). A plugin is updated with the app while "Check for updates automatically" is on.

## Advanced

Shortcuts to the screenshots, crash logs and data folders, licenses and source code; the crash report offer (on by
default); and Reset, which restores every setting but keeps your library, bookmarks and API key.
