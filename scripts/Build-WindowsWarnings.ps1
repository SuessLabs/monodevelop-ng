#Requires -Version 7.2
[CmdletBinding()]
param(
  [Parameter(Mandatory)]
  [ValidateSet('Debug', 'Release', 'ReleaseWin32')]
  [string] $Configuration,
  [Parameter(Mandatory)]
  [string] $LogDirectory,
  [string] $BaseRoot
)

$ErrorActionPreference = 'Stop'
$msbuild = (Get-Command MSBuild.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if (!$msbuild) {
  $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
  if (Test-Path -LiteralPath $vswhere) {
    $msbuild = & $vswhere -latest -products * -prerelease -requires Microsoft.Component.MSBuild `
      -find 'MSBuild\**\Bin\amd64\MSBuild.exe' | Select-Object -First 1
  }
  if (!$msbuild) {
    throw 'MSBuild.exe was not found. Install Visual Studio 2022 or later with MSBuild or use a Visual Studio Developer PowerShell.'
  }
}
Write-Host "Using MSBuild: $msbuild"
$logs = (New-Item -ItemType Directory -Force $LogDirectory).FullName
$root = Split-Path -Parent $PSScriptRoot
if ($BaseRoot) {
  # Older revisions rely on a machine-wide Mono installation. Supply the same
  # references in the disposable worktree so the compiler inputs are comparable.
  $references = 'main/msbuild/WindowsMonoReferences.targets'
  if (!(Test-Path "$BaseRoot/$references")) {
    Copy-Item "$root/$references" "$BaseRoot/$references"
    $targets = "$BaseRoot/main/Directory.Build.targets"
    (Get-Content -Raw $targets).Replace('</Project>', '<Import Project="msbuild\WindowsMonoReferences.targets" /></Project>') |
      Set-Content $targets
  }
  $root = $BaseRoot
}

$common = @('main/MonoDevelop.sln', '/nologo', '/m:1', '/nr:false',
  "/p:Configuration=$Configuration", '/p:Platform=Any CPU', '/clp:ErrorsOnly;Summary')
Push-Location $root
try {
  & $msbuild @common /t:Restore /p:RestorePackagesConfig=true /p:RestoreForceEvaluate=true `
    "/p:NuGetAudit=$(!$BaseRoot)" /p:NuGetAuditMode=all /p:NuGetAuditLevel=low `
    "/flp:LogFile=$logs/restore.log;Verbosity=normal" "/bl:$logs/restore.binlog;ProjectImports=None"
  if ($LASTEXITCODE) { exit $LASTEXITCODE }

  Push-Location main/external/fsharpbinding
  try {
    ./.paket/paket.bootstrapper.exe
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
    ./.paket/paket.exe restore
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
  } finally {
    Pop-Location
  }

  & $msbuild @common /t:Rebuild /p:UseSharedCompilation=false /p:RestorePackages=false `
    /p:SkipGtkInstall=true /p:RARResolveFromGAC=false `
    "/flp:LogFile=$logs/build.log;Verbosity=normal" "/bl:$logs/build.binlog;ProjectImports=None"
  exit $LASTEXITCODE
} finally {
  Pop-Location
}
