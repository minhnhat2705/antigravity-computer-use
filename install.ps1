<#
.SYNOPSIS
  Install the Antigravity Windows Computer Use skill.
.DESCRIPTION
  Installs into the global Antigravity skills folder by default:
    $HOME\.gemini\config\skills\computer-use
  Or into a specific workspace (.agents\skills\computer-use) or custom -TargetDir.
  Preserves existing policy.json unless -Force is specified.
  Works both from a cloned repository and via remote execution:
    irm https://raw.githubusercontent.com/minhnhat2705/antigravity-computer-use/main/install.ps1 | iex
#>
[CmdletBinding()]
param(
    [string]$Workspace = '',
    [string]$TargetDir = '',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

$repoRawBase = 'https://raw.githubusercontent.com/minhnhat2705/antigravity-computer-use/main/skills/computer-use'

if (-not [string]::IsNullOrWhiteSpace($TargetDir)) {
    $dest = $TargetDir
} elseif (-not [string]::IsNullOrWhiteSpace($Workspace)) {
    $dest = Join-Path $Workspace '.agents\skills\computer-use'
} else {
    $dest = Join-Path $HOME '.gemini\config\skills\computer-use'
}

$scriptsDest = Join-Path $dest 'scripts'
New-Item -ItemType Directory -Path $scriptsDest -Force | Out-Null

$localSource = ''
if ($PSScriptRoot) {
    $candidate = Join-Path $PSScriptRoot 'skills\computer-use'
    if (Test-Path (Join-Path $candidate 'SKILL.md')) {
        $localSource = $candidate
    }
}

$skillDest = Join-Path $dest 'SKILL.md'
$policyDest = Join-Path $dest 'policy.json'
$ps1Dest = Join-Path $scriptsDest 'computer_use.ps1'

$writePolicy = $Force -or (-not (Test-Path $policyDest))

if (-not [string]::IsNullOrWhiteSpace($localSource)) {
    Copy-Item -Path (Join-Path $localSource 'SKILL.md') -Destination $skillDest -Force
    Copy-Item -Path (Join-Path $localSource 'scripts\computer_use.ps1') -Destination $ps1Dest -Force
    $localPolicy = Join-Path $localSource 'policy.json'
    if ($writePolicy -and (Test-Path $localPolicy)) {
        Copy-Item -Path $localPolicy -Destination $policyDest -Force
    }
    Write-Host "Installed computer-use skill from local source to: $dest"
} else {
    Write-Host "Downloading computer-use skill from GitHub..."
    Invoke-WebRequest -Uri "$repoRawBase/SKILL.md" -OutFile $skillDest -UseBasicParsing
    Invoke-WebRequest -Uri "$repoRawBase/scripts/computer_use.ps1" -OutFile $ps1Dest -UseBasicParsing
    if ($writePolicy) {
        Invoke-WebRequest -Uri "$repoRawBase/policy.json" -OutFile $policyDest -UseBasicParsing
    }
    Write-Host "Installed computer-use skill from GitHub to: $dest"
}

Write-Host "  SKILL.md    : $skillDest"
Write-Host "  policy.json : $policyDest$(if (-not $writePolicy) { ' (preserved existing)' })"
Write-Host "  Script      : $ps1Dest"
Write-Host "Done. Start a new Antigravity conversation to load the skill."
