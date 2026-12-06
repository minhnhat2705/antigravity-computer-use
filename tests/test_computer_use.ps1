<#
.SYNOPSIS
  Automated verification suite for antigravity-computer-use (v1.1.0).
#>
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$skillDir = Join-Path $repoRoot 'skills\computer-use'
$scriptPath = Join-Path $skillDir 'scripts\computer_use.ps1'
$skillMdPath = Join-Path $skillDir 'SKILL.md'
$policyPath = Join-Path $skillDir 'policy.json'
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

function Invoke-ScriptExpectFail {
    param([string[]]$ScriptArgs)
    $errOut = Join-Path $env:TEMP ("test_cu_err_" + [guid]::NewGuid().ToString('N') + ".txt")
    $stdOut = Join-Path $env:TEMP ("test_cu_out_" + [guid]::NewGuid().ToString('N') + ".txt")
    try {
        $allArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $scriptPath) + $ScriptArgs
        $proc = Start-Process -FilePath 'powershell' -ArgumentList $allArgs -Wait -PassThru -NoNewWindow -RedirectStandardOutput $stdOut -RedirectStandardError $errOut
        return @{ ExitCode = $proc.ExitCode; StdErr = (Get-Content $errOut -Raw -ErrorAction SilentlyContinue); StdOut = (Get-Content $stdOut -Raw -ErrorAction SilentlyContinue) }
    } finally {
        Remove-Item -Path $errOut, $stdOut -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "=== 1. PowerShell Syntax & AST Check ==="
foreach ($f in @($scriptPath, $installPath, $uninstallPath, $PSCommandPath)) {
    $tokens = $null
    $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($f, [ref]$tokens, [ref]$errors) | Out-Null
    Assert-True ($errors.Count -eq 0) "Zero parse errors in $(Split-Path -Leaf $f)"
}

Write-Host "=== 2. policy.json, SKILL.md & Privacy Check ==="
Assert-True (Test-Path $policyPath) "policy.json exists"
$policyObj = Get-Content -Path $policyPath -Raw -Encoding UTF8 | ConvertFrom-Json
Assert-True (
    $policyObj.ConfirmMode -eq 'popup' -and
    $policyObj.RequireOcclusionCheck -eq $true -and
    $policyObj.BlockedProcesses.Count -ge 5 -and
    $policyObj.BlockedWindowTitles.Count -ge 5 -and
    $policyObj.DangerousKeywords.Count -ge 20 -and
    $policyObj.DangerousHotkeys.Count -ge 4
) "policy.json has valid v1.1 schema and rules"

$skillMd = Get-Content -Path $skillMdPath -Raw -Encoding UTF8
Assert-True ($skillMd -match '(?ms)^---\s+.*?name:\s*computer-use\b.*?description:\s*') "SKILL.md has valid frontmatter"
Assert-True ($skillMd -match 'unrule' -and $skillMd -match 'User Impact' -and $skillMd -match 'Blast Radius') "SKILL.md documents unrule mode and 5-dimension impact checklist"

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

Write-Host "=== 3. Runtime Action & Perception Checks ==="
$actionsJson = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath list-actions | Out-String
$actionsObj = $actionsJson | ConvertFrom-Json
Assert-True (
    $actionsObj.Count -ge 28 -and
    ($actionsObj.Actions -contains 'annotate') -and
    ($actionsObj.Actions -contains 'click-id') -and
    ($actionsObj.Actions -contains 'policy-status') -and
    ($actionsObj.Actions -contains 'check-guard') -and
    ($actionsObj.Actions -contains 'unrule')
) "list-actions returns >= 28 actions including v1.1 policy/unrule actions"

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

$null = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath windows | Out-String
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

Write-Host "=== 4. Safety Guardrail & unrule Tests ==="
$tmpUnrule = Join-Path $env:TEMP ("test_cu_unrule_" + [guid]::NewGuid().ToString('N') + ".json")
try {
    $psStatus = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath policy-status -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    Assert-True ($psStatus.ConfirmMode -eq 'popup' -and $psStatus.RequireOcclusionCheck -eq $true -and $psStatus.UnruleActive -eq $false) "policy-status reports expected defaults and inactive unrule"

    $gSafe = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath check-guard -TargetAction click -Title "Notepad" -ProcessName "notepad" -Name "OK" -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    Assert-True ($gSafe.Allowed -eq $true -and $gSafe.RequiresConfirmation -eq $false) "check-guard allows safe Notepad OK click"

    $gDangerEn = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath check-guard -TargetAction click -Title "Explorer" -ProcessName "explorer" -Name "Delete Permanently" -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    Assert-True ($gDangerEn.RequiresConfirmation -eq $true -and $gDangerEn.GuardType -eq 'DangerousKeyword') "check-guard flags English dangerous keyword"

    # Load a non-ASCII Vietnamese keyword from UTF-8 policy.json at runtime so this .ps1 stays pure ASCII
    $viKeyword = $policyObj.DangerousKeywords | Where-Object { $_ -match '[^\x00-\x7F]' } | Select-Object -First 1
    $gDangerVi = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath check-guard -TargetAction invoke -Title "Confirm Dialog" -ProcessName "app" -Name $viKeyword -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    Assert-True ($gDangerVi.RequiresConfirmation -eq $true -and $gDangerVi.GuardType -eq 'DangerousKeyword') "check-guard flags Vietnamese dangerous keyword from policy.json"

    $gHotkey1 = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath check-guard -TargetAction hotkey -Keys "Alt+F4" -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    $gHotkey2 = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath check-guard -TargetAction hotkey -Keys "Shift+Del" -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    Assert-True ($gHotkey1.RequiresConfirmation -eq $true -and $gHotkey1.GuardType -eq 'DangerousHotkey' -and $gHotkey2.RequiresConfirmation -eq $true) "check-guard flags dangerous hotkeys (Alt+F4, Shift+Del)"

    $gProc = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath check-guard -TargetAction click -Title "Registry Editor" -ProcessName "regedit" -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    Assert-True ($gProc.Allowed -eq $false -and $gProc.GuardType -eq 'BlockedProcess') "check-guard blocks regedit process"

    $gTitle = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath check-guard -TargetAction click -Title "Windows Security" -ProcessName "ApplicationFrameHost" -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    Assert-True ($gTitle.Allowed -eq $false -and $gTitle.GuardType -eq 'BlockedWindowTitle') "check-guard blocks Windows Security window title"

    $gRoClick = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath check-guard -TargetAction click -Title "Notepad" -ReadOnly -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    $gRoRead = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath check-guard -TargetAction screen-info -ReadOnly -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    Assert-True ($gRoClick.Allowed -eq $false -and $gRoClick.GuardType -eq 'ReadOnly' -and $gRoRead.Allowed -eq $true) "ReadOnly blocks click while allowing screen-info"

    # Fail-closed check: non-interactive dangerous hotkey must be blocked before SendInput
    $hkBlock = Invoke-ScriptExpectFail -ScriptArgs @('hotkey', '-Keys', 'Alt+F4', '-NonInteractive', '-UnruleFile', $tmpUnrule)
    Assert-True ($hkBlock.ExitCode -ne 0 -and ($hkBlock.StdErr -match 'GuardBlocked')) "Non-interactive dangerous hotkey fails closed with GuardBlocked"

    # Error handling test: click-id with non-existent state file must fail cleanly
    $missingState = Join-Path $env:TEMP 'nonexistent_som_state_12345.json'
    $cidFail = Invoke-ScriptExpectFail -ScriptArgs @('click-id', '-Id', '999', '-StateFile', $missingState, '-UnruleFile', $tmpUnrule)
    Assert-True ($cidFail.ExitCode -ne 0) "click-id fails cleanly when StateFile is missing"

    # unrule lifecycle tests
    $u0 = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath unrule -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    Assert-True ($u0.Active -eq $false) "unrule is initially inactive"

    $uOn = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath unrule -Enable -Reason "Unit test full authority" -DurationMinutes 5 -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    Assert-True ($uOn.Active -eq $true -and $uOn.ImpactChecklist.Count -eq 5) "unrule -Enable activates session and returns 5-dimension checklist"

    $gUnrule1 = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath check-guard -TargetAction click -Title "Registry Editor" -ProcessName "regedit" -Name "Delete" -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    Assert-True ($gUnrule1.UnruleActive -eq $true -and $gUnrule1.Allowed -eq $true -and $gUnrule1.RequiresConfirmation -eq $false) "check-guard respects active unrule session"

    $uOff = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath unrule -Disable -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    $gAfterOff = powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath check-guard -TargetAction click -Title "Registry Editor" -ProcessName "regedit" -UnruleFile $tmpUnrule | Out-String | ConvertFrom-Json
    Assert-True ($uOff.Active -eq $false -and $gAfterOff.Allowed -eq $false) "unrule -Disable restores policy guardrails"
} finally {
    if (Test-Path $tmpUnrule) { Remove-Item -Path $tmpUnrule -Force -ErrorAction SilentlyContinue }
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

Write-Host "=== 5. Installer / Uninstaller End-to-End Check ==="
$tmpInstall = Join-Path $env:TEMP ("test_cu_install_" + [guid]::NewGuid().ToString('N'))
try {
    powershell -NoProfile -ExecutionPolicy Bypass -File $installPath -TargetDir $tmpInstall | Out-Null
    $hasMd = Test-Path (Join-Path $tmpInstall 'SKILL.md')
    $hasPolicy = Test-Path (Join-Path $tmpInstall 'policy.json')
    $hasScript = Test-Path (Join-Path $tmpInstall 'scripts\computer_use.ps1')
    Assert-True ($hasMd -and $hasPolicy -and $hasScript) "install.ps1 installs SKILL.md, policy.json, and scripts/computer_use.ps1"

    # Verify policy.json preservation without -Force and overwrite with -Force
    $installedPolicy = Join-Path $tmpInstall 'policy.json'
    Set-Content -Path $installedPolicy -Value '{"CustomMarker":true}' -Encoding UTF8
    powershell -NoProfile -ExecutionPolicy Bypass -File $installPath -TargetDir $tmpInstall | Out-Null
    $preserved = (Get-Content -Path $installedPolicy -Raw -Encoding UTF8) -match 'CustomMarker'
    Assert-True $preserved "install.ps1 preserves existing policy.json without -Force"

    powershell -NoProfile -ExecutionPolicy Bypass -File $installPath -TargetDir $tmpInstall -Force | Out-Null
    $overwritten = (Get-Content -Path $installedPolicy -Raw -Encoding UTF8) -match 'ConfirmMode'
    Assert-True $overwritten "install.ps1 -Force refreshes policy.json"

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
