<#
.SYNOPSIS
  Uninstall the Antigravity Windows Computer Use skill.
#>
[CmdletBinding()]
param(
    [string]$Workspace = '',
    [string]$TargetDir = ''
)

$ErrorActionPreference = 'Stop'

if (-not [string]::IsNullOrWhiteSpace($TargetDir)) {
    $dest = $TargetDir
} elseif (-not [string]::IsNullOrWhiteSpace($Workspace)) {
    $dest = Join-Path $Workspace '.agents\skills\computer-use'
} else {
    $dest = Join-Path $HOME '.gemini\config\skills\computer-use'
}

if (Test-Path $dest) {
    Remove-Item -Path $dest -Recurse -Force
    Write-Host "Removed computer-use skill from: $dest"
} else {
    Write-Host "No computer-use skill found at: $dest"
}
