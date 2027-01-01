# Troubleshooting

## Using Lumora

### "Apple could not verify 'Lumora' is free of malware"

Lumora isn't notarized yet. Click **Done**, then System Settings → Privacy & Security → **Open Anyway**. Only do this for
a copy from the [Releases page](https://github.com/amegh-ts/lumora/releases).

### A YouTube or website link doesn't play

Install yt-dlp with `brew install yt-dlp` and check that Settings › Tools says **Found**. If it used to work, run
`brew upgrade yt-dlp`: sites change often and old versions stop working.

### "Couldn't play …"

| Message | Try |
|---|---|
| The format isn't recognized or the file is damaged | Play it in another app to see whether the file is broken |
| The file is missing, unreadable or damaged | Check that its drive is connected and that you can open the file |
| The stream couldn't be opened | Check the link and your connection |
| This kind of link isn't supported | Use a normal web or stream address, such as https:// or rtsp:// |
| No audio output device is available | Pick another device in the Audio menu |

If the file plays elsewhere, please [report it](https://github.com/amegh-ts/lumora/issues/new/choose).

### Black picture, wrong colours or stutter

1. Settings › Video › Renderer: choose OpenGL, then open a new window.
2. Turn off Hardware decoding and reopen the file.

Mention which of these helped when you report it, with the details from Media Info (⌘I).

### Picture in Picture is greyed out

It needs the Metal renderer and a video with a picture.

### Live TV is missing

It's a separate plugin since version 0.16. Install it in Settings › Plugins; your channel lists and favourites are kept.

### Live TV won't install

"Couldn't be downloaded" usually means no connection to GitHub. "Couldn't be verified" means the file wasn't the one
Lumora published, so it was refused; try again on another network.

### A Live TV channel is unavailable

Free channels often go offline or are blocked in some countries. Lumora only plays the lists you add and can't fix a
channel.

### Subtitle search fails

Check the API key in Settings › Subtitles. "Limiting requests" means waiting a minute.

### Convert Media says ffmpeg wasn't found

Install it with `brew install ffmpeg` or set its location in Settings › Tools.

## Building Lumora

### `swift build` can't find `mpv/client.h` or `-lmpv`

Run `brew install mpv`, or `Scripts/build-deps.sh` for the LGPL build.

### Sparkle is missing

Run `Scripts/fetch-sparkle.sh`.

### `Updates aren't available in this build`

Expected with `swift build`. Only packaged apps have an update feed.

### `external macro implementation type 'SwiftUIMacros.StateMacro' could not be found`

The Command Line Tools don't include SwiftUI's macros. Lumora uses AppKit only, so don't add SwiftUI views.

### Linker warnings about search paths in `/Library/Developer/CommandLineTools`

Harmless. The build still succeeds.

### `No such filter` from mpv

The LGPL FFmpeg contains only the filters Lumora uses. Add the new one to `FFMPEG_FILTERS` in `Scripts/build-deps.sh`.

### PR check: "swift-format found issues"

Run `swift format format -i -r Sources Plugins Tests Package.swift`.
