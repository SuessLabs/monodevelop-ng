#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -sm) == 'Linux x86_64' ]] || { echo 'Build on x86-64 Linux.' >&2; exit 1; }

if [[ $(. /etc/os-release; echo "$ID:$VERSION_ID") == ubuntu:26.04 ]]; then
  if ! command -v podman >/dev/null; then
    echo 'Ubuntu 26.04 requires Podman. Run sudo bash setup/Linux/install-build-deps.sh first.' >&2
    exit 1
  fi

  if (( EUID == 0 )); then
    echo 'Run bash scripts/build-release.sh without sudo.' >&2
    exit 1
  fi

  image=localhost/monodevelop-build:focal
  podman build -t "$image" -f setup/Linux/Containerfile setup/Linux

  if [[ $PWD == /mnt/[a-z]/* ]]; then
    # Keep Windows binaries and permissions out of the Linux build.
    key=$(printf '%s' "$PWD" | sha256sum)
    cache="${XDG_CACHE_HOME:-$HOME/.cache}/monodevelop-ng/${key:0:20}"

    mkdir -p "$cache" artifacts/linux
    exec 9>"$cache/build.lock"
    flock -n 9 || { echo 'A Linux build is already running for this checkout.' >&2; exit 1; }

    if [[ ${1-} == --package-only ]]; then
      [[ -f $cache/ready ]] || { echo 'Run a full Linux build first.' >&2; exit 1; }
    else
      echo 'Preparing isolated Linux build from the Windows working tree...'
      rm -f "$cache/ready"
      # This directory is exclusively a disposable build cache.
      rm -rf -- "$cache/src"

      git clone --quiet --no-hardlinks --no-checkout . "$cache/src"
      git -C "$cache/src" -c core.autocrlf=false checkout -q HEAD
      git -c core.filemode=false diff --binary --no-ext-diff HEAD -- > "$cache/changes.patch"

      if [[ -s $cache/changes.patch ]]; then
        git -C "$cache/src" apply --whitespace=nowarn "$cache/changes.patch"
      fi
      git ls-files --others --exclude-standard -z -- . ':!artifacts' ':!main/build' |
        tar --null -T - -cf - | tar -C "$cache/src" -xf -
    fi

    podman run --rm -v "$cache/src:/src" -w /src "$image" bash scripts/build-release.sh "$@"
    cp "$cache/src/artifacts/linux/"{*.deb,*.AppImage,SHA256SUMS.txt} artifacts/linux/
    touch "$cache/ready"
    exit 0
  fi
  exec podman run --rm -v "$PWD:/src" -w /src "$image" bash scripts/build-release.sh "$@"
fi

version=$(sed -n 's/^Version=//p' version.config | tr -d '\r')
[[ $version =~ ^[0-9]+(\.[0-9]+){3}$ ]] || { echo 'Expected a four-part Version in version.config' >&2; exit 1; }
root=$PWD
out="$PWD/artifacts/linux"
mkdir -p "$out"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
case "${1-}" in
  '')
    export UseSdkPackageDownloads=true
    ./configure --profile=gnome --enable-release --prefix=/usr
    make ;;
  --package-only) ;;
  *) echo "Usage: $0 [--package-only]" >&2; exit 2 ;;
esac
grep -qx 'PROFILE_NAME = ReleaseGnome' main/Makefile
for file in bin/MonoDevelop.exe bin/MonoDevelop.exe.config bin/mdtool.exe bin/MonoDevelop.Core.dll bin/GtkSharp.dll AddIns data locale; do
  [[ -e main/build/$file ]] || { echo "Missing main/build/$file" >&2; exit 1; }
done
compiled=$(monodis --assembly main/build/bin/MonoDevelop.exe | awk '/^Version:/ {print $2}')
[[ $compiled == "$version" ]] || {
  echo 'The compiled version does not match version.config.' >&2
  exit 1
}

# Stage only the IDE payload. The build tree also contains tests and tools.
app="$tmp/AppDir"
usr="$app/usr"
lib="$usr/lib/monodevelop"
mkdir -p "$lib" "$usr/bin" "$usr/share"
cp -a main/build/{bin,AddIns,data} "$lib/"
find "$lib" -type f \( -iname '*.pdb' -o -iname '*.mdb' \) -delete
cp -a main/build/locale "$usr/share/"
for cmd in monodevelop mdtool; do
  install -m755 setup/Linux/launcher "$usr/bin/$cmd"
done
mkdir -p "$usr/share/applications"
sed '/^Encoding=/d' main/monodevelop.desktop > "$usr/share/applications/monodevelop.desktop"
install -Dm644 main/monodevelop.xml "$usr/share/mime/packages/monodevelop.xml"
install -Dm644 main/monodevelop.appdata.xml "$usr/share/metainfo/monodevelop.appdata.xml"
install -Dm644 main/COPYING "$usr/share/doc/monodevelop-ng/copyright"
for size in 16 22 24 32 48 64 128 256 512; do
  install -Dm644 "main/theme-icons/GNOME/monodevelop-$size.png" "$usr/share/icons/hicolor/${size}x$size/apps/monodevelop.png"
done
desktop-file-validate "$usr/share/applications/monodevelop.desktop"

deb="monodevelop-ng_${version}_amd64.deb"
image="MonoDevelop-NG-$version-Linux-x86_64.AppImage"
mkdir "$app/DEBIAN"
sed "s/@VERSION@/$version/" setup/Linux/control > "$app/DEBIAN/control"
dpkg-deb --root-owner-group -Zxz -z3 --build "$app" "$tmp/$deb"
mv "$app/DEBIAN" "$tmp/control"
dpkg-deb --extract "$tmp/$deb" "$tmp/extracted"
diff -qr "$app/usr" "$tmp/extracted/usr"

# Type 2 AppImage with a pinned, static x86-64 runtime and SquashFS payload.
install -m755 setup/Linux/AppRun "$app/AppRun"
sed '/^TryExec=/d' "$usr/share/applications/monodevelop.desktop" > "$app/monodevelop.desktop"
cp "$usr/share/icons/hicolor/256x256/apps/monodevelop.png" "$app/monodevelop.png"
ln -s monodevelop.png "$app/.DirIcon"
curl --fail --location --retry 3 --silent --show-error \
  https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-x86_64 -o "$tmp/runtime"
(
  cd "$tmp"
  echo '2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d  runtime' | sha256sum -c -
  mksquashfs AppDir payload -noappend -all-root -comp gzip -processors 2 -no-progress
  cat runtime payload > "$image"
  chmod 755 "$image"
  "./$image" --appimage-extract > /dev/null
  diff -qr AppDir squashfs-root
  for launcher in extracted/usr/bin/monodevelop squashfs-root/AppRun; do
    HOME="$tmp" timeout 60s xvfb-run -a "$launcher" --help > help.log || { cat help.log; exit 1; }
    grep -F 'Options:' help.log || { cat help.log; exit 1; }
    timeout -k 5s 75s xvfb-run -a bash "$root/setup/Linux/test-workbench.sh" "$launcher"
  done
)
mv "$tmp/$deb" "$tmp/$image" "$out/"
(cd "$out" && sha256sum "$deb" "$image" > SHA256SUMS.txt && sha256sum -c SHA256SUMS.txt)
