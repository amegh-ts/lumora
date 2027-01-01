#!/usr/bin/env bash
# Builds every plugin in Plugins/: dist/Lumora<Name>.dylib and its signature, Lumora<Name>.dylib.sig.
# <Name> is the folder name, and Package.swift needs a dynamic library product called Lumora<Name>.
# All of them go on the GitHub release; the app downloads one only when somebody installs it, and
# refuses a file whose signature is wrong.
#
# Environment:
#   SIGN_IDENTITY     codesign identity, the same as for the app. Default "-" (ad-hoc).
#   SPARKLE_KEY_FILE  private key file (CI). Default: the login Keychain, account "lumora".
#   SKIP_SIGNATURE=1  build only, without the .sig files (no key needed).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$ROOT/Resources/Info.plist")"
PAYLOAD="$(mktemp)"
trap 'rm -f "$PAYLOAD"' EXIT

SIGN_FLAGS=(--force --sign "$SIGN_IDENTITY")
if [[ "$SIGN_IDENTITY" != "-" ]]; then
    SIGN_FLAGS+=(--options runtime --timestamp)
else
    SIGN_FLAGS+=(--timestamp=none)
fi
KEY_ARGS=(--account lumora)
if [[ -n "${SPARKLE_KEY_FILE:-}" ]]; then
    KEY_ARGS=(--ed-key-file "$SPARKLE_KEY_FILE")
fi

build_plugin() {
    local name="$1" out="$ROOT/dist/$1.dylib" signature
    swift build -c release --arch arm64 --product "$name"
    rm -f "$out" "$out.sig"
    cp "$(swift build -c release --arch arm64 --show-bin-path)/lib$name.dylib" "$out"
    strip -x "$out"
    if otool -L "$out" | tail -n +2 | grep -vE "^\s+(/usr/lib/|/System/|@rpath/lib$name)"; then
        echo "error: $name may only use system libraries" >&2
        exit 1
    fi
    codesign "${SIGN_FLAGS[@]}" "$out"

    # Last step: the signature covers the plugin's name, version and exact bytes, so an older plugin
    # can't replace a newer one. The .sig file is the version and the signature, one per line.
    if [[ "${SKIP_SIGNATURE:-}" != "1" ]]; then
        { printf '%s %s\n' "$name" "$VERSION"; cat "$out"; } > "$PAYLOAD"
        signature="$("$ROOT/.build/deps/sparkle/bin/sign_update" "${KEY_ARGS[@]}" -p "$PAYLOAD")"
        [[ -n "$signature" ]] || { echo "error: $name could not be signed" >&2; exit 1; }
        printf '%s\n%s\n' "$VERSION" "$signature" > "$out.sig"
    fi
    printf 'Plugin: %s (%s)\n' "$out" "$(du -h "$out" | cut -f1)"
}

mkdir -p "$ROOT/dist"
for folder in "$ROOT"/Plugins/*/; do
    folder="$(basename "$folder")"
    [[ "$folder" == "API" ]] || build_plugin "Lumora$folder"
done
