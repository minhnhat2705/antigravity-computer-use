---
name: computer-use
description: >-
  Use this skill when the user asks to inspect, navigate, or operate native
  Windows desktop applications (taking screenshots, Set-of-Marks visual
  grounding, reading or invoking UI Automation controls, managing windows,
  clicking, typing text, scrolling, clipboard, or sending keyboard shortcuts).
---

# Windows Computer Use Skill (v1.1)

Inspect and operate native Windows desktop applications using the zero-dependency
PowerShell engine at [computer_use.ps1](./scripts/computer_use.ps1) and
default safety policy at [policy.json](./policy.json).

## Locating the Script

If installed globally (default):

```powershell
$script = Join-Path $HOME ".gemini\config\skills\computer-use\scripts\computer_use.ps1"
```

If installed inside a workspace, check `.agents\skills\computer-use\scripts\computer_use.ps1`.

## When to Use vs. Prefer Alternatives

- **Use this skill** for native Windows desktop apps (Notepad, Excel, File
  Explorer, Settings, Electron/Win32/WPF apps, etc.) where no CLI or API exists.
- **Prefer native tools first** when possible: use the `browser` subagent for
  web pages, and direct CLI/file tools for code, git, or filesystem tasks.

## Core Loop: Look -> Ground (SoM / UIA) -> Act -> Verify

1. **Inspect & Ground First (`windows`, `annotate`, `find`, `read-text`)**:
   - Never click blindly. Start with `windows` to find the target window, then
     run `annotate -Title "..." -WindowOnly` to generate a **Set-of-Marks (SoM)**
     annotated screenshot (`computer_use_annotated.png`) and element map
     (`computer_use_som.json`, which also records `TargetHwnd`, `TargetTitle`,
     and `TargetProcess`).
   - Pass `-UsePrintWindow` with `-WindowOnly` when capturing a window that may
     be overlapped by other windows.
   - Open the annotated `.png` with `read_file` to visually match numbered
     badges (`1..N`) to the UI controls you want.
   - Use `screenshot -Grid` only when an app lacks UIA elements (e.g., custom
     canvas or game UI). Use `-MaxWidth 1280` if you want smaller images.
2. **Prefer Semantic Actions Over Raw Coordinates**:
   - Use `invoke -Id <n>` (or `-Name "..."`) to trigger buttons/toggles/tabs via
     UI Automation, or `click-id -Id <n>` to click a grounded SoM element.
   - Use `set-value -Id <n> -Text "..."` (or `-Name "..."`) to populate text
     inputs directly via `ValuePattern` (or click + select-all + type fallback).
   - Use `read-text -Title "..."` to extract visible UI text without OCR.
3. **Pass `-Title` or `-TargetPid` on Input Actions**:
   - Always pass `-Title "..."` or `-TargetPid <pid>` on `click`, `drag`,
     `scroll`, `type`, and `hotkey` whenever targeting a specific app so
     anti-occlusion and foreground checks protect against stray popups.
4. **Act in Small Steps and Verify**:
   - Perform 1-2 related actions, pause briefly if needed (`wait`), then re-run
     `read-text`, `ui-tree`, `annotate`, or `screenshot` to verify the outcome.

## Safety Guardrails & Policy (`policy.json`)

The script enforces code-level guardrails defined in `policy.json` (override
path with `-PolicyFile` or `$env:COMPUTER_USE_POLICY`):

- **Process & Window Protection**:
  - `BlockedProcesses` (e.g., `regedit`, `mmc`, `SecHealthUI`, `Taskmgr`,
    password managers) and `BlockedWindowTitles` (e.g., `Windows Security`,
    `Registry Editor`, `BitLocker`, banking titles) are blocked on mutating
    actions unless `unrule` mode is active.
  - Optional `AllowedProcesses` whitelist restricts mutating actions strictly
    to listed processes when non-empty.
- **Dangerous Button & Hotkey Confirmation (`ConfirmMode`: `popup` | `block` | `off`)**:
  - Sensitive UI keywords (`DangerousKeywords` in English and Vietnamese, such
    as `delete`, `uninstall`, `format`, `send`, `pay`, `transfer`, `confirm`,
    `password`, `xóa`, `gỡ cài đặt`, `gửi`, `thanh toán`, `chuyển khoản`,
    `xác nhận`, `mật khẩu`) and `DangerousHotkeys` (`Alt+F4`, `Shift+Delete`,
    `Win+L`, `Win+X`) trigger a TopMost Windows confirmation popup (`Yes`/`No`,
    default `No`).
  - In headless or `-NonInteractive` sessions (or when `ConfirmMode = "block"`),
    dangerous actions fail closed (`GuardBlocked`) unless `-ConfirmDangerous` is
    passed after explicit user approval.
- **Read-Only Mode (`-ReadOnly` or `$env:COMPUTER_USE_READONLY=1`)**:
  - Allows inspection (`screen-info`, `screenshot`, `annotate`, `windows`,
    `ui-tree`, `find`, `read-text`, `policy-status`, `check-guard`) while
    blocking all mutating mouse, keyboard, and window actions.
- **Emergency Fail-Safe**:
  - Every mouse/keyboard action aborts immediately if the user holds `Esc` or
    moves the cursor to `(0, 0)` (top-left corner).
- **Audit Logging**:
  - Pass `-LogFile <path>` or set `$env:COMPUTER_USE_LOG` to record a JSONL
    audit trail (logs text length only, never raw typed text).
- **Sandbox Note**:
  - GUI interaction with the live user desktop may require running
    `run_command` with `BypassSandbox: true` if the sandbox isolates the
    desktop session. Try sandboxed first; only bypass if GUI access is blocked.

## Anti-Occlusion & Anti-Misclick Protection

- **Click-time `WindowFromPoint` Verification**:
  - `click-id` (using `TargetHwnd` saved by `annotate`) and `click` / `drag` /
    `scroll` with `-Title` or `-TargetPid` verify that the target window is
    actually topmost at `(X, Y)`.
  - If another window popped up over that point, the script tries once to
    refocus the target window (`AutoRefocusOnOcclusion`). If still covered, it
    aborts with `OccludedByWindow` and names the covering window instead of
    misclicking.
- **Foreground Verification Before Keystrokes**:
  - `type` and `hotkey` with `-Title` or `-TargetPid` verify that the target
    window owns foreground focus (`GetRootForegroundWindow`), refocusing once if
    needed and aborting with `FocusMismatch` if focus could not be restored.
- **Handling `OccludedByWindow` or `FocusMismatch`**:
  - Run `windows` or `screenshot` to see what popped up, handle or close the
    blocking popup if appropriate (or ask the user), re-`focus` and
    re-`annotate`, then retry. Never blindly pass `-IgnoreOcclusion` unless
    intentionally operating an overlay/child popup.

## `unrule` Mode (Full-Authority & Deep Impact Assessment)

**Strict Activation Rule**:
- `unrule` MUST **ONLY** be activated when the user explicitly issues the
  `unrule` keyword or asks to grant full authority. The AI must **NEVER**
  self-activate `unrule` on its own initiative.
- Activate with:
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File $script unrule -Enable -Reason "<user's explicit request>"
  ```
- Deactivate when the task finishes (or if the user revokes it) with:
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File $script unrule -Disable
  ```

**Mandatory 5-Dimension Pre-Action Impact Assessment**:
When `unrule` is active, policy/keyword/ReadOnly blocks are lifted so the AI can
operate freely, **AND the AI MUST think more carefully and broadly before every
consequential action** across all 5 dimensions:

1. **User Impact**: Is the action reversible? Could it cause data loss,
   unwanted deletions, accidental messages/submissions, or disrupt active user
   work?
2. **Personal & Organizational Interests**: Could it expose credentials,
   private files, confidential company data, trigger financial charges, or
   violate organizational/legal policies?
3. **System Performance**: Could it cause heavy CPU/RAM/disk load, freeze
   critical applications, or terminate unsaved work?
4. **Computer Security & Integrity**: Could it weaken firewall/antivirus/access
   controls, alter registry or system files, or execute unverified scripts or
   binaries?
5. **Blast Radius & Fallback**: What is the worst-case failure mode (e.g., UI
   lag, sudden popup, mis-focus), and what is the concrete recovery plan
   (`Ctrl+Z`, backup, undo)?

Under `unrule`, briefly synthesize this 5-dimension assessment before executing
consequential steps. If the assessment reveals severe, irreversible harm not
clearly intended by the user, **halt and confirm with the user anyway**.
Hardware fail-safe (`Esc` / `(0, 0)`) and Windows UAC protections remain active
at all times.

## Command Reference

Invoke all actions via Windows PowerShell:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File $script <Action> [Options]
```

### Policy, Guard & `unrule`

- `list-actions`: Print version and all supported actions as JSON.
- `policy-status [-PolicyFile <path>] [-UnruleFile <path>]`: Inspect active policy settings, rule counts, and `unrule` status.
- `check-guard -TargetAction <act> [-Title <str>] [-ProcessName <str>] [-Name <str>] [-Keys <str>] [-ReadOnly] [-Unrule]`: Dry-run policy evaluation without executing input.
- `unrule [-Enable -Reason <str> [-DurationMinutes 30] | -Disable] [-UnruleFile <path>]`: Inspect, enable, or disable `unrule` mode.

### Perception & Set-of-Marks (SoM)

- `screen-info`: Virtual screen bounds, per-monitor coordinates, and cursor position.
- `screenshot [-OutFile <path>] [-WindowOnly] [-UsePrintWindow] [-X <int> -Y <int> -Width <int> -Height <int>] [-Grid] [-GridStep 100] [-MaxWidth <int>]`: Capture screen, region, or foreground/target window.
- `annotate [-Title <str> | -TargetPid <int>] [-WindowOnly] [-UsePrintWindow] [-AllControls] [-OutFile <path>] [-StateFile <path>] [-MaxWidth <int>] [-MaxDepth 6] [-MaxNodes 80]`: Draw numbered SoM boxes on screenshot and save element map JSON.

### Window Management

- `windows`: List visible top-level windows (`Hwnd`, `Pid`, `Process`, `Title`, bounds, `Minimized`).
- `launch -App <exe> [-AppArgs <str>] [-WorkingDir <dir>]`: Launch an application and return its `Pid`.
- `wait-window -Title <str> [-TimeoutMs 10000] [-PollMs 250]`: Wait for a window to appear.
- `focus -Title <str> | -TargetPid <int>`: Restore if minimized and bring reliably to foreground.
- `window-state [-Title <str> | -TargetPid <int>] [-State maximize|minimize|restore] [-X <int> -Y <int> -Width <int> -Height <int>]`: Change state or move/resize window.
- `close-window -Title <str> | -TargetPid <int>`: Request polite window close (`WM_CLOSE`).

### UI Automation (Semantic)

- `ui-tree [-Title <str> | -TargetPid <int>] [-MaxDepth 6] [-MaxNodes 80]`: Inspect visible UIA hierarchy and center coordinates.
- `find -Name <str> [-ControlType <type>] [-Title <str> | -TargetPid <int>]`: Search controls by name/`AutomationId` and list supported patterns.
- `invoke [-Id <int> | -Name <str>] [-ControlType <type>] [-Title <str>] [-StateFile <path>] [-FallbackClick]`: Trigger `Invoke`, `Toggle`, `SelectionItem`, or `ExpandCollapse` pattern.
- `set-value [-Id <int> | -Name <str>] -Text <str> [-Title <str>] [-StateFile <path>] [-UseClipboard]`: Set text box value via `ValuePattern` or click+type fallback.
- `read-text [-Title <str> | -TargetPid <int>] [-MaxDepth 6] [-MaxNodes 80]`: Extract visible text from the target window.

### Mouse, Keyboard & Clipboard

- `move -X <int> -Y <int>`: Move cursor (supports negative multi-monitor coordinates).
- `click [-X <int> -Y <int>] [-Title <str> | -TargetPid <int>] [-Button left|right|middle] [-Double] [-IgnoreOcclusion] [-ConfirmDangerous]`: Click at coordinates or current cursor position.
- `click-id -Id <int> [-Button left|right|middle] [-Double] [-StateFile <path>] [-IgnoreOcclusion] [-ConfirmDangerous]`: Click element ID from last `annotate` with occlusion check.
- `drag -X <int> -Y <int> -ToX <int> -ToY <int> [-Title <str> | -TargetPid <int>]`: Smooth drag from start to end coordinates.
- `scroll [-X <int> -Y <int>] [-Title <str> | -TargetPid <int>] [-Delta -3] [-Horizontal]`: Vertical or horizontal scroll wheel.
- `type -Text <str> [-Title <str> | -TargetPid <int>] [-UseClipboard]`: Type Unicode text (or paste via clipboard while preserving prior clipboard contents).
- `hotkey -Keys <chord> [-Repeat 1] [-Title <str> | -TargetPid <int>] [-ConfirmDangerous]`: Send key chord (e.g. `Ctrl+S`, `Alt+Tab`, `Ctrl+Shift+Esc`, `Win+R`, `Enter`, `F5`, `VolumeUp`).
- `clipboard-get` / `clipboard-set -Text <str>`: Read or write clipboard text.
- `wait -Ms <int>`: Sleep for specified milliseconds.
