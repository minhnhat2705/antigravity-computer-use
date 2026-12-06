<#
.SYNOPSIS
  Automated verification suite for antigravity-computer-use.
#>
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$skillDir = Join-Path $repoRoot 'skills\computer-use'
$scriptPath = Join-Path $skillDir 'scripts\computer_use.ps1'
$skillMdPath = Join-Path $skillDir 'SKILL.md'
$installPath = Join-Path $repoRoot 'install.ps1'
$uninstallPath = Join-Path $repoRoot 'uninstall.ps1'

$failures = 0

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if ($Condition) {
        Write-Host "[PASS] $Message"
    } else {
        Write-Host "[FAIL] $Message" -ForegroundColor Red
        $script:failures++
    }
}

Write-Host "=== 1. PowerShell Syntax & AST Check ==="
foreach ($f in @($scriptPath, $installPath, $uninstallPath, $PSCommandPath)) {
    $tokens = $null
    $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($f, [ref]$tokens, [ref]$errors) | Out-Null
    Assert-True ($errors.Count -eq 0) "Zero parse errors in $(Split-Path -Leaf $f)"
}

Write-Host "=== 2. SKILL.md Frontmatter & Privacy Check ==="
$skillMd = Get-Content -Path $skillMdPath -Raw -Encoding UTF8
Assert-True ($skillMd -match '(?ms)^---\s+.*?name:\s*computer-use\b.*?description:\s*') "SKILL.md has valid frontmatter"

$leakyPattern = 'C:\\Users\\' + 'david'
$repoFiles = Get-ChildItem -Path $repoRoot -Recurse -File | Where-Object {
    $_.FullName -notmatch '\\\.git\\' -and $_.FullName -ne $PSCommandPath
}
$leaks = @()
foreach ($rf in $repoFiles) {
    $content = Get-Content -Path $rf.FullName -Raw -ErrorAction SilentlyContinue
    if ($content -and $content -match $leakyPattern) {
        $leaks += $rf.FullName
    }
}
Assert-True ($leaks.Count -eq 0) "No personal username/path leaks in repository files"

Write-Host "=== 3. Runtime Action Checks ==="
$actionsJson = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath list-actions | Out-String
$actionsObj = $actionsJson | ConvertFrom-Json
Assert-True ($actionsObj.Count -ge 20 -and ($actionsObj.Actions -contains 'annotate') -and ($actionsObj.Actions -contains 'click-id')) "list-actions returns >= 20 actions including SoM actions"

$screenJson = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath screen-info | Out-String
$screenObj = $screenJson | ConvertFrom-Json
Assert-True ($screenObj.VirtualScreen.Width -gt 0 -and $screenObj.VirtualScreen.Height -gt 0) "screen-info returns valid VirtualScreen ($($screenObj.VirtualScreen.Width)x$($screenObj.VirtualScreen.Height))"

$tmpShot = Join-Path $env:TEMP ("test_cu_shot_" + [guid]::NewGuid().ToString('N') + ".png")
try {
    $shotJson = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath screenshot -OutFile $tmpShot -Grid -MaxWidth 800 | Out-String
    $shotObj = $shotJson | ConvertFrom-Json
    Assert-True ((Test-Path $tmpShot) -and $shotObj.Width -le 800 -and $shotObj.Grid -eq $true) "screenshot -Grid -MaxWidth 800 saved valid PNG ($($shotObj.Width)x$($shotObj.Height))"
} finally {
    if (Test-Path $tmpShot) { Remove-Item -Path $tmpShot -Force -ErrorAction SilentlyContinue }
}

$winJson = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath windows | Out-String
Assert-True ($LASTEXITCODE -eq 0) "windows exits cleanly (code 0)"

$waitJson = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath wait -Ms 30 | Out-String
$waitObj = $waitJson | ConvertFrom-Json
Assert-True ($waitObj.Action -eq 'wait' -and $waitObj.Ms -eq 30) "wait action succeeds"

$tmpLog = Join-Path $env:TEMP ("test_cu_log_" + [guid]::NewGuid().ToString('N') + ".jsonl")
try {
    powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath screen-info -LogFile $tmpLog | Out-Null
    powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath wait -Ms 10 -LogFile $tmpLog | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) "Audit logging option runs without error"
} finally {
    if (Test-Path $tmpLog) { Remove-Item -Path $tmpLog -Force -ErrorAction SilentlyContinue }
}

# Clipboard round-trip (best-effort in restricted sandboxes)
$prevEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
try {
    $priorClip = $null
    try { $priorClip = Get-Clipboard -Raw -ErrorAction Stop } catch {}
    $sentinel = "antigravity-cu-test-" + [guid]::NewGuid().ToString('N')
    $null = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath clipboard-set -Text $sentinel 2>&1
    if ($LASTEXITCODE -eq 0) {
        $clipJson = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath clipboard-get 2>$null | Out-String
        $clipObj = $clipJson | ConvertFrom-Json
        if ($clipObj.Text -eq $sentinel) {
            Write-Host "[PASS] clipboard-set / clipboard-get round-trip succeeded"
        } else {
            Write-Host "[WARN] clipboard-get returned '$($clipObj.Text)' (sandbox may isolate clipboard)"
        }
    } else {
        Write-Host "[WARN] clipboard-set blocked in sandbox (exit $LASTEXITCODE); skipping round-trip"
    }
    if ($null -ne $priorClip) {
        try { Set-Clipboard -Value $priorClip } catch {}
    }
} catch {
    Write-Host "[WARN] clipboard test skipped in sandbox: $($_.Exception.Message)"
} finally {
    $ErrorActionPreference = $prevEap
}

# Error handling test: click-id with non-existent state file must fail cleanly
$errOut = Join-Path $env:TEMP ("test_cu_err_" + [guid]::NewGuid().ToString('N') + ".txt")
$stdOut = Join-Path $env:TEMP ("test_cu_out_" + [guid]::NewGuid().ToString('N') + ".txt")
try {
    $missingState = Join-Path $env:TEMP 'nonexistent_som_state_12345.json'
    $proc = Start-Process -FilePath 'powershell' -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $scriptPath,
        'click-id', '-Id', '999', '-StateFile', $missingState
    ) -Wait -PassThru -NoNewWindow -RedirectStandardOutput $stdOut -RedirectStandardError $errOut
    Assert-True ($proc.ExitCode -ne 0) "click-id fails cleanly when StateFile is missing"
} finally {
    Remove-Item -Path $errOut, $stdOut -Force -ErrorAction SilentlyContinue
}

Write-Host "=== 4. Installer / Uninstaller End-to-End Check ==="
$tmpInstall = Join-Path $env:TEMP ("test_cu_install_" + [guid]::NewGuid().ToString('N'))
try {
    powershell -NoProfile -ExecutionPolicy Bypass -File $installPath -TargetDir $tmpInstall | Out-Null
    $hasMd = Test-Path (Join-Path $tmpInstall 'SKILL.md')
    $hasScript = Test-Path (Join-Path $tmpInstall 'scripts\computer_use.ps1')
    Assert-True ($hasMd -and $hasScript) "install.ps1 installs SKILL.md and scripts/computer_use.ps1"

    powershell -NoProfile -ExecutionPolicy Bypass -File $uninstallPath -TargetDir $tmpInstall | Out-Null
    Assert-True (-not (Test-Path $tmpInstall)) "uninstall.ps1 cleanly removes target directory"
} finally {
    if (Test-Path $tmpInstall) { Remove-Item -Path $tmpInstall -Recurse -Force -ErrorAction SilentlyContinue }
}

if ($failures -gt 0) {
    Write-Host "`nTotal failures: $failures" -ForegroundColor Red
    exit 1
}

Write-Host "`nAll checks passed!" -ForegroundColor Green
exit 0
