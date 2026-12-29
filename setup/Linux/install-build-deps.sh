#!/usr/bin/env bash
# Install the native toolchain on Focal or a container engine on Ubuntu 26.04.
set -euo pipefail
. /etc/os-release
if (( EUID != 0 )); then
  echo 'Run sudo bash setup/Linux/install-build-deps.sh' >&2
  exit 1
fi
export DEBIAN_FRONTEND=noninteractive
case "$ID:$VERSION_ID" in
  ubuntu:26.04)
    apt-get update
    apt-get install -y podman uidmap slirp4netns fuse-overlayfs git
    echo 'Run bash scripts/build-release.sh as your normal user. The first build installs the toolchain in a cached Ubuntu 20.04 image.'
    exit 0 ;;
  ubuntu:20.04) ;;
  *) echo "Unsupported build host: $PRETTY_NAME. Use Ubuntu 20.04 or 26.04." >&2; exit 1 ;;
esac
apt-get update
apt-get install -y ca-certificates curl gnupg git
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
curl -fsSL https://packages.microsoft.com/config/ubuntu/20.04/packages-microsoft-prod.deb -o "$tmp/ms.deb"
dpkg -i "$tmp/ms.deb"
curl -fsSL https://download.mono-project.com/repo/xamarin.gpg -o "$tmp/mono.asc"
gpg --batch --show-keys --with-colons "$tmp/mono.asc" | grep -F '3FA7E0328081BFF6A14DA29AA6A19B38D3D831EF'
install -m644 "$tmp/mono.asc" /usr/share/keyrings/monodevelop-mono.asc
echo 'deb [signed-by=/usr/share/keyrings/monodevelop-mono.asc] https://download.mono-project.com/repo/ubuntu stable-focal main' > /etc/apt/sources.list.d/monodevelop-mono.list
apt-get update
apt-get install -y --no-install-recommends dotnet-sdk-6.0 mono-complete msbuild nuget fsharp \
  gtk-sharp2 build-essential autoconf automake intltool wget libgtk-3-0 xvfb xauth x11-utils desktop-file-utils \
  squashfs-tools libfuse2 libcanberra-gtk3-module adwaita-icon-theme fonts-dejavu-core
cert-sync /etc/ssl/certs/ca-certificates.crt
