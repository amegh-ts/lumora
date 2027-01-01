# Plugins

Plugins add features that not everyone needs, so the app stays small. There is one today: **Live TV**.

![Settings, Plugins: Live TV with an Install button](images/plugins.jpg)

## Installing Live TV

1. Open Lumora → Settings (⌘,) → **Plugins**.
2. Click **Install**. It works right away, without a restart.
3. Click the **Live TV** button on the start screen, or press ⇧⌘T.
4. Add a channel list: a link from your TV provider, an M3U file, or a public list from the iptv-org project.

Lumora has no channels of its own. It plays the lists you add, and you are responsible for having the right to watch them.

To uninstall, click **Remove** in the same place. Your channel lists and favourites are kept.

Needs Lumora 0.16 or later and an internet connection.

## Where things are

| What | Where |
|---|---|
| Plugin and its signature | `~/Library/Application Support/Lumora/Plugins` |
| Channel lists and favourites | `~/Library/Application Support/Lumora/Channels` |
| Download source | The `LumoraLiveTV` files on each [release](https://github.com/amegh-ts/lumora/releases) |

There's no need to download the files yourself; Lumora does it when you click Install.

## Updates and safety

When Lumora updates, it fetches the matching plugin too, if "Check for updates automatically" is on.

Plugins run inside Lumora, so it loads only plugins signed with Lumora's own key. The signature is checked after the
download and at every launch. A changed, unknown or outdated file is refused.

## For developers

All plugins are in the [`Plugins`](../Plugins) folder, one folder each. Its [README](../Plugins/README.md) explains how to add one.

Plugins from other people can't be loaded by the released app. To add to Live TV, or suggest a new plugin, open an issue
or a pull request.

- Code: `Plugins/LiveTV`. The contract with the app: `Plugins/API/include/LumoraPluginAPI.h`.
- Try a local build:

  ```bash
  swift build
  LUMORA_PLUGIN=$PWD/.build/debug/libLumoraLiveTV.dylib .build/debug/Lumora
  ```

- How it fits together: [ARCHITECTURE.md](ARCHITECTURE.md#live-tv). Packaging: [BUILDING.md](BUILDING.md#live-tv-plugin).
