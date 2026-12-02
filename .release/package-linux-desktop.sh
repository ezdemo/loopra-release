#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 3 ]]; then
  echo "Usage: $0 SOURCE_DIR DIST_DIR VERSION" >&2
  exit 2
fi
source_dir=$(cd "$1" && pwd)
dist_dir=$(cd "$2" && pwd)
version=${3#v}
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(\.[0-9]+)?$ ]]; then
  echo "Expected a numeric release version, got '$3'" >&2
  exit 2
fi
for tool in nfpm appimagetool; do
  if ! command -v "$tool" >/dev/null; then
    echo "Missing packaging tool: $tool" >&2
    exit 1
  fi
done

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

for arch in amd64 arm64; do
  name=loopra-desktop-linux-$arch
  if [[ "$arch" == amd64 ]]; then image_arch=x86_64; else image_arch=aarch64; fi
  appdir=$work/$arch/Loopra.AppDir
  lib=usr/lib/loopra-desktop
  desktop_file=usr/share/applications/loopra-desktop.desktop
  icon=usr/share/icons/hicolor/512x512/apps/loopra-desktop.png
  license=usr/share/doc/loopra-desktop/LICENSE
  mkdir -p "$appdir/$lib" "$appdir/usr/bin" "$appdir/$(dirname "$desktop_file")" \
    "$appdir/$(dirname "$icon")" "$appdir/$(dirname "$license")"
  install -m 0755 "$dist_dir/$name" "$appdir/$lib/loopra-desktop"
  install -m 0644 "$source_dir/web/public/icon-512.png" "$appdir/$icon"
  install -m 0644 "$source_dir/LICENSE" "$appdir/$license"
  ln -s ../lib/loopra-desktop/loopra-desktop "$appdir/usr/bin/loopra-desktop"
  cat > "$appdir/$desktop_file" <<'EOF'
[Desktop Entry]
Type=Application
Name=Loopra
Comment=AI coding workbench
Exec=loopra-desktop
Icon=loopra-desktop
Terminal=false
Categories=Development;
StartupWMClass=loopra
EOF

  if command -v desktop-file-validate >/dev/null; then desktop-file-validate "$appdir/$desktop_file"; fi
  (
    cd "$appdir"
    cat > ../nfpm.yaml <<EOF
name: loopra-desktop
arch: $arch
platform: linux
version: "$version"
version_schema: none
description: Loopra AI coding workbench
homepage: https://loopra.cn
maintainer: Loopra <jxphwy@gmail.com>
license: MIT
section: devel
priority: optional
overrides:
  deb:
    depends:
      - libgtk-3-0t64 | libgtk-3-0
      - libwebkit2gtk-4.1-0 | libwebkit2gtk-4.0-37
  rpm:
    depends:
      - gtk3
      - webkit2gtk4.1
contents:
  - src: $lib/loopra-desktop
    dst: /$lib/loopra-desktop
  - src: ../lib/loopra-desktop/loopra-desktop
    dst: /usr/bin/loopra-desktop
    type: symlink
  - src: $lib/loopra-package-type
    dst: /$lib/loopra-package-type
  - src: $desktop_file
    dst: /$desktop_file
  - src: $icon
    dst: /$icon
  - src: $license
    dst: /$license
EOF
    for format in deb rpm; do
      printf '%s\n' "$format" > "$lib/loopra-package-type"
      nfpm package --config ../nfpm.yaml --packager "$format" --target "$work/$name.$format"
    done
  )

  printf 'appimage\n' > "$appdir/$lib/loopra-package-type"
  ln -s "$lib/loopra-desktop" "$appdir/AppRun"
  ln -s "$desktop_file" "$appdir/loopra-desktop.desktop"
  ln -s "$icon" "$appdir/loopra-desktop.png"
  ln -s "$icon" "$appdir/.DirIcon"
  ARCH=$image_arch APPIMAGE_EXTRACT_AND_RUN=1 appimagetool "$appdir" "$work/$name.AppImage"
  chmod 0755 "$work/$name.AppImage"
done

mv -f "$work"/loopra-desktop-linux-* "$dist_dir/"
