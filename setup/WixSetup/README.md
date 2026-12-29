# Windows release installer

Use a **clean Windows checkout** with 64-bit PowerShell 7.2 or later, Visual Studio
MSBuild, the .NET Framework 4.7.2 targeting pack, F# build support and a .NET SDK
on PATH. Windows PowerShell 5.1 forwards to `pwsh.exe`. The script uses MSBuild
on PATH first, then checks Visual Studio installations using `vswhere.exe`.
From the repository root run

```powershell
./scripts/Build-Release.ps1
```

This restores and audits the solution, restores Paket, rebuilds `ReleaseWin32 | Any CPU`,
checks the executable version against `version.config`, builds WiX, extracts the MSI
into a temporary administrative image and compares selected files to the originals.
The administrative image does not register an installed product.

The deliverables are `artifacts/windows/MonoDevelop-NG-<version>-Windows-x64.msi` and
`artifacts/windows/SHA256SUMS.txt`. The MSI installs per machine on x64 Windows and
requires .NET Framework 4.7.2 or later. Users install the SDKs and build tools needed by
their own projects separately.

## Signing

By default the package is unsigned. For a signed release, put the code signing
certificate and private key in the build user's certificate store and put Windows SDK
`signtool.exe` on PATH. Pass a certificate thumbprint and optionally a timestamp URL.

```powershell
./scripts/Build-Release.ps1 -SigningThumbprint $env:SIGNING_THUMBPRINT
```

The script signs the MSI, verifies its signature and generates a checksum for the signed
file. It does not sign individual application binaries. Never check a private key into Git.

## Packaging an existing Release build

Use `./scripts/Build-Release.ps1 -PackageOnly` to skip the application build and audit.
The lower-level command is `dotnet build setup/WixSetup/WixSetup.wixproj -c Release`.
It writes `setup/WixSetup/bin/Release/MonoDevelop.msi` and does not select the IDE
configuration. It packages the existing `main/build/bin`, `AddIns` and `data` trees,
excluding PDB files. Stale files in those directories can enter the installer.

WiX and the UI extension come from NuGet. The installer packages the x64 GTK 3.24.24
archive used by GtkSharp. It checks the cached archive in
`%LOCALAPPDATA%\Gtk\3.24.24\gtk.zip` or downloads the pinned GitHub revision,
verifies SHA-256 and installs the extracted runtime under `bin\gtk3`. Use
`-p:GtkArchive=C:\path\gtk.zip` with the lower-level command for an offline copy.
GTK# 2 is no longer required.

Before publishing, test installation, upgrade and removal on a clean x64 machine.
Increment one of the first three version fields when releasing an MSI upgrade.
[Windows Installer](https://learn.microsoft.com/en-us/windows/win32/msi/productversion) ignores the fourth field when comparing releases.
