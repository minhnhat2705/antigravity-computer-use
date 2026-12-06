# Antigravity Computer Use (Windows)

A zero-dependency **Computer Use** skill for **Google Antigravity** on Windows. Built purely on Windows PowerShell 5.1+, .NET, Win32 APIs, and Windows UI Automation (UIA)—no Python packages, no Node dependencies, and no external binaries required.

## Features

- **Set-of-Marks (SoM) Visual Grounding (`annotate` + `click-id`)**: Captures the screen or target window, overlays numbered bounding boxes (`1..N`) over interactive UIA controls, and exports exact center coordinates plus target window metadata (`TargetHwnd`, `TargetTitle`, `TargetProcess`) to JSON.
- **Semantic UI Automation (`ui-tree`, `find`, `invoke`, `set-value`, `read-text`)**: Inspect controls, trigger `Invoke`/`Toggle`/`SelectionItem`/`ExpandCollapse` patterns, fill inputs via `ValuePattern`, and read text without fragile pixel guessing.
- **Code-Level Safety Guardrails (`policy.json`, `policy-status`, `check-guard`)**:
  - **Process & Window Protection**: Blocks sensitive system/security/password-manager apps (`regedit`, `SecHealthUI`, `Taskmgr`, `KeePass`, `1Password`, `Bitwarden`, `Windows Security`, banking titles) and supports an optional `AllowedProcesses` whitelist.
  - **Dangerous Action Confirmation**: Detects sensitive English & Vietnamese UI keywords (`delete`, `uninstall`, `format`, `send`, `pay`, `transfer`, `password`, `xóa`, `gửi`, `thanh toán`, `chuyển khoản`, `mật khẩu`...) and `DangerousHotkeys` (`Alt+F4`, `Shift+Delete`, `Win+L`, `Win+X`), popping up a TopMost Windows `Yes`/`No` confirmation dialog (or failing closed in `-NonInteractive` / `block` mode).
  - **Read-Only Mode**: `-ReadOnly` or `$env:COMPUTER_USE_READONLY=1` restricts usage to inspection-only actions.
- **Anti-Occlusion & Anti-Misclick Protection**:
  - Uses Win32 `WindowFromPoint` + `GetAncestor` before `click-id` (and `click`/`drag`/`scroll` with `-Title`) to verify no unexpected popup covered the target coordinates—auto-refocusing once if configured or aborting with `OccludedByWindow`.
  - Verifies foreground focus (`GetRootForegroundWindow`) before `type` and `hotkey` when `-Title` / `-TargetPid` is passed.
  - Supports `PrintWindow` (`-UsePrintWindow`) for capturing overlapped background windows cleanly.
- **`unrule` Full-Authority Mode (`unrule`)**:
  - Explicit user-authorized mode (`unrule -Enable -Reason "..."`) that lifts policy/keyword/ReadOnly blocks while enforcing a mandatory **5-Dimension Pre-Action Impact Assessment** (User Impact, Personal & Organizational Interests, System Performance, Computer Security & Integrity, Blast Radius & Fallback).
  - Hardware fail-safe (`Esc` key or cursor at `(0, 0)`) and Windows UAC remain active even under `unrule`.
- **Reliable Window Lifecycle & Multi-Monitor DPI v2**: `windows`, `launch`, `wait-window`, `focus` (`AttachThreadInput`), `window-state`, `close-window`, negative monitor coordinates, `-MaxWidth` scaling, clipboard helpers, and JSONL audit logging (`-LogFile` / `$env:COMPUTER_USE_LOG`).

## Installation

### One-line Global Install (PowerShell)

Installs to `$HOME\.gemini\config\skills\computer-use`:

```powershell
irm https://raw.githubusercontent.com/minhnhat2705/antigravity-computer-use/main/install.ps1 | iex
```

### From Local Clone

```powershell
git clone https://github.com/minhnhat2705/antigravity-computer-use.git
cd antigravity-computer-use

# Global install (default; preserves existing policy.json unless -Force is passed)
.\install.ps1

# Or install into a specific project workspace (.agents\skills\computer-use)
.\install.ps1 -Workspace "C:\path\to\your\project"
```

### Uninstall

```powershell
.\uninstall.ps1
# or for a workspace:
.\uninstall.ps1 -Workspace "C:\path\to\your\project"
```

## Recommended Agent Workflow (Set-of-Marks + Anti-Occlusion)

1. List open windows:
   ```powershell
   .\skills\computer-use\scripts\computer_use.ps1 windows
   ```
2. Focus the target window and generate an annotated Set-of-Marks screenshot (optionally using `-UsePrintWindow`):
   ```powershell
   .\skills\computer-use\scripts\computer_use.ps1 focus -Title "Notepad"
   .\skills\computer-use\scripts\computer_use.ps1 annotate -Title "Notepad" -WindowOnly -UsePrintWindow -OutFile "$env:TEMP\som.png"
   ```
3. Inspect `$env:TEMP\som.png` visually and click or invoke by element ID (anti-occlusion checks run automatically):
   ```powershell
   .\skills\computer-use\scripts\computer_use.ps1 click-id -Id 3
   .\skills\computer-use\scripts\computer_use.ps1 invoke -Id 5 -FallbackClick
   .\skills\computer-use\scripts\computer_use.ps1 set-value -Name "Text Editor" -Title "Notepad" -Text "Hello from Antigravity!"
   ```

## Safety Policy & `unrule` Usage

Edit `policy.json` in your installed skill directory to customize `ConfirmMode` (`popup`, `block`, `off`), `BlockedProcesses`, `BlockedWindowTitles`, `AllowedProcesses`, `DangerousKeywords`, and `DangerousHotkeys`.

```powershell
# Inspect current policy & unrule state
.\skills\computer-use\scripts\computer_use.ps1 policy-status

# Dry-run check before executing an action
.\skills\computer-use\scripts\computer_use.ps1 check-guard -TargetAction click -Title "Notepad" -Name "Delete"

# Enable / check / disable unrule mode (only when explicitly requested by the user)
.\skills\computer-use\scripts\computer_use.ps1 unrule -Enable -Reason "User explicitly granted unrule authority" -DurationMinutes 30
.\skills\computer-use\scripts\computer_use.ps1 unrule -Disable
```

## Action Summary

| Category | Actions |
| :--- | :--- |
| **Discovery & Policy** | `list-actions`, `policy-status`, `check-guard`, `unrule` |
| **Screen & SoM** | `screen-info`, `screenshot`, `annotate` |
| **Window Management** | `windows`, `launch`, `wait-window`, `focus`, `window-state`, `close-window` |
| **UI Automation** | `ui-tree`, `find`, `invoke`, `set-value`, `read-text` |
| **Input & Clipboard** | `move`, `click`, `click-id`, `drag`, `scroll`, `type`, `hotkey`, `clipboard-get`, `clipboard-set`, `wait` |

## Testing

Run the automated test suite on Windows:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/test_computer_use.ps1
```

## Changelog

- **v1.1.0**: Added `policy.json` guardrails (`policy-status`, `check-guard`, popup/block confirmations, ReadOnly mode, process/window blocklist & whitelist), anti-occlusion checks (`WindowFromPoint`, foreground verification, `PrintWindow`), and `unrule` mode with 5-dimension impact assessment.
- **v1.0.0**: Initial release with Set-of-Marks (`annotate`/`click-id`), UI Automation (`ui-tree`, `find`, `invoke`, `set-value`, `read-text`), multi-monitor DPI v2 support, and `Esc` / `(0,0)` fail-safe.

## License

[MIT](./LICENSE)
