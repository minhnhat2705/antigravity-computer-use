# Antigravity Computer Use (Windows)

A zero-dependency **Computer Use** skill for **Google Antigravity** on Windows. Built purely on Windows PowerShell 5.1+, .NET, Win32 APIs, and Windows UI Automation (UIA)—no Python packages, no Node dependencies, and no external binaries required.

## Features

- **Set-of-Marks (SoM) Visual Grounding (`annotate` + `click-id`)**: Captures the screen or target window, overlays numbered bounding boxes (`1..N`) over interactive UIA controls, and exports exact center coordinates to JSON.
- **Semantic UI Automation (`ui-tree`, `find`, `invoke`, `set-value`, `read-text`)**: Inspect controls, trigger `Invoke`/`Toggle`/`SelectionItem`/`ExpandCollapse` patterns, fill inputs via `ValuePattern`, and read text without fragile pixel guessing.
- **Reliable Window Lifecycle (`windows`, `launch`, `wait-window`, `focus`, `window-state`, `close-window`)**: Uses `AttachThreadInput` + `BringWindowToTop` + `SetForegroundWindow` for dependable foreground focus, plus resize/move/maximize/minimize/restore.
- **Multi-Monitor & Per-Monitor DPI v2**: Supports negative monitor coordinates and downscaled screenshots (`-MaxWidth`) while preserving full-resolution screen coordinates.
- **Full Mouse, Keyboard & Clipboard Control**: `move`, `click`, `drag`, `scroll` (vertical & horizontal), Unicode `type` (with optional `-UseClipboard` restore-safe pasting), extended `hotkey` chords, `clipboard-get`/`clipboard-set`.
- **Safety & Auditability**:
  - **Fail-safe**: Immediately aborts mouse/keyboard actions if `Esc` is held down or the cursor is at `(0, 0)`.
  - **Audit trail**: Optional `-LogFile` / `$env:COMPUTER_USE_LOG` JSONL logging (records text length only, never raw typed text).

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

# Global install (default)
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

## Recommended Agent Workflow (Set-of-Marks)

1. List open windows:
   ```powershell
   .\skills\computer-use\scripts\computer_use.ps1 windows
   ```
2. Focus the target window and generate an annotated Set-of-Marks screenshot:
   ```powershell
   .\skills\computer-use\scripts\computer_use.ps1 focus -Title "Notepad"
   .\skills\computer-use\scripts\computer_use.ps1 annotate -Title "Notepad" -WindowOnly -OutFile "$env:TEMP\som.png"
   ```
3. Inspect `$env:TEMP\som.png` visually and click or invoke by element ID:
   ```powershell
   .\skills\computer-use\scripts\computer_use.ps1 click-id -Id 3
   .\skills\computer-use\scripts\computer_use.ps1 invoke -Id 5 -FallbackClick
   .\skills\computer-use\scripts\computer_use.ps1 set-value -Name "Text Editor" -Text "Hello from Antigravity!"
   ```

## Action Summary

| Category | Actions |
| :--- | :--- |
| **Discovery & Screen** | `list-actions`, `screen-info`, `screenshot`, `annotate` |
| **Window Management** | `windows`, `launch`, `wait-window`, `focus`, `window-state`, `close-window` |
| **UI Automation** | `ui-tree`, `find`, `invoke`, `set-value`, `read-text` |
| **Input & Clipboard** | `move`, `click`, `click-id`, `drag`, `scroll`, `type`, `hotkey`, `clipboard-get`, `clipboard-set`, `wait` |

## Testing

Run the automated test suite on Windows:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/test_computer_use.ps1
```

## License

[MIT](./LICENSE)
