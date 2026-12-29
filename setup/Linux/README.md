# Linux release packages

The release build targets x86-64 Linux and the .NET Framework 4.7.2 API via Mono.
The build was tested on Ubuntu 20.04
with Mono 6.12, Mono MSBuild 16.10 and .NET SDK 6.0.428.

## Build

On Ubuntu 26.04 (including WSL), run from the repository root:

```bash
sudo bash setup/Linux/install-build-deps.sh
bash scripts/build-release.sh
```

The first command installs Podman and its supporting tools. The second builds
a cached Ubuntu 20.04 image with the legacy Mono toolchain and runs the build
inside it. Run the build without sudo. For Windows paths such as `/mnt/c/...`,
the script copies the source and local changes into a private Linux build cache
under `~/.cache/monodevelop-ng` and returns the packages to `artifacts/linux`.
Use `--package-only` to reuse the last successful Linux build. On native Linux
paths the build runs directly in the checkout.

In a disposable Ubuntu 20.04 container, run the dependency script as root. It configures
Microsoft and Mono package sources and installs the build and verification tools.
Then run the release script from the repository root.

```bash
bash setup/Linux/install-build-deps.sh
bash scripts/build-release.sh
```

The script configures `ReleaseGnome`, builds the solution and stages launchers, IDE files,
add-ins, translations, icons, desktop entries and MIME data. The inherited .NET SDK
download path avoids TLS failures in the legacy package client. The SDK is a build tool.
Use `bash scripts/build-release.sh --package-only` to repackage a build already configured
for ReleaseGnome. Both forms compare the compiled version to `version.config`.

Packages and their SHA-256 manifest are under `artifacts/linux`. The script compares
both extracted packages with the staging tree, runs their help commands and checks for
a visible workbench and initialized type system on an Xvfb display. The AppImage uses
a SHA-256-verified [type 2 runtime](https://github.com/AppImage/type2-runtime/releases/tag/20251108).

## Install or run

Use one of the following methods. The Debian package installs `monodevelop` and
`mdtool` into `/usr/bin` and conflicts with the distribution's `monodevelop` package.
Configure a compatible Mono package source before installing it.

```bash
cd artifacts/linux
sha256sum -c SHA256SUMS.txt
sudo apt install ./monodevelop-ng_*_amd64.deb
monodevelop
```

The AppImage packages the IDE and add-ins. **The host must provide Mono 6.12,
Mono MSBuild and GTK 3**, just as for the Debian package. It is not a self-contained
.NET runtime. Install the relevant project SDKs separately.

```bash
chmod +x MonoDevelop-NG-*-Linux-x86_64.AppImage
./MonoDevelop-NG-*-Linux-x86_64.AppImage
```

On hosts without FUSE, pass `--appimage-extract-and-run` to the AppImage.
