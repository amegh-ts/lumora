#!/usr/bin/env bash
# Builds the Live TV plugin: dist/LumoraLiveTV.dylib and its signature, LumoraLiveTV.dylib.sig.
# Both go on the GitHub release; the app downloads them and refuses a file whose signature is wrong.
#
# Environment:
#   SIGN_IDENTITY     codesign identity, the same as for the app. Default "-" (ad-hoc).
#   SPARKLE_KEY_FILE  private key file (CI). Default: the login Keychain, account "lumora".
#   SKIP_SIGNATURE=1  build only, without the .sig file (no key needed).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
OUT="$ROOT/dist/LumoraLiveTV.dylib"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

swift build -c release --arch arm64 --product LumoraLiveTV
mkdir -p "$ROOT/dist"
rm -f "$OUT" "$OUT.sig"
cp "$(swift build -c release --arch arm64 --show-bin-path)/libLumoraLiveTV.dylib" "$OUT"
strip -x "$OUT"

if otool -L "$OUT" | tail -n +2 | grep -vE '^\s+(/usr/lib/|/System/|@rpath/libLumoraLiveTV)'; then
    echo "error: the plugin may only use system libraries" >&2
    exit 1
fi

SIGN_FLAGS=(--force --sign "$SIGN_IDENTITY")
if [[ "$SIGN_IDENTITY" != "-" ]]; then
    SIGN_FLAGS+=(--options runtime --timestamp)
else
    SIGN_FLAGS+=(--timestamp=none)
fi
codesign "${SIGN_FLAGS[@]}" "$OUT"

# Last step: the signature covers the plugin's name, version and exact bytes, so an older plugin can't
# replace a newer one. The .sig file is the version and the signature, one per line.
if [[ "${SKIP_SIGNATURE:-}" != "1" ]]; then
    KEY_ARGS=(--account lumora)
    if [[ -n "${SPARKLE_KEY_FILE:-}" ]]; then
        KEY_ARGS=(--ed-key-file "$SPARKLE_KEY_FILE")
    fi
    VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$ROOT/Resources/Info.plist")"
    PAYLOAD="$(mktemp)"
    trap 'rm -f "$PAYLOAD"' EXIT
    { printf 'LumoraLiveTV %s\n' "$VERSION"; cat "$OUT"; } > "$PAYLOAD"
    SIGNATURE="$("$ROOT/.build/deps/sparkle/bin/sign_update" "${KEY_ARGS[@]}" -p "$PAYLOAD")"
    [[ -n "$SIGNATURE" ]] && printf '%s\n%s\n' "$VERSION" "$SIGNATURE" > "$OUT.sig" || { echo "error: the plugin could not be signed" >&2; exit 1; }
fi
printf 'Plugin: %s (%s)\n' "$OUT" "$(du -h "$OUT" | cut -f1)"
