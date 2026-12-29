#Requires -Version 7.2
[CmdletBinding()]
param(
  [Parameter(Mandatory, Position = 0)]
  [ValidateSet('Debug', 'Release', 'Restore')]
  [string] $Mode,
  [Parameter(Mandatory, Position = 1)]
  [string[]] $LogPath,
  [string] $RepoRoot = (Split-Path -Parent $PSScriptRoot),
  [string] $NuGetRoot = $env:NUGET_PACKAGES,
  [string] $BaselineDirectory = (Join-Path $PSScriptRoot 'warning-baselines'),
  [switch] $Update
)

$ErrorActionPreference = 'Stop'

function Read-WarningLog([string] $Path) {
  $count = 0
  $correctConfiguration = $false
  $inSummary = $false
  foreach ($rawLine in [IO.File]::ReadAllLines((Convert-Path -LiteralPath $Path))) {
    $line = ($rawLine -replace '^\s*\d+(?::\d+)?>', '').Trim()
    if ($inSummary) {
      if ($line -match '^(\d+) Warning\(s\)$') {
        $expected = [int] $Matches[1]
        if ($count -ne $expected) {
          throw "$($Path): parsed $count of $expected warnings"
        }
        return
      }
      continue
    }
    if ($Mode -eq 'Restore' -and $line -match '\.sln" on node \d+ \(Restore target\(s\)\)\.$') {
      $correctConfiguration = $true
    } elseif ($line -eq "Building solution configuration ""$Mode|Any CPU"".") {
      $correctConfiguration = $true
    }
    if ($line -eq 'Build FAILED.') {
      break
    }
    if ($line -eq 'Build succeeded.') {
      if (-not $correctConfiguration) {
        throw "$Path does not contain the expected $Mode solution invocation"
      }
      $inSummary = $true
      continue
    }
    if ($line -notmatch '^(.*?): warning(?: ([A-Z]+\d+))?: (.*)$') {
      continue
    }
    $source = $Matches[1].Trim() -replace '\(\d+(?:,\d+){0,3}\)$', ''
    $code = if ($Matches[2]) { $Matches[2].ToUpperInvariant() } else { 'UNCODED' }
    $message = $Matches[3]
    # ResolveAssemblyReference prefixes its explanatory lines with the same code.
    if ($code -eq 'MSB3277' -and -not $message.StartsWith('Found conflicts between')) {
      continue
    }
    $project = ''
    $owner = [regex]::Match($message, ' \[([^\[\]]+\.(?:\w*proj|sln))(?:::[^\[\]]+)?\]$', 'IgnoreCase')
    if ($owner.Success) {
      $project = $owner.Groups[1].Value
      $message = $message.Substring(0, $owner.Index)
    }
    $count++
    [pscustomobject] @{ Code = $code; Source = $source; Project = $project; Message = $message }
  }
  throw "$Path has no complete successful MSBuild summary"
}

function Remove-MachinePaths([string] $Value) {
  $Value = $Value.Replace('\', '/')
  foreach ($entry in $pathPrefixes) {
    $Value = $Value -ireplace ([regex]::Escape($entry.Path)), $entry.Replacement
  }
  return $Value
}

function Get-PathKey([string] $Path) {
  if ($Path -match '^(?:[a-z]:/|/)') {
    return $Path.ToLowerInvariant()
  }
  $absolute = [IO.Path]::GetFullPath($Path, $PSScriptRoot)
  return [IO.Path]::GetRelativePath($PSScriptRoot, $absolute).Replace('\', '/').ToLowerInvariant()
}

if ($Update -and $env:CI -eq 'true') {
  throw 'Baseline updates must be reviewed outside CI'
}
if ($Mode -ne 'Restore' -and $LogPath.Count -ne 1) {
  throw 'Provide a single build log for Debug or Release'
}
if (-not $NuGetRoot) {
  $NuGetRoot = Join-Path $HOME '.nuget/packages'
}

$pathPrefixes = @(
  @{ Path = $RepoRoot.Replace('\', '/').TrimEnd('/') + '/'; Replacement = '' }
  @{ Path = $NuGetRoot.Replace('\', '/').TrimEnd('/') + '/'; Replacement = '<nuget>/' }
)
$advisoryCodes = 'NU1901', 'NU1902', 'NU1903', 'NU1904'
$totals = @{}
$current = @{}
$details = @{}
$unavailable = [Collections.Generic.HashSet[string]]::new()

foreach ($path in $LogPath) {
  foreach ($warning in (Read-WarningLog $path)) {
    $code = $warning.Code
    $message = $warning.Message
    $totals[$code]++

    if ($Mode -eq 'Restore') {
      if ($code -in 'NU1900', 'NU1905') {
        [void] $unavailable.Add("$($code): $message")
      }

      if ($code -notin $advisoryCodes) {
        continue
      }

      $package = [regex]::Match($message, "\bPackage '([^']+)'", 'IgnoreCase')
      $advisory = [regex]::Match($message, 'https?://[^\s,\]\)]+', 'IgnoreCase')
      if (-not ($package.Success -and $advisory.Success)) {
        throw "Cannot identify the NuGet advisory in $($code): $message"
      }

      $key = "$($package.Groups[1].Value.ToLowerInvariant()) | $($advisory.Value.TrimEnd('.').ToLowerInvariant())"
      $message = "$($code): $message"
      $code = 'Advisories'
    } else {
      # NuGet can repeat restore advisories from project.assets.json during compilation.
      if ($code -in $advisoryCodes) {
        continue
      }

      $projectPath = if ($warning.Project) { $warning.Project } else { $warning.Source }
      $project = Get-PathKey (Remove-MachinePaths $projectPath)
      # WPF's temporary compile project has a random suffix on each rebuild.
      $project = $project -replace '_[a-z0-9]{8}_wpftmp(?=\.csproj$)', ''

      if (-not $project.StartsWith('main/') -or $project.StartsWith('main/external/')) {
        continue
      }

      $origin = Remove-MachinePaths $warning.Source
      if ($origin -match '^(?:[a-z]:/|/)') {
        $origin = $origin.Split('/')[-1]
      }

      $origin = Get-PathKey $origin
      $message = Remove-MachinePaths $message
      $hash = [Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($message))
      $signature = [Convert]::ToHexString($hash).Substring(0, 16).ToLowerInvariant()
      $key = "$project | $origin | $signature"
    }

    if (-not $current.ContainsKey($code)) {
      $current[$code] = @{}
      $details[$code] = @{}
    }
    if ($Mode -eq 'Restore') {
      $current[$code][$key] = 1
    } else {
      $current[$code][$key]++
    }
    $details[$code][$key] = $message
  }
}

$total = ($totals.Values | Measure-Object -Sum).Sum
$breakdown = ($totals.GetEnumerator() | Sort-Object Value -Descending | ForEach-Object {
  "$($_.Key): $($_.Value)"
}) -join ', '
"$($Mode): $total warnings ($breakdown)"
if ($Mode -eq 'Restore') {
  "$($current['Advisories'].Count) distinct package advisories"
}
if ($unavailable.Count) {
  throw (($unavailable | Sort-Object) -join [Environment]::NewLine)
}

$baselinePath = Join-Path $BaselineDirectory "$($Mode.ToLowerInvariant()).json"
$codes = [string[]] @($current.Keys)
[Array]::Sort($codes, [StringComparer]::Ordinal)

if ($Update) {
  $orderedBaseline = [ordered] @{}
  foreach ($code in $codes) {
    $orderedBaseline[$code] = [ordered] @{}
    $keys = [string[]] @($current[$code].Keys)
    [Array]::Sort($keys, [StringComparer]::Ordinal)

    foreach ($key in $keys) {
      $orderedBaseline[$code][$key] = $current[$code][$key]
    }
  }

  $json = ConvertTo-Json -InputObject $orderedBaseline -Depth 3
  [void] (New-Item -ItemType Directory -Force -Path $BaselineDirectory)

  $json = ($json -replace '\r?\n', "`n") + "`n"
  Set-Content -LiteralPath $baselinePath -Value $json -Encoding utf8NoBOM -NoNewline
  exit 0
}

$baseline = Get-Content -Raw -LiteralPath $baselinePath | ConvertFrom-Json -AsHashtable
$increases = 0
foreach ($code in $codes) {
  foreach ($key in ($current[$code].Keys | Sort-Object)) {
    $count = $current[$code][$key]
    $allowed = if ($baseline.Contains($code)) { [int] $baseline[$code][$key] } else { 0 }
    if ($count -gt $allowed) {
      $increases += $count - $allowed
      "$code $allowed -> $count | $key | $($details[$code][$key])"
    }
  }
}
"$increases new warning occurrences above the $Mode baseline"
exit ([int] ($increases -gt 0))
