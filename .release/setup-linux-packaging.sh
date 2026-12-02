#!/usr/bin/env bash
set -euo pipefail

tools_dir=${1:?Usage: setup-linux-packaging.sh TOOLS_DIR}
case "$(uname -s)/$(uname -m)" in
  Linux/x86_64) arch=x86_64; digest=ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0 ;;
  Linux/aarch64) arch=aarch64; digest=f0837e7448a0c1e4e650a93bb3e85802546e60654ef287576f46c71c126a9158 ;;
  *) echo 'Run Linux packaging on x86-64 or ARM64 Linux.' >&2; exit 2 ;;
esac
mkdir -p "$tools_dir"
tools_dir=$(cd "$tools_dir" && pwd)
GOBIN="$tools_dir" go install github.com/goreleaser/nfpm/v2/cmd/nfpm@v2.46.3

download=$(mktemp)
trap 'rm -f "$download"' EXIT
curl --fail --location --silent --show-error --retry 3 \
  "https://github.com/AppImage/appimagetool/releases/download/1.9.1/appimagetool-$arch.AppImage" -o "$download"
printf '%s  %s\n' "$digest" "$download" | sha256sum --check
install -m 0755 "$download" "$tools_dir/appimagetool"
