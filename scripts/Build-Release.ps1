#Requires -Version 5.1
[CmdletBinding()]
param(
  [switch] $PackageOnly,
  [ValidatePattern('^[A-Fa-f0-9]{40}$')]
  [string] $SigningThumbprint,
  [string] $TimestampUrl = 'http://timestamp.digicert.com'
)

$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion -lt [version]'7.2') {
  $pwsh = (Get-Command pwsh.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
  if (!$pwsh -or $PSVersionTable.PSEdition -eq 'Core') {
    throw 'Install 64-bit PowerShell 7.2 or later and make sure pwsh.exe is on PATH.'
  }
  & $pwsh -NoProfile -File $PSCommandPath @PSBoundParameters
  exit $LASTEXITCODE
}
if (!$IsWindows -or ![Environment]::Is64BitProcess) { throw 'Use x64 PowerShell on Windows.' }
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
  $version = (Get-Content version.config | Where-Object { $_ -match '^Version=' }) -replace '^Version=', ''
  if ($version -notmatch '^\d+\.\d+\.\d+\.\d+$') { throw 'Expected a four-part Version in version.config' }
  $out = (New-Item -ItemType Directory -Force artifacts/windows).FullName
  if (!$PackageOnly) {
    & "$PSScriptRoot/Build-WindowsWarnings.ps1" -Configuration ReleaseWin32 -LogDirectory artifacts/logs
    if ($LASTEXITCODE) { throw 'ReleaseWin32 build failed' }
    & "$PSScriptRoot/Check-WindowsWarnings.ps1" Restore "$root/artifacts/logs/restore.log"
    if ($LASTEXITCODE) { throw 'NuGet audit failed' }
  }
  $exe = Get-Item main/build/bin/MonoDevelop.exe
  if ($exe.VersionInfo.FileVersion -ne $version) { throw 'Rebuild after editing version.config' }

  dotnet build setup/WixSetup/WixSetup.wixproj -c Release --nologo
  if ($LASTEXITCODE) { throw 'WiX build failed' }
  $msi = (Get-Item setup/WixSetup/bin/Release/MonoDevelop.msi).FullName
  if ($SigningThumbprint) {
    signtool sign /sha1 $SigningThumbprint /fd SHA256 /tr $TimestampUrl /td SHA256 $msi
    if ($LASTEXITCODE) { throw 'Signing failed' }
    signtool verify /pa $msi
    if ($LASTEXITCODE) { throw 'Signature verification failed' }
  }

  # An administrative image extracts the cabinet without registering the product.
  $image = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) "md-msi-$([guid]::NewGuid())")
  try {
    $argsList = "/a `"$msi`" /qn TARGETDIR=`"$($image.FullName)`" /L*v `"$out/extract.log`""
    $process = Start-Process msiexec.exe -WindowStyle Hidden -ArgumentList $argsList -Wait -PassThru
    if ($process.ExitCode) { throw "MSI extraction failed ($($process.ExitCode)). See $out/extract.log" }
    $installedExe = Get-ChildItem $image.FullName -Recurse -Filter MonoDevelop.exe -File
    if (@($installedExe).Count -ne 1) { throw 'Expected one installed launcher' }
    $bin = $installedExe.Directory.FullName
    foreach ($file in 'MonoDevelop.exe','MonoDevelop.Ide.dll','Mono.Posix.dll','monodoc/monodoc.dll','GtkSharp.dll') {
      if ((Get-FileHash "$bin/$file").Hash -ne (Get-FileHash "main/build/bin/$file").Hash) {
        throw "Installed $file differs from the build"
      }
    }
    $gtk = "$bin/gtk3/libgtk-3-0.dll"
    if ((Get-FileHash $gtk).Hash -ne (Get-FileHash 'setup/WixSetup/obj/gtk3/libgtk-3-0.dll').Hash) {
      throw 'GTK runtime differs from the verified archive'
    }
    foreach ($file in '../AddIns','../data','gtk3/share/glib-2.0/schemas/gschemas.compiled') {
      if (!(Test-Path "$bin/$file")) { throw "Missing $file in the MSI" }
    }
  } finally {
    $image.Delete($true)
  }

  $name = "MonoDevelop-NG-$version-Windows-x64.msi"
  Copy-Item $msi "$out/$name" -Force
  $hash = (Get-FileHash "$out/$name" -Algorithm SHA256).Hash.ToLowerInvariant()
  "$hash  $name" | Set-Content "$out/SHA256SUMS.txt" -Encoding ascii
  Write-Host "Verified $out/$name"
} finally {
  Pop-Location
}
