#Requires -Version 7.2
$ErrorActionPreference = 'Stop'
$checker = Join-Path $PSScriptRoot 'Check-WindowsWarnings.ps1'
$directory = [IO.Directory]::CreateTempSubdirectory('monodevelop-warnings-')
$log = Join-Path $directory.FullName 'build.log'
$checks = 0

function Assert-WarningCheck {
  param(
    [string] $Name,
    [string[]] $Warnings,
    [string] $Mode = 'Debug',
    [string[]] $BaseWarnings = @(),
    [int] $ExpectedExit = 0,
    [int] $WarningCount = $Warnings.Count,
    [string] $ExpectedError
  )

  $lines = @(
    if ($Mode -eq 'Restore') { 'Project "MonoDevelop.sln" on node 1 (Restore target(s)).' }
    'Building solution configuration "Debug|Any CPU".'
    $Warnings
    'Build succeeded.'
    $Warnings
    "    $WarningCount Warning(s)"
  )
  Set-Content -LiteralPath $log -Value $lines
  $arguments = @{}
  if ($Mode -ne 'Restore') {
    $arguments.BaseLogPath = Join-Path $directory.FullName 'base.log'
    $arguments.BaseRepoRoot = 'D:/agent/base'
    Set-Content -LiteralPath $arguments.BaseLogPath -Value @(
      'Building solution configuration "Debug|Any CPU".'
      $BaseWarnings -replace 'agent\\repo', 'agent\base'
      'Build succeeded.'
      "    $($BaseWarnings.Count) Warning(s)"
    )
  }
  $actualError = ''
  try {
    $null = & $checker $Mode $log -RepoRoot 'D:/agent/repo' @arguments
  } catch {
    if (-not $ExpectedError -or -not $_.Exception.Message.Contains($ExpectedError)) {
      throw
    }
    $actualError = $_.Exception.Message
  }
  if ($ExpectedError -and -not $actualError) {
    throw "$($Name): Expected error '$ExpectedError'"
  }
  if (-not $ExpectedError -and $LASTEXITCODE -ne $ExpectedExit) {
    throw "$($Name): Expected exit $ExpectedExit, got $LASTEXITCODE"
  }
  $script:checks++
}

try {
  Assert-WarningCheck 'Clean restore' @() -Mode Restore
  $newWarning = '1:2>D:\agent\repo\main\src\Code.cs(12,3): warning CS0168: Unused variable ' +
    '[D:\agent\repo\main\src\App.csproj]'
  Assert-WarningCheck 'New first-party warning' @($newWarning) -ExpectedExit 1

  $movedWarning = 'D:\agent\repo\main\src\Code.cs(80,1): warning CS0168: Unused variable ' +
    '[D:\agent\repo\main\src\App_1x23yz45_wpftmp.csproj]'
  Assert-WarningCheck 'Existing warning with new line and WPF project name' @($movedWarning) -BaseWarnings @($newWarning)
  Assert-WarningCheck 'Increased existing warning' @($movedWarning, $movedWarning) -BaseWarnings @($newWarning) -ExpectedExit 1

  Assert-WarningCheck 'Removed warning' @() -BaseWarnings @($newWarning)
  Assert-WarningCheck 'Different warning with same total' @($newWarning.Replace('Unused variable', 'Different message')) -BaseWarnings @($newWarning) -ExpectedExit 1

  $vendored = 'D:\agent\repo\main\external\Code.cs(3,1): warning CS0168: Unused variable ' +
    '[D:\agent\repo\main\external\Lib.csproj]'
  Assert-WarningCheck 'Vendored warning' @($vendored)

  $assemblyConflict = @(
    'D:\tools\Common.targets(1,2): warning MSB3277: Found conflicts between different versions'
    'D:\tools\Common.targets(1,2): warning MSB3277:     References depend on v1'
  ) | ForEach-Object { "$_ [D:\agent\repo\main\external\Lib.csproj]" }
  Assert-WarningCheck 'MSBuild conflict details' $assemblyConflict -WarningCount 1

  $advisory = "App.csproj : warning NU1903: Package 'Example' 1.0 has a vulnerability, https://example.org/one"
  Assert-WarningCheck 'Repeated advisory' @($advisory, $advisory) -Mode Restore -ExpectedExit 1
  Assert-WarningCheck 'New advisory' @($advisory.Replace('/one', '/two')) -Mode Restore -ExpectedExit 1
  $buildAdvisory = $advisory.Replace('App.csproj', 'D:\agent\repo\main\src\App.csproj')
  Assert-WarningCheck 'Restore advisory repeated during compilation' @($buildAdvisory)
  $feedError = 'NU1900: Feed unavailable'
  Assert-WarningCheck 'Unavailable audit feed' @("NuGet : warning $feedError") -Mode Restore -ExpectedError $feedError
  Assert-WarningCheck 'Incomplete log' @() -WarningCount 1 -ExpectedError 'parsed 0 of 1 warnings'

  foreach ($case in @(
    @{ Mode = 'Debug'; Error = 'Provide -BaseLogPath' }
    @{ Mode = 'Debug'; BaseLogPath = $log; Error = 'must be different files' }
    @{ Mode = 'Restore'; BaseLogPath = $log; Error = 'does not accept a base log' }
  )) {
    $expected = $case.Error
    $case.Remove('Error')
    try {
      $null = & $checker @case -LogPath $log
      throw 'The checker accepted an invalid comparison'
    } catch {
      if (!$_.Exception.Message.Contains($expected)) { throw }
    }
    $checks++
  }
} finally {
  foreach ($name in 'build.log', 'base.log') {
    [IO.File]::Delete((Join-Path $directory.FullName $name))
  }
  $directory.Delete()
}
"Passed $checks warning checker scenarios."
exit 0
