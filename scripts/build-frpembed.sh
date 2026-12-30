#!/bin/bash
set -euo pipefail

# Build the official FRP client as a static library linked into GeminiWorker.
# Usage: bash scripts/build-frpembed.sh [--universal] [--out DIR]

universal=0
script_dir=$(cd "$(dirname "$0")" && pwd)
repo_root=$(cd "$script_dir/.." && pwd)
out_dir="$repo_root/build/frpembed"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --universal)
      universal=1
      shift
      ;;
    --out)
      out_dir="$2"
      shift 2
      ;;
    *)
      echo "Usage: $0 [--universal] [--out DIR]" >&2
      exit 2
      ;;
  esac
done

if ! command -v go >/dev/null 2>&1; then
  echo "Go is required to embed the official FRP client library." >&2
  exit 1
fi

mkdir -p "$out_dir"
cd "$repo_root/frpembed"
go mod tidy

build_one() {
  local arch="$1"
  local dest="$2"
  local clang_arch="$arch"
  if [[ "$arch" == "amd64" ]]; then
    clang_arch="x86_64"
  fi
  local cc="clang -arch $clang_arch"
  CGO_ENABLED=1 GOOS=darwin GOARCH="$arch" CC="$cc" \
    go build -buildmode=c-archive -o "$dest" .
}

if [[ "$universal" -eq 1 ]]; then
  build_one arm64 "$out_dir/libfrpembed-arm64.a"
  build_one amd64 "$out_dir/libfrpembed-amd64.a"
  lipo -create "$out_dir/libfrpembed-arm64.a" "$out_dir/libfrpembed-amd64.a" -output "$out_dir/libfrpembed.a"
else
  arch=$(uname -m)
  case "$arch" in
    arm64|aarch64) goarch=arm64 ;;
    x86_64|amd64) goarch=amd64 ;;
    *)
      echo "Unsupported architecture: $arch" >&2
      exit 1
      ;;
  esac
  build_one "$goarch" "$out_dir/libfrpembed.a"
fi

echo "Embedded FRP client library written to $out_dir/libfrpembed.a"
