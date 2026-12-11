#!/usr/bin/env bash
# Godot for gasm (guests/godot): the engine source (MIT) in tools/godot-src with
# guests/godot/godot.patch applied and the gasm platform (guests/godot/platform/gasm)
# copied in as platform/gasm; SCons in tools/scons; and the Godot editor for this
# machine in tools/godot-editor (it imports and exports the example projects).
# Every download is pinned. tools/godot-src/.gasm-fetch records what is installed.
#   scripts/fetch-godot.sh            (make godot runs it)
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/lib.sh
VERSION=4.8-stable
SRC_SHA=c2686fa37cee39830d25424722d9d17a2c942e062efab5792cc0faeae43303d4
SCONS=4.11.1
SCONS_URL=https://files.pythonhosted.org/packages/8e/43/d6285848e893c19682c06e92679dc1a07d37ff7ea148747b1df681ec496c/scons-$SCONS-py3-none-any.whl
SCONS_SHA=454cef364348053422696e3d2ecb4fa593c96a624f955842eaaea64f95c8d11d
REL=https://github.com/godotengine/godot/releases/download/$VERSION
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# ---- engine source (re-fetched when the patch changes) ----
# The patch is applied to a fresh copy. For the same Godot version only files whose
# content changed are copied over (as in sync-godot-variant.sh), so SCons' objects
# stay and a patch change rebuilds what it touched, not the whole engine (85 min on
# CI). A new version replaces the tree.
STAMP="$VERSION $(sha256_of guests/godot/godot.patch)"
if [ ! -f tools/godot-src/.gasm-fetch ] || [ "$(cat tools/godot-src/.gasm-fetch)" != "$STAMP" ]; then
  echo "fetching $REL/godot-$VERSION.tar.xz"
  download "$REL/godot-$VERSION.tar.xz" "$TMP/godot.tar.xz" "$SRC_SHA"
  mkdir -p "$TMP/src"
  tar xJf "$TMP/godot.tar.xz" -C "$TMP/src" --strip-components=1
  (cd "$TMP/src" && patch -p1 -s --no-backup-if-mismatch) < guests/godot/godot.patch
  if [ -f tools/godot-src/.gasm-fetch ] && [ "$(cut -d' ' -f1 tools/godot-src/.gasm-fetch)" = "$VERSION" ]; then
    # --checksum: compare contents, not times; build outputs and the gasm platform
    # (copied below) stay
    rsync -a --checksum --delete --itemize-changes \
      --exclude=/bin/ --exclude='*.gen.*' --exclude='*.o' --exclude='*.a' --exclude='.sconsign*.dblite' \
      --exclude='__pycache__/' --exclude='/.scons_*' --exclude=/platform/gasm/ --exclude=/.gasm-fetch \
      "$TMP/src/" tools/godot-src/ | grep -v '^\.' || true
  else
    rm -rf tools/godot-src && mkdir -p tools && mv "$TMP/src" tools/godot-src
  fi
  echo "$STAMP" > tools/godot-src/.gasm-fetch
fi

# ---- the gasm platform: copy only what changed (keeps scons' incremental builds) ----
mkdir -p tools/godot-src/platform/gasm
(cd guests/godot/platform/gasm && find . -type f) | while read -r f; do
  dst=tools/godot-src/platform/gasm/$f
  mkdir -p "$(dirname "$dst")"
  cmp -s "guests/godot/platform/gasm/$f" "$dst" || cp "guests/godot/platform/gasm/$f" "$dst"
done

# ---- SCons (a wheel is a zip: run it with PYTHONPATH) ----
if [ ! -f tools/scons/.version ] || [ "$(cat tools/scons/.version)" != "$SCONS" ]; then
  download "$SCONS_URL" "$TMP/scons.whl" "$SCONS_SHA"
  rm -rf tools/scons && mkdir -p tools/scons
  (cd tools/scons && unzip -q "$TMP/scons.whl")
  echo "$SCONS" > tools/scons/.version
fi

# ---- the editor, for importing and exporting projects ----
case "$(uname -s)-$(uname -m)" in
  Darwin-arm64)  ED=macos.arm64     ED_SHA=dfeed8673bc0795672fd895cec7ec0b0a7fe11185b1bff75cfe9883af6f1868a ;;
  Darwin-x86_64) ED=macos.x86_64    ED_SHA=257f25b6b488a922db01ada7bb417284d77b8655cde27bb7f52a2835db39fdde ;;
  Linux-x86_64)  ED=linux.x86_64    ED_SHA=df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893 ;;
  Linux-aarch64) ED=linux.arm64     ED_SHA=0d9b5588338eec74d190e0b48f2c5667a67dbfc6571be2ef1372a1363fdda8eb ;;
  *) echo "fetch-godot.sh: no Godot editor for $(uname -s)-$(uname -m)" >&2; exit 1 ;;
esac
if [ ! -f tools/godot-editor/.version ] || [ "$(cat tools/godot-editor/.version)" != "$VERSION-$ED" ]; then
  echo "fetching the Godot $VERSION editor ($ED)"
  download "$REL/Godot_v${VERSION}_$ED.zip" "$TMP/editor.zip" "$ED_SHA"
  rm -rf tools/godot-editor && mkdir -p tools/godot-editor
  (cd tools/godot-editor && unzip -q "$TMP/editor.zip")
  [ "$(uname -s)" = Darwin ] && xattr -dr com.apple.quarantine tools/godot-editor 2>/dev/null || true
  echo "$VERSION-$ED" > tools/godot-editor/.version
fi
# one name for the editor on every host (the Makefile runs tools/godot-editor/godot)
case "$ED" in
  macos.*) ln -sf Godot.app/Contents/MacOS/Godot tools/godot-editor/godot ;;
  *)       ln -sf "Godot_v${VERSION}_$ED" tools/godot-editor/godot ;;
esac
