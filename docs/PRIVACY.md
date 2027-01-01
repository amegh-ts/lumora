# Privacy

Lumora has no accounts, analytics or tracking. What you watch stays on your Mac.

## When Lumora uses the network

| When | Contacts | Sends |
|---|---|---|
| Update check (can be turned off in Settings › General) | GitHub | A normal web request |
| You play a link or stream | That site or server | What any player sends. Site links are resolved by yt-dlp on your Mac |
| You install the Live TV plugin, or Lumora updates it after an app update | GitHub | A normal web request |
| You add a Live TV list | The list's server, about once a day while you use Live TV | A normal web request |
| Live TV shows channel logos | The logo addresses in your list | A normal web request |
| You search for subtitles | OpenSubtitles | Your search text, languages and API key |
| Automatic subtitle download (off by default) | OpenSubtitles | The video's file name without its extension, languages and API key |
| You choose to report a crash | GitHub, in your browser | A report you can read and edit first |

As with any web request, these servers see your IP address.

## Crash reports

macOS writes crash reports itself. After a crash, Lumora can offer to open a GitHub issue filled in with the Lumora and
macOS versions, Mac model, crash reason, the crashed thread and recent player messages. It removes file names, paths,
titles and links first. **GitHub issues are public**, so read the text before you submit. Nothing is sent unless you
submit it. Turn the offer off in Settings › Advanced.

## What is stored on your Mac

In `~/Library/Application Support/Lumora`:

| Item | Contents |
|---|---|
| `settings.json` | Settings |
| `library.json` | What you played, resume points, bookmarks |
| `Channels/` | Your channel lists, favourites and recents, kept even if you remove the plugin. List links can contain your provider's login |
| `Plugins/` | The Live TV plugin, if installed |
| `Thumbnails/` | Timeline previews, removed after 14 days |
| `Subtitles/` | Downloaded subtitles |
| `Screenshots/` | Your screenshots |
| `Logs/` | Recent player errors |

Also:

- `~/Library/Caches/com.lumora.player`: compiled shaders and channel logos
- Preferences for `com.lumora.player`: window size, recently opened links and similar
- Login Keychain: your OpenSubtitles API key

These files are not encrypted by Lumora, apart from the key in the Keychain.

## Deleting it

- History, resume points and bookmarks: Settings › General › Clear History.
- Everything: quit Lumora and run the commands below. **This also deletes screenshots saved in that folder and can't be
  undone.** Clear the API key field in Settings › Subtitles first to remove it from the Keychain.

```bash
rm -r ~/Library/"Application Support"/Lumora
rm -r ~/Library/Caches/com.lumora.player
defaults delete com.lumora.player
```
