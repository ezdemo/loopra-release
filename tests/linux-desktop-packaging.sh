#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
mkdir -p dist web/public
cp "$root/LICENSE" .
# A PNG fixture for the launcher. The release uses the icon from the source checkout.
printf '%s' 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/lFcAAAAASUVORK5CYII=' |
  base64 --decode > web/public/icon-512.png

cat > main.go <<'EOF'
package main

import (
	"fmt"
	"os"
	"path/filepath"
)

func main() {
	executable, err := os.Executable()
	if err != nil {
		panic(err)
	}
	kind, err := os.ReadFile(filepath.Join(filepath.Dir(executable), "loopra-package-type"))
	if err != nil {
		panic(err)
	}
	fmt.Print(string(kind))
}
EOF

version=26.12.201
for arch in amd64 arm64; do
  GOOS=linux GOARCH=$arch CGO_ENABLED=0 go build -o "dist/loopra-desktop-linux-$arch" main.go
done
bash "$root/.release/package-linux-desktop.sh" . dist "$version"

for arch in amd64 arm64; do
  name=dist/loopra-desktop-linux-$arch
  if [[ "$arch" == amd64 ]]; then
    rpm_arch=x86_64
    machine='Advanced Micro Devices X86-64'
  else
    rpm_arch=aarch64
    machine=AArch64
  fi
  [[ "$(dpkg-deb -f "$name.deb" Architecture)" == "$arch" ]]
  [[ "$(dpkg-deb -f "$name.deb" Version)" == "$version" ]]
  [[ "$(dpkg-deb -f "$name.deb" Depends)" == *libwebkit2gtk-4.1-0* ]]
  dpkg-deb -x "$name.deb" "deb-$arch"
  [[ "$(cat "deb-$arch/usr/lib/loopra-desktop/loopra-package-type")" == deb ]]
  [[ -x "deb-$arch/usr/bin/loopra-desktop" ]]
  cmp "$name" "deb-$arch/usr/bin/loopra-desktop"
  desktop-file-validate "deb-$arch/usr/share/applications/loopra-desktop.desktop"

  [[ "$(rpm -qp --queryformat '%{ARCH} %{VERSION}' "$name.rpm")" == "$rpm_arch $version" ]]
  rpm -qp --requires "$name.rpm" | grep -Fx 'webkit2gtk4.1'
  rpm -qpl "$name.rpm" | grep -Fx '/usr/share/applications/loopra-desktop.desktop'

  [[ -x "$name.AppImage" ]]
  LC_ALL=C readelf -h "$name.AppImage" | grep -F "$machine"
done
[[ "$(dist/loopra-desktop-linux-amd64.AppImage --appimage-extract-and-run)" == appimage ]]
