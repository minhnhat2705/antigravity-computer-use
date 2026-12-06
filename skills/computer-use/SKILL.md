---
name: computer-use
description: >-
  Use this skill when the user asks to inspect, navigate, or operate native
  Windows desktop applications (taking screenshots, Set-of-Marks visual
  grounding, reading or invoking UI Automation controls, managing windows,
  clicking, typing text, scrolling, clipboard, or sending keyboard shortcuts).
---

# Windows Computer Use Skill

Inspect and operate native Windows desktop applications using the zero-dependency
PowerShell engine at [computer_use.ps1](./scripts/computer_use.ps1).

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
     (`computer_use_som.json`).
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
3. **Focus Before Keyboard Input**:
   - Always `focus -Title "..."` (or `-TargetPid`) or `wait-window -Title "..."`
     after `launch` before sending `type` or `hotkey`.
4. **Act in Small Steps and Verify**:
   - Perform 1-2 related actions, pause briefly if needed (`wait`), then re-run
     `read-text`, `ui-tree`, `annotate`, or `screenshot` to verify the outcome.

## Safety & Guardrails

- **Emergency Fail-Safe**: Every mouse/keyboard action aborts immediately if
  the user holds `Esc` or moves the cursor to `(0, 0)` (top-left corner).
- **Confirm High-Impact Actions**: Always ask the user before clicking
  destructive actions (delete, uninstall, format), sending messages/emails,
  submitting financial transactions, changing security settings, or entering
  passwords/credentials.
- **Audit Logging**: Pass `-LogFile <path>` or set `$env:COMPUTER_USE_LOG` to
  record a JSONL audit trail (logs text length only, never raw typed text).
- **Sandbox Note**: GUI interaction with the live user desktop may require
  running `run_command` with `BypassSandbox: true` if the sandbox isolates the
  desktop session. Try sandboxed first; only bypass if GUI access is blocked.

## Command Reference

Invoke all actions via Windows PowerShell:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File $script <Action> [Options]
```

### Perception & Set-of-Marks (SoM)

- `list-actions`: Print all supported actions as JSON.
- `screen-info`: Virtual screen bounds, per-monitor coordinates, and cursor position.
- `screenshot [-OutFile <path>] [-WindowOnly] [-X <int> -Y <int> -Width <int> -Height <int>] [-Grid] [-GridStep 100] [-MaxWidth <int>]`: Capture screen, region, or foreground/target window.
- `annotate [-Title <str> | -TargetPid <int>] [-WindowOnly] [-AllControls] [-OutFile <path>] [-StateFile <path>] [-MaxWidth <int>] [-MaxDepth 6] [-MaxNodes 80]`: Draw numbered SoM boxes on screenshot and save element map JSON.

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
- `click [-X <int> -Y <int>] [-Button left|right|middle] [-Double]`: Click at coordinates or current cursor position.
- `click-id -Id <int> [-Button left|right|middle] [-Double] [-StateFile <path>]`: Click element ID from last `annotate`.
- `drag -X <int> -Y <int> -ToX <int> -ToY <int>`: Smooth drag from start to end coordinates.
- `scroll [-X <int> -Y <int>] [-Delta -3] [-Horizontal]`: Vertical or horizontal scroll wheel.
- `type -Text <str> [-UseClipboard]`: Type Unicode text (or paste via clipboard while preserving prior clipboard contents).
- `hotkey -Keys <chord> [-Repeat 1]`: Send key chord (e.g. `Ctrl+S`, `Alt+Tab`, `Ctrl+Shift+Esc`, `Win+R`, `Enter`, `F5`, `VolumeUp`).
- `clipboard-get` / `clipboard-set -Text <str>`: Read or write clipboard text.
- `wait -Ms <int>`: Sleep for specified milliseconds.
