# Lumora plugins

Every Lumora plugin lives here, one folder each. Plugins are optional: the app doesn't include them, and downloads one
only when somebody clicks **Install** in Settings → Plugins.

| Plugin | Folder | What it adds |
|---|---|---|
| Live TV | [`LiveTV`](LiveTV) | A channel panel for M3U lists you choose, with favourites, search and channel numbers |

[`API`](API) isn't a plugin. It's the contract between the app and its plugins.

Using plugins: [docs/PLUGINS.md](../docs/PLUGINS.md).

## From here to the user

1. The code is in this folder.
2. Each Lumora release builds and signs every plugin and attaches the files to the
   [release](https://github.com/amegh-ts/lumora/releases), named `Lumora<Folder>.dylib` and `.sig`.
3. Lumora downloads the one the user picked, checks the signature and loads it.

Built files are never committed here.

## Adding a plugin

Open an issue first, so we can agree that it fits. Then:

1. Create `Plugins/<Name>` with the code. Use only system frameworks.
2. Add a dynamic library product and a target named `Lumora<Name>` to `Package.swift`, like `LumoraLiveTV`.
3. Add what it needs from the app to `API/include/LumoraPluginAPI.h`. Live TV is the only plugin so far, so that header
   and the app's loader (`Sources/LumoraApp/Features/Plugins`) are written for it and need extending for a second one.
4. Add a row to the table above and a section in `docs/PLUGINS.md`.

`Scripts/make-plugins.sh` and the release workflow pick up the new folder by themselves. Only plugins that are merged here
and signed with Lumora's key can be installed.
