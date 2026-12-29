# Building DotDevelop

To build DotDevelop from scratch you will need to following pre-requisites.

Please note, Ubuntu 20.04 LTS is the perferred environment for buiding from source as Ubuntu 22.04 LTS doesn’t support .NET Core 3.1 or 2.0 since the distro only supports openSSL 3.

## Bulding Environment Requirements

### Windows Build

1. Install .NET Framework 4.8
2. Run, `./main/winbuild.bat`

## Building Release Packages

Start from a clean checkout. Set the four-part `Version` (_Major.Minor.Build.Revision_), active `Label` and preview
flags in [version.config](version.config) before building. Ubuntu 26.04 on WSL
automatically isolates Linux builds launched from Windows paths under `/mnt/c`.

### Sample `version.config` - Full Release

```ini
Version=9.0.1.15
Label=9.0.1.15
CompatVersion=8.0
IsPreview=false
IsMajorPreview=false
```

### Sample `version.config` - Preview Release

```ini
Version=9.0.1.15
;Label=9.0.1.15 Preview
CompatVersion=8.0
IsPreview=false
IsMajorPreview=false
```

### Windows Release

Use 64-bit PowerShell 7.2 or later from the repository root. Windows PowerShell
5.1 forwards the command to `pwsh.exe` if installed. The script finds Visual Studio
MSBuild on PATH or through `vswhere.exe`.

```pwsh
.\scripts\Build-Release.ps1

## NOTE - Repackage without recompiling IDE
.\scripts\Build-Release.ps1 -PackageOnly
```

### Linux Release

```sh
# Install build dependencies once, as root
bash setup/Linux/install-build-deps.sh

# Build and package
bash scripts/build-release.sh

## NOTE - Repackage without recompiling IDE
bash scripts/build-release.sh --package-only
```

### Notes

* [Windows x64 MSI prerequisites and signing](setup/WixSetup/README.md)
* [Linux amd64 Debian package and AppImage](setup/Linux/README.md) — run `bash scripts/build-release.sh`.

[Release packages](.github/workflows/release.yml) can be run manually to build and
upload workflow artifacts without creating a release. Pushing a tag matching the
configured version, such as `v9.0.1.15`, builds both platforms and creates a **draft**
GitHub release after checking the package hashes. The hosted MSI is unsigned.
Review the draft before publishing. If replacing an asset with a signed file,
regenerate and replace the checksum manifest as well.

## Windows warning checks

The [Windows warning workflow](.github/workflows/windows-warnings.yml) rebuilds `Debug | Any CPU` and `Release | Any CPU` with Visual Studio MSBuild. It publishes a text log and a binary log for each rebuild and NuGet restore. The CI rebuild skips installation of native GTK because it checks compilation.

* Each job builds the first parent of the checked-out commit in a separate worktree. For a pull request merge this is the target branch revision. A push or manual run compares against the previous commit on the first-parent history.
* The checker compares first-party warning counts in memory by code, project, source file and message. Moving a line or changing a temporary WPF project suffix does not count as a new warning. Vendored projects under `main/external` remain visible in the logs.
* The current revision must have zero NuGet advisories, including transitive dependencies. An unavailable audit feed also fails the check. No JSON baselines are required.

To compare two successful builds locally, use PowerShell 7.2 or later and English MSBuild text logs with normal verbosity and summaries enabled. Supply the original checkout paths if the logs came from separate directories.

```powershell
./scripts/Check-WindowsWarnings.ps1 Debug current/debug.log -BaseLogPath base/debug.log -BaseRepoRoot C:/src/base
./scripts/Check-WindowsWarnings.ps1 Release current/release.log -BaseLogPath base/release.log -BaseRepoRoot C:/src/base
./scripts/Check-WindowsWarnings.ps1 Restore current/restore.log
```

Use `-RepoRoot` for the current checkout and `-NuGetRoot` for a custom package cache. The current checkout defaults to this repository.

## OLD Build Environment Requirements

The following steps are for Ubuntu, other distros may require different URLs.

```bash
sudo apt update
sudo apt install wget
sudo apt install intltool fsharp gtk-sharp2

# DotNet
## Ubuntu 20.04
wget https://packages.microsoft.com/config/ubuntu/20.04/packages-microsoft-prod.deb -O packages-microsoft-prod.deb
sudo dpkg -i packages-microsoft-prod.deb
rm packages-microsoft-prod.deb

## Ubuntu 22.04
# wget https://packages.microsoft.com/config/ubuntu/22.04/packages-microsoft-prod.deb -O packages-microsoft-prod.deb
# sudo dpkg -i packages-microsoft-prod.deb
# rm packages-microsoft-prod.deb

sudo apt-get install -y apt-transport-https
sudo apt-get update && sudo apt-get install -y dotnet-sdk-3.1
sudo apt-get update && sudo apt-get install -y dotnet-sdk-5.0
sudo apt-get update && sudo apt-get install -y dotnet-sdk-6.0

# Install Mono and MSBuild
sudo apt-get install -y gnupg ca-certificates
sudo apt-key adv --keyserver hkp://keyserver.ubuntu.com:80 --recv-keys 3FA7E0328081BFF6A14DA29AA6A19B38D3D831EF

# Reference mono and msbuild from stable repo for versions 6.12.0.122 (mono) and 16.6.0.15201 (msbuild)
echo "deb https://download.mono-project.com/repo/ubuntu stable-focal main" | sudo tee /etc/apt/sources.list.d/mono-official-stable.list

# Reference mono and msbuild from preview repo for versions 6.12.0.147 (mono) and 16.10.1 (msbuild)
# echo "deb https://download.mono-project.com/repo/ubuntu preview-focal main" | sudo tee /etc/apt/sources.list.d/mono-official-preview.list
sudo apt-get update

# Install mono-complete and ca-certificates-mono
sudo apt-get install -y mono-complete ca-certificates-mono

# Synchronise Mono SSL certs
cert-sync /etc/ssl/certs/ca-certificates.crt

# Install extra packages required for dotdevelop build
sudo apt-get install -y sed git build-essential intltool nuget fsharp gtk-sharp2
sudo apt-get install -y software-properties-common
sudo apt-get update

# NetCoreDbg Requirements
sudo apt install curl
sudo apt install -y cmake clang
```

## Clone and Building

Build DotDevelop

```bash
git clone -b main https://github.com/SuessLabs/monodevelop-ng.git
cd monodevelop-ng/

./configure --profile=gnome
make
```

Build NetCoreDbg, starting from the root of the `monodevelop-ng` folder.

```bash
# Build NetCoreDbg (starting from DotDevelop directory)
cd main/external/Samsung.Netcoredbg
bash build.sh
cd ../../..
```

## Launching the IDE

Launch DotDevelop, using one of the 2 options

```bash
# Start detached from terminal window
(mono main/build/bin/MonoDevelop.exe &)

# Start attached to terminal window
mono main/build/bin/MonoDevelop.exe
```

## Building

Once you have a sucessfull build on Linux you can also start MonoDevelop-NG for building MonoDevelop-NG

```bash
git clone -b main https://github.com/SuessLabs/monodevelop-ng.git
cd monodevelop-ng/main
nuget restore
```

1. Open `MonoDevelop.sln`
2. Select `Mondevelop.Startup` and DebugGnome!!

### Verify .NET Core Debugger is attached

1. Launch, MonoDevelop
2. Edit > Preferences > Projects > .NET Core Debuggers
3. Click `...` and navigate to, `main/build/AddIns/Samsung.Netcoredbg/netcoredbg`
4. Click, OK and start debugging


### Running MonoDevelop with .NET6.0+ installed

With dotnet-sdk-6.0+ installed, the following error occurs:-

"MSB4236 WorkloadAutoImportPropsLocator could not be found".

This is described by  [this issue](https://github.com/dotnet/sdk/issues/17461) with the following workaround:-

Set the environment variable `MSBuildEnableWorkloadResolver=false` prior to starting monodevelop

eg, in a terminal, before starting dotdevelop as above...

```bash
export MSBuildEnableWorkloadResolver=false
mono ./main/build/bin/MonoDevelop.exe --no-redirect
```
### CI mainfest
Take a look at [the CI manifest](https://github.com/dotdevelop/dotdevelop/blob/main/.github/workflows/monodevelop.yml) in case the latest steps differ from above.

## References

* [NetCoreDbg - Readme.md](https://github.com/dotdevelop/netcoredbg/tree/dotdevelop#readme)
  * [Samsung NetCoreDbg](https://github.com/Samsung/netcoredbg)
* [Issue #19 - Samsung.NetCoreDbg External Package](https://github.com/dotdevelop/dotdevelop/issues/47)

