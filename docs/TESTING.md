# Testing and debugging

Three things check a change: unit tests, a playback test and the PR check. GitHub runs the PR
check with the unit tests on every pull request. Its machines can't draw video, so run the playback test yourself.

## Unit tests

```bash
swift test
```

They are in `Tests/LumoraTests` and use Swift Testing, so no Xcode is needed. They cover playlists and shuffle, playlist
and channel list files, which links may reach the player, stream quality, subtitle names, damaged library data, crash
report privacy and plugin signatures. Tests must not use the shared stores (`LibraryStore.shared` and so on), which read
your real data.

A known bug is recorded with `withKnownIssue`. When you fix it, the test tells you to remove that wrapper.

## Playback test

```bash
Scripts/test-playback.sh          # or: Scripts/test-playback.sh opengl
```

Makes short videos with ffmpeg (H.264, 10-bit HEVC with several tracks, AV1, VP9, MPEG-4, FLAC and two damaged files)
and plays each one in the debug app, in the background and with an empty profile. It checks that files open, have the right
size and tracks, and move forward, and that damaged files don't crash the app. It can't judge picture quality.

With Homebrew's mpv, use `opengl`: Metal needs the patched mpv from `Scripts/build-deps.sh`.

## PR check

```bash
Scripts/pr-check.sh origin/develop
```

It lints formatting, validates property lists and scripts, checks release metadata, compiles a debug build and runs the unit tests. CI runs
the same script.

## Trying a change

```bash
swift build
.build/debug/Lumora
```

Debug builds use the same settings and library as an installed Lumora.

Try what your change touches, and for player changes at least:

- a local file with several audio and subtitle tracks
- seeking, pausing, full screen, mini player
- closing the window while playing, then quitting
- both renderers (`LUMORA_RENDERER=opengl` starts with OpenGL)
- a web stream, if you touched loading or buffering

## Debug switches

Environment variables, read by debug builds only:

| Variable | Effect |
|---|---|
| `LUMORA_OPEN=<path or http link>` | Open this at launch |
| `LUMORA_MUTE=1` | Start muted (with `LUMORA_OPEN`) |
| `LUMORA_BACKGROUND=1` | Never come to the front, and don't write the library |
| `LUMORA_RENDERER=metal\|opengl` | Choose the renderer |
| `LUMORA_MPV_LOG=1` | Print mpv's messages |
| `LUMORA_MPV_OPTS="name=value;name=value"` | Override mpv options |
| `LUMORA_TIMELINE=1` | Print timestamped stream events |
| `LUMORA_SKIPS="8:10,12:-10"` | Skip +10 s at 8 s, then −10 s at 12 s |
| `LUMORA_QUALITY="15:720"` | Switch the stream to 720p at 15 s |
| `LUMORA_PLUGIN=<path>` | Load a local build of the Live TV plugin: `.build/debug/libLumoraLiveTV.dylib` |
| `LUMORA_TV_LIST=<link or path>` | Add a channel list (with the plugin) |
| `LUMORA_TV_STEPS="2:panel,5:play:0,9:up"` | Drive Live TV at these times |
| `LUMORA_KEEP_CONTROLS=1` | Keep the control bar visible |
| `LUMORA_SNAPSHOT_DIR=<folder>` | Save window pictures, then quit |
| `LUMORA_SNAPSHOT_STEPS="2,5"` | When to take them, in seconds |
| `LUMORA_SETTINGS_SHOTS=<folder>` | Save a picture of the Settings panes |
| `LUMORA_CRASH_REPORT=<file.ips>` | Print the cleaned-up report made from a macOS crash file |

Example:

```bash
LUMORA_BACKGROUND=1 LUMORA_MUTE=1 LUMORA_OPEN=~/Movies/test.mkv \
LUMORA_SNAPSHOT_DIR=/tmp/shots LUMORA_SNAPSHOT_STEPS=2,5 .build/debug/Lumora
```

More switches for single features are described in comments in `Sources/LumoraApp/Support/DebugHarness.swift`.
