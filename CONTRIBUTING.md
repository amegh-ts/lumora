# Contributing to Lumora

Bug reports, fixes and small improvements are welcome.

## Before you start

- **Bugs:** open an issue with steps to reproduce, or send a fix directly.
- **Features and UI changes:** open an issue first and wait for a yes. Lumora stays small and minimal, so many
  features are turned down, even good ones.
- **Security problems:** don't open an issue. Follow [SECURITY.md](SECURITY.md).

What won't be accepted:

- More built-in channel lists, or any IPTV services, provider logins or TV guides. Live TV is an optional plugin and only
  plays what the user adds.
- Features that noticeably grow the app's size or idle memory.
- GPL or nonfree code or libraries. The bundled FFmpeg and libmpv must stay LGPL builds.

## Set up

You need an Apple Silicon Mac on macOS 27 with the Swift 6 command line tools.

```bash
brew install mpv            # enough for development; never shipped
Scripts/fetch-sparkle.sh
swift build
LUMORA_RENDERER=opengl .build/debug/Lumora
```

OpenGL is needed here because Homebrew's mpv can't draw with Metal inside Lumora's window. To work on the Metal
renderer, run `Scripts/build-deps.sh` once; after that, leave `LUMORA_RENDERER` out.

Full LGPL build and packaging: [docs/BUILDING.md](docs/BUILDING.md).
Code layout and rules: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
Plugins, and adding one: [Plugins/README.md](Plugins/README.md).
Testing and debug switches: [docs/TESTING.md](docs/TESTING.md).

Lumora uses AppKit only; SwiftUI views don't build with the command line tools.

## Send a change

1. Fork the repository and create a branch from `develop`.
2. Keep the pull request to one topic, update the docs if behavior
   changes, and add a test for logic you add or fix.
3. Format and check:

   ```bash
   swift format format -i -r Sources Plugins Tests Package.swift
   Scripts/pr-check.sh origin/develop   # includes the unit tests
   Scripts/test-playback.sh opengl      # for player changes; needs ffmpeg
   ```

4. Open the pull request against **`develop`**, not `main`. For UI changes, add before and after screenshots.

Don't change the version, build number or `release-notes/`; the maintainer does that when releasing.

The PR check has to pass before a merge. On pull requests from forks it starts only after the maintainer approves
the run. The maintainer reviews and merges; `main` only receives releases from `develop`.

## License

Lumora is under the [MIT License](LICENSE). By contributing, you agree that your contribution is licensed under it
and that you have the right to submit it.
