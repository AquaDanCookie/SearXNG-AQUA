#!/usr/bin/env bash
# Build a release archive from the committed tree: package.sh linux|windows <version tag>
set -euo pipefail

PYTHON_VERSION=3.14.11
PYTHON_SHA256=516a66eb4ac3e0ae7d3ec16ae637f7857b4e7e50bfd7655a66a3c483cfbc8c47

platform="$1"
version="${2//\//-}"
cd "$(dirname "${BASH_SOURCE[0]}")/.."
mkdir -p release

# Git for Windows may be set to convert line endings, which would end up in the archive.
export_tree() {
  mkdir "release/$name"
  git -c core.autocrlf=false archive HEAD -- . "$@" | tar -x -C "release/$name"
}

case "$platform" in
  linux)
    name="SearXNG-AQUA-$version-linux"
    export_tree
    tar -czf "release/$name.tar.gz" -C release "$name"
    ;;
  windows)
    name="SearXNG-AQUA-$version-x86_64-windows"
    lock=packaging/windows/requirements.lock
    while read -r requirement; do
      requirement="${requirement%%;*}"
      grep -qix "${requirement//_/-} \\\\" "$lock" || {
        echo "$lock does not match app/requirements.txt: $requirement" >&2
        exit 1
      }
    done < <(tr -d '\r' < app/requirements.txt)

    # The Linux server scripts contain a symlink and do not run on Windows.
    export_tree ':(exclude)app/utils' ':(exclude)app/docs' ':(exclude).github'

    archive="release/python-embed.zip"
    curl -fsSL --retry 3 -o "$archive" \
      "https://www.python.org/ftp/python/$PYTHON_VERSION/python-$PYTHON_VERSION-embeddable-amd64.zip"
    echo "$PYTHON_SHA256  $archive" | sha256sum -c -
    7z x -bso0 -o"release/$name/python" "$archive"
    rm "$archive"

    site="release/$name/python/Lib/site-packages"
    python -m pip install --disable-pip-version-check --no-compile --target "$site" \
      --require-hashes --only-binary :all: \
      --platform win_amd64 --python-version 3.14 --implementation cp -r "$lock"
    rm -rf "$site/bin" "$site/Scripts"
    printf '%s\r\n' python314.zip . 'Lib\site-packages' '..\app' \
      > "release/$name/python/python314._pth"

    (cd release && 7z a -bso0 "$name.zip" "$name")
    ;;
  *)
    echo "Unknown platform: $platform" >&2
    exit 1
    ;;
esac
rm -r "release/$name"
echo "Built release/$name"
