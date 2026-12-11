# Shared helpers for the fetch/build scripts (sourced; bash 3.2-safe).

# sha256_of <file>: print the file's SHA-256 (shasum on macOS, sha256sum elsewhere).
sha256_of() {
  local s
  s=$(shasum -a 256 "$1" 2>/dev/null || sha256sum "$1")
  echo "${s%% *}"
}

# sha256_ok <file> <sha256>: fail (exit 1) unless the file has that SHA-256.
sha256_ok() {
  local got
  got=$(sha256_of "$1")
  [ "$got" = "$2" ] || { echo "$1: checksum mismatch (got $got, want $2)" >&2; exit 1; }
}

# download <url> <out> <sha256>: fetch to <out> and verify it.
download() {
  curl -fsSL "$1" -o "$2"
  sha256_ok "$2" "$3"
}

# Windows CI images have no unzip: Python's zipfile stands in for the forms the
# scripts use (unzip [-q] [-o] [-j] <zip> [members...] [-d dir]; -o is the only mode).
if ! command -v unzip >/dev/null 2>&1; then
  unzip() {
    local junk=0 zip="" dest="." py
    local members=()
    while [ $# -gt 0 ]; do
      case "$1" in
        -q|-o) ;;
        -j) junk=1 ;;
        -d) dest=$2; shift ;;
        *) if [ -z "$zip" ]; then zip=$1; else members+=("$1"); fi ;;
      esac
      shift
    done
    py=$(command -v python3 || command -v python) || { echo "unzip: neither unzip nor python found" >&2; return 1; }
    "$py" -I -c '
import os, shutil, sys, zipfile
junk, path, dest, members = sys.argv[1] == "1", sys.argv[2], sys.argv[3], sys.argv[4:]
with zipfile.ZipFile(path) as z:
    for n in members or [i.filename for i in z.infolist() if not i.is_dir()]:
        if junk:
            os.makedirs(dest, exist_ok=True)
            with z.open(n) as s, open(os.path.join(dest, os.path.basename(n)), "wb") as d:
                shutil.copyfileobj(s, d)
        else:
            z.extract(n, dest)
' "$junk" "$zip" "$dest" ${members[@]+"${members[@]}"}
  }
fi
