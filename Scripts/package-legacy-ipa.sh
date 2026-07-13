#!/bin/sh
set -eu

if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
    echo "usage: $0 <Helium.app> [output.ipa]" >&2
    exit 2
fi

APP=$1
OUTPUT=${2:-helium.ipa}

if [ ! -d "$APP" ] || [ ! -f "$APP/Helium" ]; then
    echo "Expected a built Helium.app containing the Helium executable: $APP" >&2
    exit 1
fi

if [ "$(lipo -archs "$APP/Helium" 2>/dev/null || true)" != "arm64" ]; then
    echo "Legacy IPA input must be a thin arm64 device executable." >&2
    exit 1
fi
if ! xcrun vtool -show-build "$APP/Helium" 2>/dev/null \
    | grep -Eq '^[[:space:]]*platform IOS$'; then
    echo "Legacy IPA input is not an iOS device build." >&2
    exit 1
fi

OUTPUT_DIRECTORY=$(dirname -- "$OUTPUT")
mkdir -p "$OUTPUT_DIRECTORY"
OUTPUT_DIRECTORY=$(CDPATH= cd -- "$OUTPUT_DIRECTORY" && pwd)
OUTPUT="$OUTPUT_DIRECTORY/$(basename -- "$OUTPUT")"

STAGE=$(mktemp -d "${TMPDIR:-/tmp}/helium-ipa.XXXXXX")
cleanup() {
    rm -rf "$STAGE"
}
trap cleanup EXIT HUP INT TERM

mkdir -p "$STAGE/Payload"
COPYFILE_DISABLE=1 cp -R "$APP" "$STAGE/Payload/Helium.app"
xattr -cr "$STAGE/Payload/Helium.app"

# Keep the archive simple for older on-device signers: one arm64 app, no
# nested code, and normal Unix execute permissions.
if [ -d "$STAGE/Payload/Helium.app/Frameworks" ] \
    || [ -d "$STAGE/Payload/Helium.app/PlugIns" ]; then
    echo "Legacy package must not contain nested Frameworks or PlugIns." >&2
    exit 1
fi

rm -rf "$STAGE/Payload/Helium.app/_CodeSignature"
rm -f "$STAGE/Payload/Helium.app/embedded.mobileprovision"
find "$STAGE/Payload" -type d -exec chmod 755 {} +
find "$STAGE/Payload/Helium.app" -type f -exec chmod 644 {} +
chmod 755 "$STAGE/Payload/Helium.app/Helium"

# Older KSign builds are happier when an LC_CODE_SIGNATURE already exists.
# This ad-hoc signature is intentionally replaceable by the user's real
# certificate and uses the older dual-hash, 4 KiB-page representation.
codesign --force --sign - --timestamp=none \
    --digest-algorithm=sha1,sha256 --pagesize 4096 \
    "$STAGE/Payload/Helium.app"
codesign --verify --deep --strict "$STAGE/Payload/Helium.app"

rm -f "$OUTPUT"
(
    cd "$STAGE"
    COPYFILE_DISABLE=1 /usr/bin/zip -X -qry "$OUTPUT" Payload
)

unzip -tq "$OUTPUT"
if unzip -Z1 "$OUTPUT" | grep -Eq '(^|/)(__MACOSX|\.DS_Store|\._|Frameworks/|PlugIns/|embedded\.mobileprovision)'; then
    echo "Unexpected legacy-incompatible entry in $OUTPUT" >&2
    exit 1
fi

echo "Built $OUTPUT"
shasum -a 256 "$OUTPUT"
