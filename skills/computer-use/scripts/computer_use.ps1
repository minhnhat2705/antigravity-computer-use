<#
.SYNOPSIS
  Zero-dependency Windows Computer Use engine for Google Antigravity (v1.1.0).
.DESCRIPTION
  Provides DPI-aware screen capture, Set-of-Marks (SoM) visual grounding,
  Windows UI Automation inspection/invocation, reliable window management,
  anti-occlusion & foreground verification, policy guardrails (app blocklist/
  whitelist, dangerous keyword/hotkey confirmation, ReadOnly mode, unrule mode),
  clipboard helpers, mouse/keyboard SendInput control, and JSONL audit logging.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet(
        'list-actions',
        'policy-status',
        'check-guard',
        'unrule',
        'screen-info',
        'screenshot',
        'annotate',
        'windows',
        'focus',
        'launch',
        'window-state',
        'wait-window',
        'close-window',
        'ui-tree',
        'find',
        'invoke',
        'set-value',
        'read-text',
        'move',
        'click',
        'click-id',
        'drag',
        'scroll',
        'type',
        'hotkey',
        'clipboard-get',
        'clipboard-set',
        'wait'
    )]
    [string]$Action,

    [Nullable[int]]$X = $null,
    [Nullable[int]]$Y = $null,
    [Nullable[int]]$ToX = $null,
    [Nullable[int]]$ToY = $null,
    [Nullable[int]]$Width = $null,
    [Nullable[int]]$Height = $null,
    [Nullable[int]]$Id = $null,

    [ValidateSet('left', 'right', 'middle')]
    [string]$Button = 'left',
    [switch]$Double,
    [int]$Delta = -3,
    [switch]$Horizontal,

    [string]$Text = '',
    [string]$Keys = '',
    [int]$Repeat = 1,
    [switch]$UseClipboard,

    [string]$OutFile = '',
    [string]$StateFile = '',
    [switch]$Grid,
    [int]$GridStep = 100,
    [switch]$WindowOnly,
    [switch]$UsePrintWindow,
    [int]$MaxWidth = 0,
    [switch]$AllControls,

    [string]$Title = '',
    [int]$TargetPid = 0,
    [string]$Name = '',
    [string]$ControlType = '',
    [switch]$FallbackClick,

    [string]$App = '',
    [string]$AppArgs = '',
    [string]$WorkingDir = '',
    [ValidateSet('', 'maximize', 'minimize', 'restore')]
    [string]$State = '',
    [int]$TimeoutMs = 10000,
    [int]$PollMs = 250,

    [int]$MaxDepth = 6,
    [int]$MaxNodes = 80,
    [int]$Ms = 500,
    [string]$LogFile = '',

    [string]$PolicyFile = '',
    [string]$UnruleFile = '',
    [switch]$ReadOnly,
    [switch]$NonInteractive,
    [switch]$ConfirmDangerous,
    [switch]$Unrule,
    [switch]$Enable,
    [switch]$Disable,
    [string]$Reason = '',
    [int]$DurationMinutes = 30,
    [switch]$IgnoreOcclusion,
    [switch]$NoRefocus,
    [string]$TargetAction = '',
    [string]$ProcessName = ''
)

$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

if (-not ('ComputerUseNative' -as [type])) {
    Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public static class ComputerUseNative
{
    [DllImport("user32.dll")]
    public static extern bool SetProcessDPIAware();

    [DllImport("user32.dll")]
    public static extern bool SetProcessDpiAwarenessContext(IntPtr dpiContext);

    [DllImport("user32.dll")]
    public static extern bool SetCursorPos(int X, int Y);

    [DllImport("user32.dll")]
    public static extern bool GetCursorPos(out POINT lpPoint);

    [DllImport("user32.dll")]
    public static extern short GetAsyncKeyState(int vKey);

    [DllImport("user32.dll", SetLastError = true)]
    public static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool BringWindowToTop(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    public static extern bool MoveWindow(IntPtr hWnd, int X, int Y, int nWidth, int nHeight, bool bRepaint);

    [DllImport("user32.dll")]
    public static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool IsIconic(IntPtr hWnd);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll")]
    public static extern int GetWindowTextLength(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    [DllImport("user32.dll")]
    public static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);

    [DllImport("kernel32.dll")]
    public static extern uint GetCurrentThreadId();

    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("user32.dll")]
    public static extern IntPtr WindowFromPoint(POINT Point);

    [DllImport("user32.dll")]
    public static extern IntPtr GetAncestor(IntPtr hwnd, uint gaFlags);

    [DllImport("user32.dll")]
    public static extern bool PrintWindow(IntPtr hwnd, IntPtr hdcBlt, uint nFlags);

    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X; public int Y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct INPUT
    {
        public uint type;
        public InputUnion U;
    }

    [StructLayout(LayoutKind.Explicit)]
    public struct InputUnion
    {
        [FieldOffset(0)] public MOUSEINPUT mi;
        [FieldOffset(0)] public KEYBDINPUT ki;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSEINPUT
    {
        public int dx;
        public int dy;
        public uint mouseData;
        public uint dwFlags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct KEYBDINPUT
    {
        public ushort wVk;
        public ushort wScan;
        public uint dwFlags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    public const uint INPUT_MOUSE = 0;
    public const uint INPUT_KEYBOARD = 1;

    public const uint MOUSEEVENTF_LEFTDOWN = 0x0002;
    public const uint MOUSEEVENTF_LEFTUP = 0x0004;
    public const uint MOUSEEVENTF_RIGHTDOWN = 0x0008;
    public const uint MOUSEEVENTF_RIGHTUP = 0x0010;
    public const uint MOUSEEVENTF_MIDDLEDOWN = 0x0020;
    public const uint MOUSEEVENTF_MIDDLEUP = 0x0040;
    public const uint MOUSEEVENTF_WHEEL = 0x0800;
    public const uint MOUSEEVENTF_HWHEEL = 0x1000;

    public const uint KEYEVENTF_KEYUP = 0x0002;
    public const uint KEYEVENTF_UNICODE = 0x0004;

    public const int SW_MAXIMIZE = 3;
    public const int SW_MINIMIZE = 6;
    public const int SW_RESTORE = 9;
    public const uint WM_CLOSE = 0x0010;
    public const uint GA_ROOT = 2;
    public const uint PW_RENDERFULLCONTENT = 2;

    public const int VK_ESCAPE = 0x1B;

    public static void EnableDpiAwareness()
    {
        try
        {
            // DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 = -4
            if (SetProcessDpiAwarenessContext(new IntPtr(-4)))
            {
                return;
            }
        }
        catch
        {
        }
        try
        {
            SetProcessDPIAware();
        }
        catch
        {
        }
    }

    public static void CheckFailSafe()
    {
        if ((GetAsyncKeyState(VK_ESCAPE) & 0x8000) != 0)
        {
            throw new OperationCanceledException("Fail-safe triggered: Escape key is held down.");
        }
        POINT pt;
        if (GetCursorPos(out pt) && pt.X == 0 && pt.Y == 0)
        {
            throw new OperationCanceledException("Fail-safe triggered: cursor is at (0,0).");
        }
    }

    public static string ReadWindowTitle(IntPtr hWnd)
    {
        if (hWnd == IntPtr.Zero) return string.Empty;
        int len = GetWindowTextLength(hWnd);
        if (len <= 0) return string.Empty;
        var sb = new StringBuilder(len + 1);
        GetWindowText(hWnd, sb, sb.Capacity);
        return sb.ToString().Trim();
    }

    public static IntPtr GetRootForegroundWindow()
    {
        IntPtr fg = GetForegroundWindow();
        if (fg == IntPtr.Zero) return IntPtr.Zero;
        IntPtr root = GetAncestor(fg, GA_ROOT);
        return root != IntPtr.Zero ? root : fg;
    }

    public static WindowInfo GetRootWindowAtPoint(int x, int y)
    {
        POINT pt = new POINT { X = x, Y = y };
        IntPtr h = WindowFromPoint(pt);
        if (h == IntPtr.Zero) return null;
        IntPtr root = GetAncestor(h, GA_ROOT);
        if (root == IntPtr.Zero) root = h;
        uint pid;
        GetWindowThreadProcessId(root, out pid);
        RECT r;
        GetWindowRect(root, out r);
        return new WindowInfo
        {
            Hwnd = root.ToInt64(),
            Pid = pid,
            Title = ReadWindowTitle(root),
            Left = r.Left,
            Top = r.Top,
            Width = r.Right - r.Left,
            Height = r.Bottom - r.Top,
            Minimized = IsIconic(root)
        };
    }

    public static bool FocusWindow(IntPtr hWnd)
    {
        if (hWnd == IntPtr.Zero) return false;
        if (IsIconic(hWnd))
        {
            ShowWindow(hWnd, SW_RESTORE);
        }

        IntPtr fg = GetForegroundWindow();
        uint curThread = GetCurrentThreadId();
        uint dummyPid;
        uint fgThread = fg != IntPtr.Zero ? GetWindowThreadProcessId(fg, out dummyPid) : 0;
        uint targetThread = GetWindowThreadProcessId(hWnd, out dummyPid);

        bool attachedFg = false;
        bool attachedTarget = false;
        try
        {
            if (fgThread != 0 && fgThread != curThread)
            {
                attachedFg = AttachThreadInput(curThread, fgThread, true);
            }
            if (targetThread != 0 && targetThread != curThread && targetThread != fgThread)
            {
                attachedTarget = AttachThreadInput(curThread, targetThread, true);
            }
            BringWindowToTop(hWnd);
            return SetForegroundWindow(hWnd);
        }
        finally
        {
            if (attachedTarget) AttachThreadInput(curThread, targetThread, false);
            if (attachedFg) AttachThreadInput(curThread, fgThread, false);
        }
    }

    public static void MouseEvent(uint flags, uint mouseData = 0)
    {
        INPUT[] inputs = new INPUT[1];
        inputs[0].type = INPUT_MOUSE;
        inputs[0].U.mi.dwFlags = flags;
        inputs[0].U.mi.mouseData = mouseData;
        SendInput(1, inputs, Marshal.SizeOf(typeof(INPUT)));
    }

    public static void SendUnicodeText(string text)
    {
        var list = new List<INPUT>();
        foreach (char ch in text)
        {
            if (ch == '\r') continue;
            if (ch == '\n')
            {
                list.Add(MakeKey(0x0D, 0, 0));
                list.Add(MakeKey(0x0D, 0, KEYEVENTF_KEYUP));
                continue;
            }
            list.Add(MakeKey(0, (ushort)ch, KEYEVENTF_UNICODE));
            list.Add(MakeKey(0, (ushort)ch, KEYEVENTF_UNICODE | KEYEVENTF_KEYUP));
        }
        if (list.Count > 0)
        {
            var arr = list.ToArray();
            SendInput((uint)arr.Length, arr, Marshal.SizeOf(typeof(INPUT)));
        }
    }

    public static void SendKeyChord(ushort[] vks)
    {
        var list = new List<INPUT>();
        for (int i = 0; i < vks.Length; i++)
        {
            list.Add(MakeKey(vks[i], 0, 0));
        }
        for (int i = vks.Length - 1; i >= 0; i--)
        {
            list.Add(MakeKey(vks[i], 0, KEYEVENTF_KEYUP));
        }
        var arr = list.ToArray();
        SendInput((uint)arr.Length, arr, Marshal.SizeOf(typeof(INPUT)));
    }

    private static INPUT MakeKey(ushort vk, ushort scan, uint flags)
    {
        INPUT input = new INPUT();
        input.type = INPUT_KEYBOARD;
        input.U.ki.wVk = vk;
        input.U.ki.wScan = scan;
        input.U.ki.dwFlags = flags;
        return input;
    }

    public class WindowInfo
    {
        public long Hwnd;
        public uint Pid;
        public string Title;
        public int Left;
        public int Top;
        public int Width;
        public int Height;
        public bool Minimized;
    }

    public static List<WindowInfo> ListWindows()
    {
        var result = new List<WindowInfo>();
        EnumWindows((hWnd, lParam) =>
        {
            if (!IsWindowVisible(hWnd)) return true;
            string title = ReadWindowTitle(hWnd);
            if (string.IsNullOrEmpty(title)) return true;
            uint pid;
            GetWindowThreadProcessId(hWnd, out pid);
            RECT r;
            GetWindowRect(hWnd, out r);
            result.Add(new WindowInfo
            {
                Hwnd = hWnd.ToInt64(),
                Pid = pid,
                Title = title,
                Left = r.Left,
                Top = r.Top,
                Width = r.Right - r.Left,
                Height = r.Bottom - r.Top,
                Minimized = IsIconic(hWnd)
            });
            return true;
        }, IntPtr.Zero);
        return result;
    }
}
"@
}

[ComputerUseNative]::EnableDpiAwareness()

$script:MutatingActions = @(
    'focus', 'launch', 'window-state', 'close-window',
    'invoke', 'set-value', 'move', 'click', 'click-id',
    'drag', 'scroll', 'type', 'hotkey', 'clipboard-set'
)

$script:ImpactChecklist = @(
    'User Impact: assess reversibility, data loss risk, and unintended user disruption.',
    'Personal & Organizational Interests: check credential, privacy, financial, and compliance exposure.',
    'System Performance: evaluate CPU, memory, disk load, and risk of freezing active tasks.',
    'Computer Security & Integrity: check firewall, defender, privilege, registry, and untrusted execution risk.',
    'Blast Radius & Fallback: identify worst-case failure mode and concrete recovery path before acting.'
)

function Write-AuditLog {
    param(
        [string]$ActionName,
        [hashtable]$Details
    )
    $path = $LogFile
    if ([string]::IsNullOrWhiteSpace($path)) {
        $path = $env:COMPUTER_USE_LOG
    }
    if ([string]::IsNullOrWhiteSpace($path)) {
        return
    }
    try {
        $dir = Split-Path -Parent $path
        if ($dir -and -not (Test-Path $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
        $entry = [ordered]@{
            Timestamp = (Get-Date).ToString('o')
            Action    = $ActionName
            Details   = $Details
        }
        $line = $entry | ConvertTo-Json -Compress -Depth 4
        Add-Content -Path $path -Value $line -Encoding UTF8
    } catch {
    }
}

function Resolve-PolicyPath {
    if (-not [string]::IsNullOrWhiteSpace($PolicyFile)) {
        return $PolicyFile
    }
    if (-not [string]::IsNullOrWhiteSpace($env:COMPUTER_USE_POLICY)) {
        return $env:COMPUTER_USE_POLICY
    }
    $skillRoot = Split-Path -Parent $PSScriptRoot
    return (Join-Path $skillRoot 'policy.json')
}

function Get-DefaultPolicyObject {
    return [pscustomobject]@{
        Version                   = '1.1.0'
        ReadOnly                  = $false
        ConfirmMode               = 'popup'
        RequireOcclusionCheck     = $true
        AutoRefocusOnOcclusion    = $true
        RequireForegroundForInput = $true
        BlockedProcesses          = @('regedit', 'mmc', 'SecHealthUI', 'Taskmgr', 'KeePass', 'KeePassXC', '1Password', 'Bitwarden')
        BlockedWindowTitles       = @('Windows Security', 'Registry Editor', 'BitLocker', 'Credential Manager', 'Password Manager', 'Internet Banking')
        AllowedProcesses          = @()
        DangerousKeywords         = @('delete', 'remove', 'uninstall', 'format', 'erase', 'wipe', 'permanently', 'send', 'pay', 'purchase', 'checkout', 'transfer', 'submit', 'confirm', 'password', 'reset', 'shutdown', 'restart', 'sign out', 'grant', 'allow access')
        DangerousHotkeys          = @('Alt+F4', 'Shift+Delete', 'Shift+Del', 'Win+L', 'Win+X')
    }
}

function Get-ActivePolicy {
    $path = Resolve-PolicyPath
    $defaults = Get-DefaultPolicyObject
    if ($path -and (Test-Path $path)) {
        $raw = Get-Content -Path $path -Raw -Encoding UTF8 | ConvertFrom-Json
        $confirmMode = if ($raw.ConfirmMode) { [string]$raw.ConfirmMode } else { $defaults.ConfirmMode }
        $reqOcc = if ($null -ne $raw.RequireOcclusionCheck) { [bool]$raw.RequireOcclusionCheck } else { $true }
        $autoRefocus = if ($null -ne $raw.AutoRefocusOnOcclusion) { [bool]$raw.AutoRefocusOnOcclusion } else { $true }
        $reqFg = if ($null -ne $raw.RequireForegroundForInput) { [bool]$raw.RequireForegroundForInput } else { $true }
        $ro = if ($null -ne $raw.ReadOnly) { [bool]$raw.ReadOnly } else { $false }
        return [pscustomobject]@{
            PolicyPath                = (Resolve-Path $path).Path
            Version                   = if ($raw.Version) { [string]$raw.Version } else { '1.1.0' }
            ReadOnly                  = $ro
            ConfirmMode               = $confirmMode.ToLowerInvariant()
            RequireOcclusionCheck     = $reqOcc
            AutoRefocusOnOcclusion    = $autoRefocus
            RequireForegroundForInput = $reqFg
            BlockedProcesses          = @($raw.BlockedProcesses)
            BlockedWindowTitles       = @($raw.BlockedWindowTitles)
            AllowedProcesses          = @($raw.AllowedProcesses)
            DangerousKeywords         = @($raw.DangerousKeywords)
            DangerousHotkeys          = @($raw.DangerousHotkeys)
        }
    }
    return [pscustomobject]@{
        PolicyPath                = ''
        Version                   = $defaults.Version
        ReadOnly                  = $defaults.ReadOnly
        ConfirmMode               = $defaults.ConfirmMode
        RequireOcclusionCheck     = $defaults.RequireOcclusionCheck
        AutoRefocusOnOcclusion    = $defaults.AutoRefocusOnOcclusion
        RequireForegroundForInput = $defaults.RequireForegroundForInput
        BlockedProcesses          = @($defaults.BlockedProcesses)
        BlockedWindowTitles       = @($defaults.BlockedWindowTitles)
        AllowedProcesses          = @($defaults.AllowedProcesses)
        DangerousKeywords         = @($defaults.DangerousKeywords)
        DangerousHotkeys          = @($defaults.DangerousHotkeys)
    }
}

function Resolve-UnrulePath {
    if (-not [string]::IsNullOrWhiteSpace($UnruleFile)) {
        return $UnruleFile
    }
    if (-not [string]::IsNullOrWhiteSpace($env:COMPUTER_USE_UNRULE_FILE)) {
        return $env:COMPUTER_USE_UNRULE_FILE
    }
    return (Join-Path $env:TEMP 'computer_use_unrule.json')
}

function Get-UnruleState {
    $path = Resolve-UnrulePath
    if ($Unrule) {
        return [pscustomobject]@{
            Active      = $true
            Source      = 'flag'
            StateFile   = $path
            Reason      = if ($Reason) { $Reason } else { 'Explicit -Unrule switch' }
            ActivatedAt = (Get-Date).ToString('o')
            ExpiresAt   = $null
        }
    }
    if ($path -and (Test-Path $path)) {
        try {
            $data = Get-Content -Path $path -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($data.Active -eq $true) {
                if (-not [string]::IsNullOrWhiteSpace($data.ExpiresAt)) {
                    $exp = [DateTimeOffset]::Parse([string]$data.ExpiresAt)
                    if ([DateTimeOffset]::UtcNow -gt $exp.ToUniversalTime()) {
                        Remove-Item -Path $path -Force -ErrorAction SilentlyContinue
                        return [pscustomobject]@{
                            Active      = $false
                            Source      = 'expired'
                            StateFile   = $path
                            Reason      = ''
                            ActivatedAt = $null
                            ExpiresAt   = $null
                        }
                    }
                }
                return [pscustomobject]@{
                    Active      = $true
                    Source      = 'session'
                    StateFile   = $path
                    Reason      = [string]$data.Reason
                    ActivatedAt = [string]$data.ActivatedAt
                    ExpiresAt   = $data.ExpiresAt
                }
            }
        } catch {
        }
    }
    return [pscustomobject]@{
        Active      = $false
        Source      = 'none'
        StateFile   = $path
        Reason      = ''
        ActivatedAt = $null
        ExpiresAt   = $null
    }
}

function Normalize-HotkeyChord([string]$chord) {
    if ([string]::IsNullOrWhiteSpace($chord)) { return '' }
    $parts = $chord -split '\+'
    $mods = New-Object System.Collections.Generic.List[string]
    $keys = New-Object System.Collections.Generic.List[string]
    foreach ($p in $parts) {
        $t = $p.Trim().ToLowerInvariant()
        switch ($t) {
            'ctrl'    { if (-not $mods.Contains('Ctrl'))  { $mods.Add('Ctrl') } }
            'control' { if (-not $mods.Contains('Ctrl'))  { $mods.Add('Ctrl') } }
            'alt'     { if (-not $mods.Contains('Alt'))   { $mods.Add('Alt') } }
            'shift'   { if (-not $mods.Contains('Shift')) { $mods.Add('Shift') } }
            'win'     { if (-not $mods.Contains('Win'))   { $mods.Add('Win') } }
            'lwin'    { if (-not $mods.Contains('Win'))   { $mods.Add('Win') } }
            'rwin'    { if (-not $mods.Contains('Win'))   { $mods.Add('Win') } }
            'del'     { $keys.Add('Delete') }
            'delete'  { $keys.Add('Delete') }
            'esc'     { $keys.Add('Esc') }
            'escape'  { $keys.Add('Esc') }
            'return'  { $keys.Add('Enter') }
            'enter'   { $keys.Add('Enter') }
            default   {
                if ($t.Length -gt 0) {
                    $keys.Add(($t.Substring(0, 1).ToUpperInvariant() + $t.Substring(1)))
                }
            }
        }
    }
    $sortedMods = @($mods | Sort-Object)
    $all = @($sortedMods) + @($keys)
    return ($all -join '+')
}

function Strip-ExeSuffix([string]$procName) {
    if ([string]::IsNullOrWhiteSpace($procName)) { return '' }
    $leaf = [System.IO.Path]::GetFileNameWithoutExtension($procName.Trim())
    return $leaf.ToLowerInvariant()
}

function Get-EffectiveReadOnly([object]$policy) {
    if ($ReadOnly) { return $true }
    if ($env:COMPUTER_USE_READONLY -eq '1') { return $true }
    return [bool]$policy.ReadOnly
}

function Test-ActionGuard {
    param(
        [string]$EvalAction,
        [string]$TargetTitle = '',
        [string]$TargetProcess = '',
        [string]$ControlName = '',
        [string]$ControlAutoId = '',
        [string]$HotkeyChord = '',
        [object]$Policy = $null,
        [object]$UnruleState = $null
    )
    if (-not $Policy) { $Policy = Get-ActivePolicy }
    if (-not $UnruleState) { $UnruleState = Get-UnruleState }
    $roActive = Get-EffectiveReadOnly $Policy
    $isMutating = $script:MutatingActions -contains $EvalAction

    if (-not $isMutating) {
        return [pscustomobject]@{
            Action               = $EvalAction
            Allowed              = $true
            RequiresConfirmation = $false
            GuardType            = 'ReadAction'
            MatchedRule          = ''
            Reason               = 'Non-mutating action is always allowed.'
            UnruleActive         = [bool]$UnruleState.Active
            ReadOnly             = $roActive
        }
    }

    if ($UnruleState.Active) {
        return [pscustomobject]@{
            Action               = $EvalAction
            Allowed              = $true
            RequiresConfirmation = $false
            GuardType            = 'UnruleActive'
            MatchedRule          = ''
            Reason               = 'unrule full-authority mode is active.'
            UnruleActive         = $true
            ReadOnly             = $roActive
        }
    }

    if ($roActive) {
        return [pscustomobject]@{
            Action               = $EvalAction
            Allowed              = $false
            RequiresConfirmation = $false
            GuardType            = 'ReadOnly'
            MatchedRule          = 'ReadOnly'
            Reason               = "ReadOnly mode is enabled; mutating action '$EvalAction' is blocked."
            UnruleActive         = $false
            ReadOnly             = $true
        }
    }

    $procNorm = Strip-ExeSuffix $TargetProcess
    if (-not [string]::IsNullOrWhiteSpace($procNorm)) {
        foreach ($bp in $Policy.BlockedProcesses) {
            if (-not [string]::IsNullOrWhiteSpace($bp) -and $procNorm -eq (Strip-ExeSuffix $bp)) {
                return [pscustomobject]@{
                    Action               = $EvalAction
                    Allowed              = $false
                    RequiresConfirmation = $false
                    GuardType            = 'BlockedProcess'
                    MatchedRule          = [string]$bp
                    Reason               = "Target process '$TargetProcess' is blocked by policy."
                    UnruleActive         = $false
                    ReadOnly             = $false
                }
            }
        }
        if ($Policy.AllowedProcesses.Count -gt 0) {
            $isAllowed = $false
            foreach ($ap in $Policy.AllowedProcesses) {
                if (-not [string]::IsNullOrWhiteSpace($ap) -and $procNorm -eq (Strip-ExeSuffix $ap)) {
                    $isAllowed = $true
                    break
                }
            }
            if (-not $isAllowed) {
                return [pscustomobject]@{
                    Action               = $EvalAction
                    Allowed              = $false
                    RequiresConfirmation = $false
                    GuardType            = 'NotInAllowedProcesses'
                    MatchedRule          = $procNorm
                    Reason               = "Target process '$TargetProcess' is not in AllowedProcesses whitelist."
                    UnruleActive         = $false
                    ReadOnly             = $false
                }
            }
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($TargetTitle)) {
        foreach ($bt in $Policy.BlockedWindowTitles) {
            if (-not [string]::IsNullOrWhiteSpace($bt) -and $TargetTitle.IndexOf([string]$bt, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
                return [pscustomobject]@{
                    Action               = $EvalAction
                    Allowed              = $false
                    RequiresConfirmation = $false
                    GuardType            = 'BlockedWindowTitle'
                    MatchedRule          = [string]$bt
                    Reason               = "Target window '$TargetTitle' matches blocked title rule '$bt'."
                    UnruleActive         = $false
                    ReadOnly             = $false
                }
            }
        }
    }

    if ($EvalAction -eq 'hotkey' -and -not [string]::IsNullOrWhiteSpace($HotkeyChord)) {
        $normInput = Normalize-HotkeyChord $HotkeyChord
        foreach ($dh in $Policy.DangerousHotkeys) {
            if (-not [string]::IsNullOrWhiteSpace($dh) -and $normInput -eq (Normalize-HotkeyChord ([string]$dh))) {
                return [pscustomobject]@{
                    Action               = $EvalAction
                    Allowed              = $true
                    RequiresConfirmation = $true
                    GuardType            = 'DangerousHotkey'
                    MatchedRule          = [string]$dh
                    Reason               = "Hotkey '$HotkeyChord' matches dangerous hotkey '$dh'."
                    UnruleActive         = $false
                    ReadOnly             = $false
                }
            }
        }
    }

    $keywordCheckActions = @('click-id', 'click', 'invoke', 'set-value', 'close-window')
    if ($keywordCheckActions -contains $EvalAction) {
        $haystack = (@($ControlName, $ControlAutoId, $TargetTitle) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
        if (-not [string]::IsNullOrWhiteSpace($haystack)) {
            foreach ($kw in $Policy.DangerousKeywords) {
                $kStr = [string]$kw
                if (-not [string]::IsNullOrWhiteSpace($kStr) -and $haystack.IndexOf($kStr, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
                    return [pscustomobject]@{
                        Action               = $EvalAction
                        Allowed              = $true
                        RequiresConfirmation = $true
                        GuardType            = 'DangerousKeyword'
                        MatchedRule          = $kStr
                        Reason               = "Target '$haystack' matches sensitive keyword '$kStr'."
                        UnruleActive         = $false
                        ReadOnly             = $false
                    }
                }
            }
        }
    }

    return [pscustomobject]@{
        Action               = $EvalAction
        Allowed              = $true
        RequiresConfirmation = $false
        GuardType            = 'Allowed'
        MatchedRule          = ''
        Reason               = 'Action passed policy checks.'
        UnruleActive         = $false
        ReadOnly             = $false
    }
}

function Show-ConfirmationPopup {
    param(
        [string]$PromptTitle,
        [string]$PromptBody
    )
    $owner = New-Object System.Windows.Forms.Form
    $owner.TopMost = $true
    $owner.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
    $owner.Size = New-Object System.Drawing.Size(1, 1)
    $owner.Location = New-Object System.Drawing.Point(-10000, -10000)
    $owner.ShowInTaskbar = $false
    try {
        $owner.Show()
        $owner.Activate()
        $res = [System.Windows.Forms.MessageBox]::Show(
            $owner,
            $PromptBody,
            $PromptTitle,
            [System.Windows.Forms.MessageBoxButtons]::YesNo,
            [System.Windows.Forms.MessageBoxIcon]::Warning,
            [System.Windows.Forms.MessageBoxDefaultButton]::Button2
        )
        return ($res -eq [System.Windows.Forms.DialogResult]::Yes)
    } finally {
        $owner.Close()
        $owner.Dispose()
    }
}

function Assert-ActionAllowed {
    param(
        [string]$EvalAction,
        [string]$TargetTitle = '',
        [string]$TargetProcess = '',
        [string]$ControlName = '',
        [string]$ControlAutoId = '',
        [string]$HotkeyChord = ''
    )
    $policy = Get-ActivePolicy
    $unruleState = Get-UnruleState
    $guard = Test-ActionGuard -EvalAction $EvalAction -TargetTitle $TargetTitle -TargetProcess $TargetProcess -ControlName $ControlName -ControlAutoId $ControlAutoId -HotkeyChord $HotkeyChord -Policy $policy -UnruleState $unruleState

    if (-not $guard.Allowed) {
        Write-AuditLog -ActionName 'guard-blocked' -Details @{
            TargetAction = $EvalAction; GuardType = $guard.GuardType; MatchedRule = $guard.MatchedRule; Title = $TargetTitle; Process = $TargetProcess
        }
        throw "$($guard.GuardType): $($guard.Reason)"
    }

    if ($guard.RequiresConfirmation -and -not $ConfirmDangerous -and $policy.ConfirmMode -ne 'off') {
        $isNonInteractive = $NonInteractive -or ($env:COMPUTER_USE_NONINTERACTIVE -eq '1') -or (-not [Environment]::UserInteractive)
        if ($policy.ConfirmMode -eq 'block' -or $isNonInteractive) {
            Write-AuditLog -ActionName 'guard-confirmation-blocked' -Details @{
                TargetAction = $EvalAction; GuardType = $guard.GuardType; MatchedRule = $guard.MatchedRule; Title = $TargetTitle
            }
            throw "GuardBlocked: $($guard.Reason) Re-run interactively or pass -ConfirmDangerous after user approval."
        }

        $body = "Antigravity Computer Use wants to run a sensitive action:`r`n`r`n" +
                "Action: $EvalAction`r`n" +
                "Window: $TargetTitle ($TargetProcess)`r`n" +
                "Control: $ControlName`r`n" +
                "Rule: $($guard.GuardType) [$($guard.MatchedRule)]`r`n`r`n" +
                "Allow this action?"
        $approved = Show-ConfirmationPopup -PromptTitle 'Antigravity Computer Use - Confirmation' -PromptBody $body
        if (-not $approved) {
            Write-AuditLog -ActionName 'guard-user-declined' -Details @{
                TargetAction = $EvalAction; GuardType = $guard.GuardType; MatchedRule = $guard.MatchedRule
            }
            throw "UserDeclined: User declined $($guard.GuardType) [$($guard.MatchedRule)] for action '$EvalAction'."
        }
        Write-AuditLog -ActionName 'guard-user-confirmed' -Details @{
            TargetAction = $EvalAction; GuardType = $guard.GuardType; MatchedRule = $guard.MatchedRule
        }
    }

    return $guard
}

function Get-ProcessNameSafe([uint32]$procId) {
    if ($procId -le 0) { return '' }
    try {
        return (Get-Process -Id $procId -ErrorAction Stop).ProcessName
    } catch {
        return ''
    }
}

function Get-WindowMetadataByHandle([IntPtr]$hWnd) {
    if ($hWnd -eq [IntPtr]::Zero) {
        return [pscustomobject]@{ Hwnd = 0; Pid = 0; Process = ''; Title = '' }
    }
    [uint32]$procId = 0
    [ComputerUseNative]::GetWindowThreadProcessId($hWnd, [ref]$procId) | Out-Null
    return [pscustomobject]@{
        Hwnd    = $hWnd.ToInt64()
        Pid     = $procId
        Process = Get-ProcessNameSafe $procId
        Title   = [ComputerUseNative]::ReadWindowTitle($hWnd)
    }
}

function Assert-PointNotOccluded {
    param(
        [long]$TargetHwnd,
        [string]$TargetTitle,
        [int]$CheckX,
        [int]$CheckY
    )
    if ($IgnoreOcclusion -or $TargetHwnd -le 0) { return }
    $policy = Get-ActivePolicy
    if (-not $policy.RequireOcclusionCheck) { return }

    $top = [ComputerUseNative]::GetRootWindowAtPoint($CheckX, $CheckY)
    if ($null -eq $top) { return }
    if ($top.Hwnd -eq $TargetHwnd) { return }

    if ($policy.AutoRefocusOnOcclusion -and -not $NoRefocus) {
        [ComputerUseNative]::FocusWindow([IntPtr]$TargetHwnd) | Out-Null
        Start-Sleep -Milliseconds 120
        $top = [ComputerUseNative]::GetRootWindowAtPoint($CheckX, $CheckY)
        if ($null -ne $top -and $top.Hwnd -eq $TargetHwnd) {
            return
        }
    }

    $otherProc = if ($top) { Get-ProcessNameSafe $top.Pid } else { '' }
    $otherTitle = if ($top) { $top.Title } else { '' }
    $otherPid = if ($top) { $top.Pid } else { 0 }
    Write-AuditLog -ActionName 'occlusion-blocked' -Details @{
        X = $CheckX; Y = $CheckY; TargetTitle = $TargetTitle; CoveringTitle = $otherTitle; CoveringProcess = $otherProc
    }
    throw "OccludedByWindow: Point ($CheckX,$CheckY) is covered by '$otherTitle' (PID $otherPid, Process '$otherProc') instead of target '$TargetTitle'."
}

function Assert-TargetForeground {
    param(
        [long]$TargetHwnd,
        [string]$TargetTitle
    )
    if ($IgnoreOcclusion -or $TargetHwnd -le 0) { return }
    $policy = Get-ActivePolicy
    if (-not $policy.RequireForegroundForInput) { return }

    $fg = [ComputerUseNative]::GetRootForegroundWindow()
    if ($fg.ToInt64() -eq $TargetHwnd) { return }

    if ($policy.AutoRefocusOnOcclusion -and -not $NoRefocus) {
        [ComputerUseNative]::FocusWindow([IntPtr]$TargetHwnd) | Out-Null
        Start-Sleep -Milliseconds 120
        $fg = [ComputerUseNative]::GetRootForegroundWindow()
        if ($fg.ToInt64() -eq $TargetHwnd) { return }
    }

    $fgMeta = Get-WindowMetadataByHandle $fg
    Write-AuditLog -ActionName 'focus-mismatch-blocked' -Details @{
        TargetTitle = $TargetTitle; ForegroundTitle = $fgMeta.Title; ForegroundProcess = $fgMeta.Process
    }
    throw "FocusMismatch: Foreground window is '$($fgMeta.Title)' (Process '$($fgMeta.Process)') instead of target '$TargetTitle'."
}

function Probe-PointTarget([int]$px, [int]$py) {
    $res = [pscustomobject]@{ Title = ''; Process = ''; ControlName = ''; ControlAutoId = '' }
    try {
        $top = [ComputerUseNative]::GetRootWindowAtPoint($px, $py)
        if ($top) {
            $res.Title = $top.Title
            $res.Process = Get-ProcessNameSafe $top.Pid
        }
        Initialize-UIA
        $pt = New-Object System.Windows.Point($px, $py)
        $el = [System.Windows.Automation.AutomationElement]::FromPoint($pt)
        if ($el) {
            $res.ControlName = $el.Current.Name
            $res.ControlAutoId = $el.Current.AutomationId
        }
    } catch {
    }
    return $res
}

function Resolve-VirtualKey([string]$token) {
    $k = $token.Trim().ToLowerInvariant()
    switch ($k) {
        'ctrl'           { return [uint16]0x11 }
        'control'        { return [uint16]0x11 }
        'alt'            { return [uint16]0x12 }
        'shift'          { return [uint16]0x10 }
        'win'            { return [uint16]0x5B }
        'lwin'           { return [uint16]0x5B }
        'rwin'           { return [uint16]0x5C }
        'enter'          { return [uint16]0x0D }
        'return'         { return [uint16]0x0D }
        'tab'            { return [uint16]0x09 }
        'esc'            { return [uint16]0x1B }
        'escape'         { return [uint16]0x1B }
        'space'          { return [uint16]0x20 }
        'backspace'      { return [uint16]0x08 }
        'delete'         { return [uint16]0x2E }
        'del'            { return [uint16]0x2E }
        'insert'         { return [uint16]0x2D }
        'home'           { return [uint16]0x24 }
        'end'            { return [uint16]0x23 }
        'pageup'         { return [uint16]0x21 }
        'pgup'           { return [uint16]0x21 }
        'pagedown'       { return [uint16]0x22 }
        'pgdn'           { return [uint16]0x22 }
        'up'             { return [uint16]0x26 }
        'down'           { return [uint16]0x28 }
        'left'           { return [uint16]0x25 }
        'right'          { return [uint16]0x27 }
        'prtsc'          { return [uint16]0x2C }
        'printscreen'    { return [uint16]0x2C }
        'capslock'       { return [uint16]0x14 }
        'numlock'        { return [uint16]0x90 }
        'scrolllock'     { return [uint16]0x91 }
        'apps'           { return [uint16]0x5D }
        'menu'           { return [uint16]0x5D }
        'volumemute'     { return [uint16]0xAD }
        'volumedown'     { return [uint16]0xAE }
        'volumeup'       { return [uint16]0xAF }
        'medianext'      { return [uint16]0xB0 }
        'mediaprev'      { return [uint16]0xB1 }
        'mediaplaypause' { return [uint16]0xB3 }
        'plus'           { return [uint16]0xBB }
        'equal'          { return [uint16]0xBB }
        'minus'          { return [uint16]0xBD }
        'comma'          { return [uint16]0xBC }
        'period'         { return [uint16]0xBE }
        'slash'          { return [uint16]0xBF }
        'semicolon'      { return [uint16]0xBA }
        'quote'          { return [uint16]0xDE }
        'lbracket'       { return [uint16]0xDB }
        'rbracket'       { return [uint16]0xDD }
        'backslash'      { return [uint16]0xDC }
        'tilde'          { return [uint16]0xC0 }
    }
    if ($k -match '^f([1-9]|1[0-2])$') {
        $n = [int]$Matches[1]
        return [uint16](0x6F + $n)
    }
    if ($k.Length -eq 1) {
        $ch = [char]$k.ToUpperInvariant()
        $code = [int]$ch
        if (($code -ge 0x30 -and $code -le 0x39) -or ($code -ge 0x41 -and $code -le 0x5A)) {
            return [uint16]$code
        }
    }
    throw "Unsupported key token: '$token'"
}

function Get-AllWindowRecords {
    $wins = [ComputerUseNative]::ListWindows()
    $out = @()
    foreach ($w in $wins) {
        $procName = Get-ProcessNameSafe $w.Pid
        $out += [pscustomobject]@{
            Hwnd      = $w.Hwnd
            Pid       = $w.Pid
            Process   = $procName
            Title     = $w.Title
            X         = $w.Left
            Y         = $w.Top
            Width     = $w.Width
            Height    = $w.Height
            Minimized = $w.Minimized
        }
    }
    return $out
}

function Find-TargetWindow {
    $wins = Get-AllWindowRecords
    if ($TargetPid -gt 0) {
        return $wins | Where-Object { $_.Pid -eq $TargetPid } | Select-Object -First 1
    }
    if (-not [string]::IsNullOrWhiteSpace($Title)) {
        return $wins | Where-Object { $_.Title -like "*$Title*" } | Select-Object -First 1
    }
    return $null
}

function Resolve-TargetHandle {
    if ($TargetPid -gt 0 -or -not [string]::IsNullOrWhiteSpace($Title)) {
        $win = Find-TargetWindow
        if (-not $win) {
            throw "No visible window matched Title='$Title' TargetPid=$TargetPid"
        }
        return [IntPtr]$win.Hwnd
    }
    $fg = [ComputerUseNative]::GetForegroundWindow()
    if ($fg -eq [IntPtr]::Zero) {
        throw "No foreground window available."
    }
    return $fg
}

function Initialize-UIA {
    Add-Type -AssemblyName UIAutomationClient
    Add-Type -AssemblyName UIAutomationTypes
}

function Get-SupportedPatternNames($el) {
    $names = New-Object System.Collections.Generic.List[string]
    try {
        foreach ($p in $el.GetSupportedPatterns()) {
            $names.Add(($p.ProgrammaticName -replace 'Identifiers\.Pattern$', '' -replace 'Pattern$', ''))
        }
    } catch {}
    return @($names)
}

function Get-UiaElements {
    param(
        [IntPtr]$Handle,
        [int]$DepthLimit,
        [int]$NodeLimit,
        [bool]$InteractiveOnly = $false
    )
    Initialize-UIA
    $interactiveTypes = @(
        'Button', 'Edit', 'ComboBox', 'CheckBox', 'RadioButton',
        'MenuItem', 'TabItem', 'ListItem', 'Hyperlink', 'TreeItem',
        'DataItem', 'Slider', 'SplitButton', 'Document'
    )

    $root = [System.Windows.Automation.AutomationElement]::FromHandle($Handle)
    $walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
    $nodes = New-Object System.Collections.Generic.List[object]
    $queue = New-Object System.Collections.Queue
    $queue.Enqueue(@{ El = $root; Depth = 0 })

    while ($queue.Count -gt 0 -and $nodes.Count -lt $NodeLimit) {
        $item = $queue.Dequeue()
        $el = $item.El
        $depth = $item.Depth
        try {
            $rect = $el.Current.BoundingRectangle
            $elName = $el.Current.Name
            $ctrl = $el.Current.ControlType.ProgrammaticName -replace '^ControlType\.', ''
            $autoId = $el.Current.AutomationId
            $offscreen = $el.Current.IsOffscreen
            $enabled = $el.Current.IsEnabled

            if (-not $offscreen -and -not $rect.IsEmpty -and $rect.Width -gt 0 -and $rect.Height -gt 0) {
                $isInteractive = $interactiveTypes -contains $ctrl
                $hasLabel = (-not [string]::IsNullOrWhiteSpace($elName)) -or (-not [string]::IsNullOrWhiteSpace($autoId))
                $include = $false
                if ($InteractiveOnly) {
                    if ($isInteractive -or ($ctrl -eq 'Custom' -and $hasLabel)) {
                        $include = $true
                    }
                } else {
                    if ($hasLabel -or $depth -eq 0 -or $isInteractive) {
                        $include = $true
                    }
                }

                if ($include) {
                    $cx = [int][Math]::Round($rect.Left + ($rect.Width / 2.0))
                    $cy = [int][Math]::Round($rect.Top + ($rect.Height / 2.0))
                    $nodes.Add([pscustomobject]@{
                        Depth        = $depth
                        ControlType  = $ctrl
                        Name         = $elName
                        AutomationId = $autoId
                        Enabled      = $enabled
                        CenterX      = $cx
                        CenterY      = $cy
                        Element      = $el
                        Rect         = [pscustomobject]@{
                            X = [int]$rect.Left
                            Y = [int]$rect.Top
                            W = [int]$rect.Width
                            H = [int]$rect.Height
                        }
                    })
                }
            }

            if ($depth -lt $DepthLimit) {
                $child = $walker.GetFirstChild($el)
                while ($null -ne $child) {
                    $queue.Enqueue(@{ El = $child; Depth = $depth + 1 })
                    $child = $walker.GetNextSibling($child)
                }
            }
        } catch {
        }
    }
    return $nodes
}

function Resolve-DefaultStateFile {
    if (-not [string]::IsNullOrWhiteSpace($StateFile)) {
        return $StateFile
    }
    return (Join-Path $env:TEMP 'computer_use_som.json')
}

function Invoke-PhysicalClick {
    param(
        [int]$ClickX,
        [int]$ClickY,
        [string]$ClickButton,
        [bool]$IsDouble
    )
    [ComputerUseNative]::CheckFailSafe()
    [ComputerUseNative]::SetCursorPos($ClickX, $ClickY) | Out-Null
    Start-Sleep -Milliseconds 30
    $down = [ComputerUseNative]::MOUSEEVENTF_LEFTDOWN
    $up   = [ComputerUseNative]::MOUSEEVENTF_LEFTUP
    if ($ClickButton -eq 'right') {
        $down = [ComputerUseNative]::MOUSEEVENTF_RIGHTDOWN
        $up   = [ComputerUseNative]::MOUSEEVENTF_RIGHTUP
    } elseif ($ClickButton -eq 'middle') {
        $down = [ComputerUseNative]::MOUSEEVENTF_MIDDLEDOWN
        $up   = [ComputerUseNative]::MOUSEEVENTF_MIDDLEUP
    }
    $count = if ($IsDouble) { 2 } else { 1 }
    for ($i = 0; $i -lt $count; $i++) {
        [ComputerUseNative]::MouseEvent($down)
        Start-Sleep -Milliseconds 20
        [ComputerUseNative]::MouseEvent($up)
        if ($i -lt ($count - 1)) { Start-Sleep -Milliseconds 60 }
    }
}

function Send-TextViaClipboard {
    param([string]$InputText)
    $hadPrior = $false
    $prior = $null
    try {
        $prior = Get-Clipboard -Raw -ErrorAction Stop
        $hadPrior = $true
    } catch {
        $hadPrior = $false
    }
    try {
        Set-Clipboard -Value $InputText
        Start-Sleep -Milliseconds 30
        $ctrl = Resolve-VirtualKey 'ctrl'
        $vKey = Resolve-VirtualKey 'v'
        [ComputerUseNative]::SendKeyChord([uint16[]]@($ctrl, $vKey))
        Start-Sleep -Milliseconds 50
    } finally {
        if ($hadPrior -and $null -ne $prior) {
            try { Set-Clipboard -Value $prior } catch {}
        }
    }
}

function Resolve-TargetElement {
    if ($null -ne $Id) {
        $sf = Resolve-DefaultStateFile
        if (-not (Test-Path $sf)) {
            throw "StateFile not found at '$sf'. Run 'annotate' first or provide -Name."
        }
        $som = Get-Content -Path $sf -Raw -Encoding UTF8 | ConvertFrom-Json
        $match = $som.Elements | Where-Object { $_.Id -eq $Id.Value } | Select-Object -First 1
        if (-not $match) {
            throw "Element Id $($Id.Value) not found in '$sf'."
        }

        $targetHwnd = if ($som.TargetHwnd) { [long]$som.TargetHwnd } else { 0 }
        $targetTitle = if ($som.TargetTitle) { [string]$som.TargetTitle } else { '' }
        $targetProc = if ($som.TargetProcess) { [string]$som.TargetProcess } else { '' }

        $hWnd = if ($targetHwnd -gt 0 -and [string]::IsNullOrWhiteSpace($Title) -and $TargetPid -le 0) {
            [IntPtr]$targetHwnd
        } else {
            Resolve-TargetHandle
        }
        $meta = Get-WindowMetadataByHandle $hWnd
        if ([string]::IsNullOrWhiteSpace($targetTitle)) { $targetTitle = $meta.Title }
        if ([string]::IsNullOrWhiteSpace($targetProc)) { $targetProc = $meta.Process }
        if ($targetHwnd -le 0) { $targetHwnd = $meta.Hwnd }

        $uiaMatch = $null
        try {
            $nodes = Get-UiaElements -Handle $hWnd -DepthLimit $MaxDepth -NodeLimit ($MaxNodes * 2) -InteractiveOnly $false
            $uiaMatch = $nodes | Where-Object {
                $_.CenterX -eq $match.CenterX -and $_.CenterY -eq $match.CenterY -and $_.ControlType -eq $match.ControlType
            } | Select-Object -First 1
            if (-not $uiaMatch) {
                $uiaMatch = $nodes | Where-Object {
                    [Math]::Abs($_.CenterX - $match.CenterX) -le 4 -and [Math]::Abs($_.CenterY - $match.CenterY) -le 4
                } | Select-Object -First 1
            }
        } catch {}

        return [pscustomobject]@{
            UiaNode       = $uiaMatch
            CenterX       = [int]$match.CenterX
            CenterY       = [int]$match.CenterY
            Label         = [string]$match.Name
            AutomationId  = [string]$match.AutomationId
            Type          = [string]$match.ControlType
            TargetHwnd    = $targetHwnd
            TargetTitle   = $targetTitle
            TargetProcess = $targetProc
        }
    }

    if ([string]::IsNullOrWhiteSpace($Name)) {
        throw "Provide either -Id (from annotate) or -Name."
    }

    $hWnd = Resolve-TargetHandle
    $meta = Get-WindowMetadataByHandle $hWnd
    $nodes = Get-UiaElements -Handle $hWnd -DepthLimit $MaxDepth -NodeLimit 300 -InteractiveOnly $false
    $candidates = $nodes | Where-Object {
        ($_.Name -like "*$Name*" -or $_.AutomationId -like "*$Name*") -and
        ([string]::IsNullOrWhiteSpace($ControlType) -or $_.ControlType -ieq $ControlType)
    }
    $first = $candidates | Select-Object -First 1
    if (-not $first) {
        throw "No UIA control matched Name='$Name' ControlType='$ControlType'."
    }
    return [pscustomobject]@{
        UiaNode       = $first
        CenterX       = [int]$first.CenterX
        CenterY       = [int]$first.CenterY
        Label         = [string]$first.Name
        AutomationId  = [string]$first.AutomationId
        Type          = [string]$first.ControlType
        TargetHwnd    = $meta.Hwnd
        TargetTitle   = $meta.Title
        TargetProcess = $meta.Process
    }
}

function Capture-RegionBitmap {
    param(
        [int]$CapX,
        [int]$CapY,
        [int]$CapW,
        [int]$CapH,
        [IntPtr]$TargetHwnd = [IntPtr]::Zero,
        [bool]$PreferPrintWindow = $false
    )
    if ($CapW -le 0 -or $CapH -le 0) {
        throw "Invalid capture dimensions: ${CapW}x${CapH}"
    }
    $bmp = New-Object System.Drawing.Bitmap($CapW, $CapH)
    $gfx = [System.Drawing.Graphics]::FromImage($bmp)
    $method = 'CopyFromScreen'
    if ($PreferPrintWindow -and $TargetHwnd -ne [IntPtr]::Zero) {
        $hdc = $gfx.GetHdc()
        try {
            $ok = [ComputerUseNative]::PrintWindow($TargetHwnd, $hdc, [ComputerUseNative]::PW_RENDERFULLCONTENT)
            if (-not $ok) {
                $ok = [ComputerUseNative]::PrintWindow($TargetHwnd, $hdc, 0)
            }
            if ($ok) {
                $method = 'PrintWindow'
            }
        } finally {
            $gfx.ReleaseHdc($hdc)
        }
    }
    if ($method -ne 'PrintWindow') {
        $gfx.CopyFromScreen($CapX, $CapY, 0, 0, $bmp.Size)
    }
    return @{ Bitmap = $bmp; Graphics = $gfx; Method = $method }
}

function Get-CaptureBounds {
    if ($WindowOnly) {
        $hWnd = Resolve-TargetHandle
        $rect = New-Object ComputerUseNative+RECT
        [ComputerUseNative]::GetWindowRect($hWnd, [ref]$rect) | Out-Null
        $w = $rect.Right - $rect.Left
        $h = $rect.Bottom - $rect.Top
        return @{ X = $rect.Left; Y = $rect.Top; W = $w; H = $h; Hwnd = $hWnd }
    }
    if ($null -ne $X -and $null -ne $Y -and $null -ne $Width -and $null -ne $Height) {
        return @{ X = $X.Value; Y = $Y.Value; W = $Width.Value; H = $Height.Value; Hwnd = [IntPtr]::Zero }
    }
    $vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
    return @{ X = $vs.Left; Y = $vs.Top; W = $vs.Width; H = $vs.Height; Hwnd = [IntPtr]::Zero }
}

function Resize-BitmapIfNeeded {
    param(
        [System.Drawing.Bitmap]$SourceBmp,
        [int]$TargetMaxWidth
    )
    $origW = $SourceBmp.Width
    $origH = $SourceBmp.Height
    if ($TargetMaxWidth -le 0 -or $origW -le $TargetMaxWidth) {
        return @{ Bitmap = $SourceBmp; Scaled = $false; ScaleX = 1.0; ScaleY = 1.0 }
    }
    $ratio = $TargetMaxWidth / [double]$origW
    $newW = $TargetMaxWidth
    $newH = [int][Math]::Max(1, [Math]::Round($origH * $ratio))
    $resized = New-Object System.Drawing.Bitmap($newW, $newH)
    $g = [System.Drawing.Graphics]::FromImage($resized)
    try {
        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.DrawImage($SourceBmp, 0, 0, $newW, $newH)
    } finally {
        $g.Dispose()
    }
    return @{
        Bitmap = $resized
        Scaled = $true
        ScaleX = [Math]::Round($newW / [double]$origW, 4)
        ScaleY = [Math]::Round($newH / [double]$origH, 4)
    }
}

switch ($Action) {
    'list-actions' {
        $actions = @(
            'list-actions', 'policy-status', 'check-guard', 'unrule',
            'screen-info', 'screenshot', 'annotate',
            'windows', 'focus', 'launch', 'window-state', 'wait-window', 'close-window',
            'ui-tree', 'find', 'invoke', 'set-value', 'read-text',
            'move', 'click', 'click-id', 'drag', 'scroll', 'type', 'hotkey',
            'clipboard-get', 'clipboard-set', 'wait'
        )
        [pscustomobject]@{
            Version = '1.1.0'
            Count   = $actions.Count
            Actions = $actions
        } | ConvertTo-Json -Depth 3
    }

    'policy-status' {
        $policy = Get-ActivePolicy
        $unruleState = Get-UnruleState
        [pscustomobject]@{
            Version                   = $policy.Version
            PolicyPath                = $policy.PolicyPath
            ReadOnly                  = (Get-EffectiveReadOnly $policy)
            ConfirmMode               = $policy.ConfirmMode
            RequireOcclusionCheck     = $policy.RequireOcclusionCheck
            AutoRefocusOnOcclusion    = $policy.AutoRefocusOnOcclusion
            RequireForegroundForInput = $policy.RequireForegroundForInput
            BlockedProcessCount       = $policy.BlockedProcesses.Count
            BlockedWindowTitleCount   = $policy.BlockedWindowTitles.Count
            AllowedProcessCount       = $policy.AllowedProcesses.Count
            DangerousKeywordCount     = $policy.DangerousKeywords.Count
            DangerousHotkeyCount      = $policy.DangerousHotkeys.Count
            UnruleActive              = [bool]$unruleState.Active
            Unrule                    = $unruleState
        } | ConvertTo-Json -Depth 4
    }

    'check-guard' {
        $evalAct = if (-not [string]::IsNullOrWhiteSpace($TargetAction)) { $TargetAction } else { 'click' }
        $res = Test-ActionGuard -EvalAction $evalAct -TargetTitle $Title -TargetProcess $ProcessName -ControlName $Name -HotkeyChord $Keys
        $res | ConvertTo-Json -Depth 3
    }

    'unrule' {
        $uPath = Resolve-UnrulePath
        if ($Disable) {
            if (Test-Path $uPath) {
                Remove-Item -Path $uPath -Force -ErrorAction SilentlyContinue
            }
            Write-AuditLog -ActionName 'unrule-disabled' -Details @{ StateFile = $uPath }
            [pscustomobject]@{
                Action    = 'unrule'
                Active    = $false
                StateFile = $uPath
                Message   = 'unrule mode disabled; policy guardrails restored.'
            } | ConvertTo-Json -Depth 3
            return
        }

        if ($Enable) {
            if ([string]::IsNullOrWhiteSpace($Reason)) {
                throw "Provide -Reason explaining why the user granted unrule authority."
            }
            $dir = Split-Path -Parent $uPath
            if ($dir -and -not (Test-Path $dir)) {
                New-Item -ItemType Directory -Path $dir -Force | Out-Null
            }
            $now = [DateTimeOffset]::Now
            $expires = if ($DurationMinutes -gt 0) { $now.AddMinutes($DurationMinutes).ToString('o') } else { $null }
            $payload = [pscustomobject]@{
                Active          = $true
                Reason          = $Reason
                ActivatedAt     = $now.ToString('o')
                ExpiresAt       = $expires
                DurationMinutes = $DurationMinutes
                ImpactChecklist = $script:ImpactChecklist
            }
            $json = $payload | ConvertTo-Json -Depth 4
            Set-Content -Path $uPath -Value $json -Encoding UTF8
            Write-AuditLog -ActionName 'unrule-enabled' -Details @{ Reason = $Reason; DurationMinutes = $DurationMinutes; StateFile = $uPath }
            [pscustomobject]@{
                Action          = 'unrule'
                Active          = $true
                StateFile       = $uPath
                Reason          = $Reason
                ActivatedAt     = $payload.ActivatedAt
                ExpiresAt       = $expires
                ImpactChecklist = $script:ImpactChecklist
            } | ConvertTo-Json -Depth 4
            return
        }

        $st = Get-UnruleState
        [pscustomobject]@{
            Action          = 'unrule'
            Active          = [bool]$st.Active
            Source          = $st.Source
            StateFile       = $st.StateFile
            Reason          = $st.Reason
            ActivatedAt     = $st.ActivatedAt
            ExpiresAt       = $st.ExpiresAt
            ImpactChecklist = $script:ImpactChecklist
        } | ConvertTo-Json -Depth 4
    }

    'screen-info' {
        $pt = New-Object ComputerUseNative+POINT
        [ComputerUseNative]::GetCursorPos([ref]$pt) | Out-Null
        $screens = @([System.Windows.Forms.Screen]::AllScreens | ForEach-Object {
            [pscustomobject]@{
                DeviceName = $_.DeviceName
                Primary    = $_.Primary
                X          = $_.Bounds.X
                Y          = $_.Bounds.Y
                Width      = $_.Bounds.Width
                Height     = $_.Bounds.Height
            }
        })
        $vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
        [pscustomobject]@{
            VirtualScreen = @{ X = $vs.X; Y = $vs.Y; Width = $vs.Width; Height = $vs.Height }
            Cursor        = @{ X = $pt.X; Y = $pt.Y }
            Screens       = $screens
        } | ConvertTo-Json -Depth 4
    }

    'screenshot' {
        if ([string]::IsNullOrWhiteSpace($OutFile)) {
            $OutFile = Join-Path $env:TEMP ("computer_use_" + (Get-Date -Format 'yyyyMMdd_HHmmss') + ".png")
        }
        $dir = Split-Path -Parent $OutFile
        if ($dir -and -not (Test-Path $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
        $bounds = Get-CaptureBounds
        $cap = Capture-RegionBitmap -CapX $bounds.X -CapY $bounds.Y -CapW $bounds.W -CapH $bounds.H -TargetHwnd $bounds.Hwnd -PreferPrintWindow ([bool]$UsePrintWindow)
        $bmp = $cap.Bitmap
        $gfx = $cap.Graphics
        $finalBmp = $bmp
        try {
            if ($Grid) {
                $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(110, 255, 0, 0), 1)
                $font = New-Object System.Drawing.Font('Consolas', 10, [System.Drawing.FontStyle]::Bold)
                $bgBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(165, 0, 0, 0))
                $fgBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Yellow)
                try {
                    for ($gx = 0; $gx -lt $bounds.W; $gx += $GridStep) {
                        $gfx.DrawLine($pen, $gx, 0, $gx, $bounds.H)
                        $label = "$($bounds.X + $gx)"
                        $gfx.FillRectangle($bgBrush, $gx + 2, 2, 42, 16)
                        $gfx.DrawString($label, $font, $fgBrush, $gx + 3, 2)
                    }
                    for ($gy = 0; $gy -lt $bounds.H; $gy += $GridStep) {
                        $gfx.DrawLine($pen, 0, $gy, $bounds.W, $gy)
                        $label = "$($bounds.Y + $gy)"
                        $gfx.FillRectangle($bgBrush, 2, $gy + 2, 42, 16)
                        $gfx.DrawString($label, $font, $fgBrush, 3, $gy + 2)
                    }
                } finally {
                    $pen.Dispose(); $font.Dispose(); $bgBrush.Dispose(); $fgBrush.Dispose()
                }
            }
            $resized = Resize-BitmapIfNeeded -SourceBmp $bmp -TargetMaxWidth $MaxWidth
            $finalBmp = $resized.Bitmap
            $finalBmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
            Write-AuditLog -ActionName 'screenshot' -Details @{ OutFile = $OutFile; Width = $finalBmp.Width; Height = $finalBmp.Height; Method = $cap.Method }
            [pscustomobject]@{
                SavedTo        = (Resolve-Path $OutFile).Path
                CaptureMethod  = $cap.Method
                Width          = $finalBmp.Width
                Height         = $finalBmp.Height
                OriginalWidth  = $bounds.W
                OriginalHeight = $bounds.H
                ScaleX         = $resized.ScaleX
                ScaleY         = $resized.ScaleY
                OffsetX        = $bounds.X
                OffsetY        = $bounds.Y
                Grid           = [bool]$Grid
            } | ConvertTo-Json -Depth 3
        } finally {
            if ($finalBmp -ne $bmp) { $finalBmp.Dispose() }
            $gfx.Dispose()
            $bmp.Dispose()
        }
    }

    'annotate' {
        if ([string]::IsNullOrWhiteSpace($OutFile)) {
            $OutFile = Join-Path $env:TEMP 'computer_use_annotated.png'
        }
        $sf = Resolve-DefaultStateFile
        foreach ($p in @($OutFile, $sf)) {
            $dir = Split-Path -Parent $p
            if ($dir -and -not (Test-Path $dir)) {
                New-Item -ItemType Directory -Path $dir -Force | Out-Null
            }
        }

        $hWnd = Resolve-TargetHandle
        $winMeta = Get-WindowMetadataByHandle $hWnd
        $nodes = Get-UiaElements -Handle $hWnd -DepthLimit $MaxDepth -NodeLimit $MaxNodes -InteractiveOnly (-not [bool]$AllControls)
        $bounds = Get-CaptureBounds
        $cap = Capture-RegionBitmap -CapX $bounds.X -CapY $bounds.Y -CapW $bounds.W -CapH $bounds.H -TargetHwnd $bounds.Hwnd -PreferPrintWindow ([bool]$UsePrintWindow)
        $bmp = $cap.Bitmap
        $gfx = $cap.Graphics
        $finalBmp = $bmp

        $elements = New-Object System.Collections.Generic.List[object]
        $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(220, 0, 180, 255), 2)
        $badgeBg = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(230, 200, 30, 30))
        $badgeFg = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
        $font = New-Object System.Drawing.Font('Consolas', 10, [System.Drawing.FontStyle]::Bold)

        try {
            $idx = 1
            foreach ($n in $nodes) {
                $rx = $n.Rect.X - $bounds.X
                $ry = $n.Rect.Y - $bounds.Y
                $rw = $n.Rect.W
                $rh = $n.Rect.H
                if ($rx + $rw -le 0 -or $ry + $rh -le 0 -or $rx -ge $bounds.W -or $ry -ge $bounds.H) {
                    continue
                }
                $clampedX = [Math]::Max(0, $rx)
                $clampedY = [Math]::Max(0, $ry)
                $clampedW = [Math]::Min($bounds.W - $clampedX, $rw)
                $clampedH = [Math]::Min($bounds.H - $clampedY, $rh)
                if ($clampedW -lt 4 -or $clampedH -lt 4) { continue }

                $gfx.DrawRectangle($pen, $clampedX, $clampedY, $clampedW, $clampedH)
                $tag = "$idx"
                $tagW = [Math]::Max(18, ($tag.Length * 9) + 8)
                $tagX = [Math]::Max(0, [Math]::Min($bounds.W - $tagW, $clampedX))
                $tagY = if ($clampedY -ge 18) { $clampedY - 18 } else { $clampedY }
                $gfx.FillRectangle($badgeBg, $tagX, $tagY, $tagW, 18)
                $gfx.DrawString($tag, $font, $badgeFg, $tagX + 3, $tagY + 1)

                $elements.Add([pscustomobject]@{
                    Id           = $idx
                    ControlType  = $n.ControlType
                    Name         = $n.Name
                    AutomationId = $n.AutomationId
                    Enabled      = $n.Enabled
                    CenterX      = $n.CenterX
                    CenterY      = $n.CenterY
                    Rect         = $n.Rect
                })
                $idx++
            }

            $resized = Resize-BitmapIfNeeded -SourceBmp $bmp -TargetMaxWidth $MaxWidth
            $finalBmp = $resized.Bitmap
            $finalBmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)

            $payload = [pscustomobject]@{
                SavedTo        = (Resolve-Path $OutFile).Path
                StateFile      = $sf
                CaptureMethod  = $cap.Method
                TargetHwnd     = $winMeta.Hwnd
                TargetPid      = $winMeta.Pid
                TargetProcess  = $winMeta.Process
                TargetTitle    = $winMeta.Title
                Width          = $finalBmp.Width
                Height         = $finalBmp.Height
                OriginalWidth  = $bounds.W
                OriginalHeight = $bounds.H
                ScaleX         = $resized.ScaleX
                ScaleY         = $resized.ScaleY
                OffsetX        = $bounds.X
                OffsetY        = $bounds.Y
                ElementCount   = $elements.Count
                Elements       = @($elements)
            }
            $json = $payload | ConvertTo-Json -Depth 5
            Set-Content -Path $sf -Value $json -Encoding UTF8
            Write-AuditLog -ActionName 'annotate' -Details @{ ElementCount = $elements.Count; OutFile = $OutFile; TargetTitle = $winMeta.Title }
            $json
        } finally {
            $pen.Dispose(); $badgeBg.Dispose(); $badgeFg.Dispose(); $font.Dispose()
            if ($finalBmp -ne $bmp) { $finalBmp.Dispose() }
            $gfx.Dispose()
            $bmp.Dispose()
        }
    }

    'windows' {
        $wins = @(Get-AllWindowRecords)
        ConvertTo-Json -InputObject $wins -Depth 3
    }

    'focus' {
        $win = Find-TargetWindow
        if (-not $win) {
            throw "No visible window matched Title='$Title' TargetPid=$TargetPid"
        }
        Assert-ActionAllowed -EvalAction 'focus' -TargetTitle $win.Title -TargetProcess $win.Process | Out-Null
        $ok = [ComputerUseNative]::FocusWindow([IntPtr]$win.Hwnd)
        Write-AuditLog -ActionName 'focus' -Details @{ Title = $win.Title; Pid = $win.Pid; Focused = $ok }
        [pscustomobject]@{
            Focused = $ok
            Title   = $win.Title
            Pid     = $win.Pid
            Hwnd    = $win.Hwnd
        } | ConvertTo-Json -Depth 3
    }

    'launch' {
        if ([string]::IsNullOrWhiteSpace($App)) {
            throw "Provide -App (executable name or path) for launch."
        }
        Assert-ActionAllowed -EvalAction 'launch' -TargetTitle $App -TargetProcess $App | Out-Null
        $spParams = @{ FilePath = $App; PassThru = $true }
        if (-not [string]::IsNullOrWhiteSpace($AppArgs)) {
            $spParams['ArgumentList'] = $AppArgs
        }
        if (-not [string]::IsNullOrWhiteSpace($WorkingDir)) {
            $spParams['WorkingDirectory'] = $WorkingDir
        }
        $proc = Start-Process @spParams
        Write-AuditLog -ActionName 'launch' -Details @{ App = $App; Pid = $proc.Id }
        [pscustomobject]@{
            Launched    = $true
            Pid         = $proc.Id
            ProcessName = $proc.ProcessName
            App         = $App
        } | ConvertTo-Json -Depth 3
    }

    'window-state' {
        $win = Find-TargetWindow
        if (-not $win) {
            throw "No visible window matched Title='$Title' TargetPid=$TargetPid"
        }
        Assert-ActionAllowed -EvalAction 'window-state' -TargetTitle $win.Title -TargetProcess $win.Process | Out-Null
        $hWnd = [IntPtr]$win.Hwnd
        if ($State -eq 'maximize') {
            [ComputerUseNative]::ShowWindow($hWnd, [ComputerUseNative]::SW_MAXIMIZE) | Out-Null
        } elseif ($State -eq 'minimize') {
            [ComputerUseNative]::ShowWindow($hWnd, [ComputerUseNative]::SW_MINIMIZE) | Out-Null
        } elseif ($State -eq 'restore') {
            [ComputerUseNative]::ShowWindow($hWnd, [ComputerUseNative]::SW_RESTORE) | Out-Null
        }
        if ($null -ne $X -and $null -ne $Y -and $null -ne $Width -and $null -ne $Height) {
            [ComputerUseNative]::MoveWindow($hWnd, $X.Value, $Y.Value, $Width.Value, $Height.Value, $true) | Out-Null
        }
        $rect = New-Object ComputerUseNative+RECT
        [ComputerUseNative]::GetWindowRect($hWnd, [ref]$rect) | Out-Null
        Write-AuditLog -ActionName 'window-state' -Details @{ Title = $win.Title; State = $State }
        [pscustomobject]@{
            Title  = $win.Title
            Pid    = $win.Pid
            State  = $State
            X      = $rect.Left
            Y      = $rect.Top
            Width  = ($rect.Right - $rect.Left)
            Height = ($rect.Bottom - $rect.Top)
        } | ConvertTo-Json -Depth 3
    }

    'wait-window' {
        if ([string]::IsNullOrWhiteSpace($Title) -and $TargetPid -le 0) {
            throw "Provide -Title or -TargetPid for wait-window."
        }
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        while ($sw.ElapsedMilliseconds -lt $TimeoutMs) {
            $win = Find-TargetWindow
            if ($win) {
                [pscustomobject]@{
                    Found     = $true
                    ElapsedMs = $sw.ElapsedMilliseconds
                    Window    = $win
                } | ConvertTo-Json -Depth 4
                return
            }
            Start-Sleep -Milliseconds $PollMs
        }
        throw "Timed out after ${TimeoutMs}ms waiting for window Title='$Title' TargetPid=$TargetPid."
    }

    'close-window' {
        $win = Find-TargetWindow
        if (-not $win) {
            throw "No visible window matched Title='$Title' TargetPid=$TargetPid"
        }
        Assert-ActionAllowed -EvalAction 'close-window' -TargetTitle $win.Title -TargetProcess $win.Process | Out-Null
        $sent = [ComputerUseNative]::PostMessage([IntPtr]$win.Hwnd, [ComputerUseNative]::WM_CLOSE, [IntPtr]::Zero, [IntPtr]::Zero)
        Write-AuditLog -ActionName 'close-window' -Details @{ Title = $win.Title; Pid = $win.Pid }
        [pscustomobject]@{
            CloseRequested = $sent
            Title          = $win.Title
            Pid            = $win.Pid
        } | ConvertTo-Json -Depth 3
    }

    'ui-tree' {
        $hWnd = Resolve-TargetHandle
        $nodes = Get-UiaElements -Handle $hWnd -DepthLimit $MaxDepth -NodeLimit $MaxNodes -InteractiveOnly $false
        $clean = @($nodes | ForEach-Object {
            [pscustomobject]@{
                Depth        = $_.Depth
                ControlType  = $_.ControlType
                Name         = $_.Name
                AutomationId = $_.AutomationId
                Enabled      = $_.Enabled
                CenterX      = $_.CenterX
                CenterY      = $_.CenterY
                Rect         = $_.Rect
            }
        })
        ConvertTo-Json -InputObject $clean -Depth 4
    }

    'find' {
        if ([string]::IsNullOrWhiteSpace($Name) -and [string]::IsNullOrWhiteSpace($ControlType)) {
            throw "Provide -Name and/or -ControlType for find."
        }
        $hWnd = Resolve-TargetHandle
        $nodes = Get-UiaElements -Handle $hWnd -DepthLimit $MaxDepth -NodeLimit 300 -InteractiveOnly $false
        $matches = @($nodes | Where-Object {
            ([string]::IsNullOrWhiteSpace($Name) -or ($_.Name -like "*$Name*") -or ($_.AutomationId -like "*$Name*")) -and
            ([string]::IsNullOrWhiteSpace($ControlType) -or ($_.ControlType -ieq $ControlType))
        } | Select-Object -First $MaxNodes | ForEach-Object {
            [pscustomobject]@{
                ControlType  = $_.ControlType
                Name         = $_.Name
                AutomationId = $_.AutomationId
                Enabled      = $_.Enabled
                CenterX      = $_.CenterX
                CenterY      = $_.CenterY
                Rect         = $_.Rect
                Patterns     = Get-SupportedPatternNames $_.Element
            }
        })
        ConvertTo-Json -InputObject $matches -Depth 4
    }

    'invoke' {
        [ComputerUseNative]::CheckFailSafe()
        $target = Resolve-TargetElement
        Assert-ActionAllowed -EvalAction 'invoke' -TargetTitle $target.TargetTitle -TargetProcess $target.TargetProcess -ControlName $target.Label -ControlAutoId $target.AutomationId | Out-Null

        $method = $null
        if ($target.UiaNode) {
            $el = $target.UiaNode.Element
            try {
                $inv = $el.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)
                $inv.Invoke()
                $method = 'InvokePattern'
            } catch {}
            if (-not $method) {
                try {
                    $tog = $el.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
                    $tog.Toggle()
                    $method = 'TogglePattern'
                } catch {}
            }
            if (-not $method) {
                try {
                    $sel = $el.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern)
                    $sel.Select()
                    $method = 'SelectionItemPattern'
                } catch {}
            }
            if (-not $method) {
                try {
                    $exp = $el.GetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern)
                    if ($exp.Current.ExpandCollapseState -eq [System.Windows.Automation.ExpandCollapseState]::Collapsed) {
                        $exp.Expand()
                    } else {
                        $exp.Collapse()
                    }
                    $method = 'ExpandCollapsePattern'
                } catch {}
            }
        }

        if (-not $method) {
            if ($FallbackClick) {
                Assert-PointNotOccluded -TargetHwnd $target.TargetHwnd -TargetTitle $target.TargetTitle -CheckX $target.CenterX -CheckY $target.CenterY
                Invoke-PhysicalClick -ClickX $target.CenterX -ClickY $target.CenterY -ClickButton 'left' -IsDouble $false
                $method = 'PhysicalClickFallback'
            } else {
                throw "Target element '$($target.Label)' ($($target.Type)) does not support Invoke/Toggle/Selection/ExpandCollapse. Re-run with -FallbackClick or use click-id."
            }
        }

        Write-AuditLog -ActionName 'invoke' -Details @{ Label = $target.Label; Method = $method; X = $target.CenterX; Y = $target.CenterY }
        [pscustomobject]@{
            Action  = 'invoke'
            Method  = $method
            Label   = $target.Label
            Type    = $target.Type
            CenterX = $target.CenterX
            CenterY = $target.CenterY
        } | ConvertTo-Json -Depth 3
    }

    'set-value' {
        [ComputerUseNative]::CheckFailSafe()
        $target = Resolve-TargetElement
        Assert-ActionAllowed -EvalAction 'set-value' -TargetTitle $target.TargetTitle -TargetProcess $target.TargetProcess -ControlName $target.Label -ControlAutoId $target.AutomationId | Out-Null

        $method = $null
        if ($target.UiaNode) {
            try {
                $vp = $target.UiaNode.Element.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern)
                $vp.SetValue($Text)
                $method = 'ValuePattern'
            } catch {}
        }

        if (-not $method) {
            Assert-PointNotOccluded -TargetHwnd $target.TargetHwnd -TargetTitle $target.TargetTitle -CheckX $target.CenterX -CheckY $target.CenterY
            Invoke-PhysicalClick -ClickX $target.CenterX -ClickY $target.CenterY -ClickButton 'left' -IsDouble $false
            Start-Sleep -Milliseconds 60
            Assert-TargetForeground -TargetHwnd $target.TargetHwnd -TargetTitle $target.TargetTitle
            $ctrl = Resolve-VirtualKey 'ctrl'
            $aKey = Resolve-VirtualKey 'a'
            [ComputerUseNative]::SendKeyChord([uint16[]]@($ctrl, $aKey))
            Start-Sleep -Milliseconds 30
            if ($UseClipboard) {
                Send-TextViaClipboard -InputText $Text
                $method = 'ClickAndPaste'
            } else {
                [ComputerUseNative]::SendUnicodeText($Text)
                $method = 'ClickAndType'
            }
        }

        Write-AuditLog -ActionName 'set-value' -Details @{ Label = $target.Label; Method = $method; TextLength = $Text.Length }
        [pscustomobject]@{
            Action     = 'set-value'
            Method     = $method
            Label      = $target.Label
            TextLength = $Text.Length
        } | ConvertTo-Json -Depth 3
    }

    'read-text' {
        $hWnd = Resolve-TargetHandle
        $nodes = Get-UiaElements -Handle $hWnd -DepthLimit $MaxDepth -NodeLimit ($MaxNodes * 2) -InteractiveOnly $false
        $lines = New-Object System.Collections.Generic.List[string]
        $seen = New-Object System.Collections.Generic.HashSet[string]

        foreach ($n in $nodes) {
            $el = $n.Element
            try {
                $tp = $el.GetCurrentPattern([System.Windows.Automation.TextPattern]::Pattern)
                $docText = $tp.DocumentRange.GetText(8192)
                if (-not [string]::IsNullOrWhiteSpace($docText)) {
                    $trimmed = $docText.Trim()
                    if ($seen.Add($trimmed)) { $lines.Add($trimmed) }
                }
            } catch {}
            try {
                $vp = $el.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern)
                $val = $vp.Current.Value
                if (-not [string]::IsNullOrWhiteSpace($val)) {
                    $trimmed = $val.Trim()
                    if ($seen.Add($trimmed)) { $lines.Add($trimmed) }
                }
            } catch {}
            if (-not [string]::IsNullOrWhiteSpace($n.Name)) {
                $trimmed = $n.Name.Trim()
                if ($seen.Add($trimmed)) { $lines.Add($trimmed) }
            }
        }

        [pscustomobject]@{
            LineCount = $lines.Count
            Lines     = @($lines)
            Text      = ($lines -join "`n")
        } | ConvertTo-Json -Depth 4
    }

    'move' {
        [ComputerUseNative]::CheckFailSafe()
        if ($null -eq $X -or $null -eq $Y) { throw "Provide -X and -Y for move." }
        Assert-ActionAllowed -EvalAction 'move' | Out-Null
        [ComputerUseNative]::SetCursorPos($X.Value, $Y.Value) | Out-Null
        Write-AuditLog -ActionName 'move' -Details @{ X = $X.Value; Y = $Y.Value }
        [pscustomobject]@{ Action = 'move'; X = $X.Value; Y = $Y.Value } | ConvertTo-Json
    }

    'click' {
        [ComputerUseNative]::CheckFailSafe()
        if ($null -ne $X -and $null -ne $Y) {
            $cx = $X.Value; $cy = $Y.Value
        } else {
            $pt = New-Object ComputerUseNative+POINT
            [ComputerUseNative]::GetCursorPos([ref]$pt) | Out-Null
            $cx = $pt.X; $cy = $pt.Y
        }

        $targetHwnd = 0
        $targetTitle = ''
        $targetProc = ''
        if (-not [string]::IsNullOrWhiteSpace($Title) -or $TargetPid -gt 0) {
            $win = Find-TargetWindow
            if (-not $win) {
                throw "No visible window matched Title='$Title' TargetPid=$TargetPid"
            }
            $targetHwnd = [long]$win.Hwnd
            $targetTitle = $win.Title
            $targetProc = $win.Process
        }

        $probe = Probe-PointTarget -px $cx -py $cy
        if ([string]::IsNullOrWhiteSpace($targetTitle)) { $targetTitle = $probe.Title }
        if ([string]::IsNullOrWhiteSpace($targetProc)) { $targetProc = $probe.Process }

        Assert-ActionAllowed -EvalAction 'click' -TargetTitle $targetTitle -TargetProcess $targetProc -ControlName $probe.ControlName -ControlAutoId $probe.ControlAutoId | Out-Null
        if ($targetHwnd -gt 0) {
            Assert-PointNotOccluded -TargetHwnd $targetHwnd -TargetTitle $targetTitle -CheckX $cx -CheckY $cy
        }

        Invoke-PhysicalClick -ClickX $cx -ClickY $cy -ClickButton $Button -IsDouble ([bool]$Double)
        Write-AuditLog -ActionName 'click' -Details @{ Button = $Button; Double = [bool]$Double; X = $cx; Y = $cy; Title = $targetTitle }
        [pscustomobject]@{ Action = 'click'; Button = $Button; Double = [bool]$Double; X = $cx; Y = $cy } | ConvertTo-Json
    }

    'click-id' {
        if ($null -eq $Id) { throw "Provide -Id (from annotate) for click-id." }
        $target = Resolve-TargetElement
        Assert-ActionAllowed -EvalAction 'click-id' -TargetTitle $target.TargetTitle -TargetProcess $target.TargetProcess -ControlName $target.Label -ControlAutoId $target.AutomationId | Out-Null
        Assert-PointNotOccluded -TargetHwnd $target.TargetHwnd -TargetTitle $target.TargetTitle -CheckX $target.CenterX -CheckY $target.CenterY
        Invoke-PhysicalClick -ClickX $target.CenterX -ClickY $target.CenterY -ClickButton $Button -IsDouble ([bool]$Double)
        Write-AuditLog -ActionName 'click-id' -Details @{ Id = $Id.Value; Label = $target.Label; X = $target.CenterX; Y = $target.CenterY }
        [pscustomobject]@{
            Action  = 'click-id'
            Id      = $Id.Value
            Label   = $target.Label
            Type    = $target.Type
            Button  = $Button
            Double  = [bool]$Double
            X       = $target.CenterX
            Y       = $target.CenterY
        } | ConvertTo-Json -Depth 3
    }

    'drag' {
        [ComputerUseNative]::CheckFailSafe()
        if ($null -eq $X -or $null -eq $Y -or $null -eq $ToX -or $null -eq $ToY) {
            throw "Provide -X, -Y, -ToX, and -ToY for drag."
        }
        $targetHwnd = 0
        $targetTitle = ''
        $targetProc = ''
        if (-not [string]::IsNullOrWhiteSpace($Title) -or $TargetPid -gt 0) {
            $win = Find-TargetWindow
            if (-not $win) {
                throw "No visible window matched Title='$Title' TargetPid=$TargetPid"
            }
            $targetHwnd = [long]$win.Hwnd
            $targetTitle = $win.Title
            $targetProc = $win.Process
        } else {
            $probe = Probe-PointTarget -px $X.Value -py $Y.Value
            $targetTitle = $probe.Title
            $targetProc = $probe.Process
        }
        Assert-ActionAllowed -EvalAction 'drag' -TargetTitle $targetTitle -TargetProcess $targetProc | Out-Null
        if ($targetHwnd -gt 0) {
            Assert-PointNotOccluded -TargetHwnd $targetHwnd -TargetTitle $targetTitle -CheckX $X.Value -CheckY $Y.Value
        }

        [ComputerUseNative]::SetCursorPos($X.Value, $Y.Value) | Out-Null
        Start-Sleep -Milliseconds 40
        [ComputerUseNative]::MouseEvent([ComputerUseNative]::MOUSEEVENTF_LEFTDOWN)
        Start-Sleep -Milliseconds 60
        $steps = 12
        for ($i = 1; $i -le $steps; $i++) {
            [ComputerUseNative]::CheckFailSafe()
            $nx = [int][Math]::Round($X.Value + (($ToX.Value - $X.Value) * $i / $steps))
            $ny = [int][Math]::Round($Y.Value + (($ToY.Value - $Y.Value) * $i / $steps))
            [ComputerUseNative]::SetCursorPos($nx, $ny) | Out-Null
            Start-Sleep -Milliseconds 15
        }
        [ComputerUseNative]::MouseEvent([ComputerUseNative]::MOUSEEVENTF_LEFTUP)
        Write-AuditLog -ActionName 'drag' -Details @{ FromX = $X.Value; FromY = $Y.Value; ToX = $ToX.Value; ToY = $ToY.Value }
        [pscustomobject]@{ Action = 'drag'; From = @($X.Value, $Y.Value); To = @($ToX.Value, $ToY.Value) } | ConvertTo-Json
    }

    'scroll' {
        [ComputerUseNative]::CheckFailSafe()
        $targetHwnd = 0
        $targetTitle = ''
        $targetProc = ''
        if (-not [string]::IsNullOrWhiteSpace($Title) -or $TargetPid -gt 0) {
            $win = Find-TargetWindow
            if (-not $win) {
                throw "No visible window matched Title='$Title' TargetPid=$TargetPid"
            }
            $targetHwnd = [long]$win.Hwnd
            $targetTitle = $win.Title
            $targetProc = $win.Process
        }
        Assert-ActionAllowed -EvalAction 'scroll' -TargetTitle $targetTitle -TargetProcess $targetProc | Out-Null
        if ($null -ne $X -and $null -ne $Y) {
            if ($targetHwnd -gt 0) {
                Assert-PointNotOccluded -TargetHwnd $targetHwnd -TargetTitle $targetTitle -CheckX $X.Value -CheckY $Y.Value
            }
            [ComputerUseNative]::SetCursorPos($X.Value, $Y.Value) | Out-Null
            Start-Sleep -Milliseconds 30
        }
        $wheelFlag = if ($Horizontal) { [ComputerUseNative]::MOUSEEVENTF_HWHEEL } else { [ComputerUseNative]::MOUSEEVENTF_WHEEL }
        $wheelAmount = [uint32]([BitConverter]::ToUInt32([BitConverter]::GetBytes([int]($Delta * 120)), 0))
        [ComputerUseNative]::MouseEvent($wheelFlag, $wheelAmount)
        Write-AuditLog -ActionName 'scroll' -Details @{ Delta = $Delta; Horizontal = [bool]$Horizontal; X = $X; Y = $Y }
        [pscustomobject]@{ Action = 'scroll'; Delta = $Delta; Horizontal = [bool]$Horizontal; X = $X; Y = $Y } | ConvertTo-Json
    }

    'type' {
        [ComputerUseNative]::CheckFailSafe()
        $targetHwnd = 0
        $fgMeta = Get-WindowMetadataByHandle ([ComputerUseNative]::GetRootForegroundWindow())
        $targetTitle = $fgMeta.Title
        $targetProc = $fgMeta.Process
        if (-not [string]::IsNullOrWhiteSpace($Title) -or $TargetPid -gt 0) {
            $win = Find-TargetWindow
            if (-not $win) {
                throw "No visible window matched Title='$Title' TargetPid=$TargetPid"
            }
            $targetHwnd = [long]$win.Hwnd
            $targetTitle = $win.Title
            $targetProc = $win.Process
        }
        Assert-ActionAllowed -EvalAction 'type' -TargetTitle $targetTitle -TargetProcess $targetProc | Out-Null
        if ($targetHwnd -gt 0) {
            Assert-TargetForeground -TargetHwnd $targetHwnd -TargetTitle $targetTitle
        }
        if ($null -eq $Text) { $Text = '' }
        if ($UseClipboard) {
            Send-TextViaClipboard -InputText $Text
        } else {
            [ComputerUseNative]::SendUnicodeText($Text)
        }
        Write-AuditLog -ActionName 'type' -Details @{ Length = $Text.Length; UseClipboard = [bool]$UseClipboard; Title = $targetTitle }
        [pscustomobject]@{ Action = 'type'; Length = $Text.Length; UseClipboard = [bool]$UseClipboard } | ConvertTo-Json
    }

    'hotkey' {
        [ComputerUseNative]::CheckFailSafe()
        if ([string]::IsNullOrWhiteSpace($Keys)) { throw "Provide -Keys (e.g. 'Ctrl+L' or 'Alt+Tab')." }
        $targetHwnd = 0
        $fgMeta = Get-WindowMetadataByHandle ([ComputerUseNative]::GetRootForegroundWindow())
        $targetTitle = $fgMeta.Title
        $targetProc = $fgMeta.Process
        if (-not [string]::IsNullOrWhiteSpace($Title) -or $TargetPid -gt 0) {
            $win = Find-TargetWindow
            if (-not $win) {
                throw "No visible window matched Title='$Title' TargetPid=$TargetPid"
            }
            $targetHwnd = [long]$win.Hwnd
            $targetTitle = $win.Title
            $targetProc = $win.Process
        }
        Assert-ActionAllowed -EvalAction 'hotkey' -TargetTitle $targetTitle -TargetProcess $targetProc -HotkeyChord $Keys | Out-Null
        if ($targetHwnd -gt 0) {
            Assert-TargetForeground -TargetHwnd $targetHwnd -TargetTitle $targetTitle
        }
        $parts = $Keys -split '\+'
        $vks = @()
        foreach ($p in $parts) {
            $vks += (Resolve-VirtualKey $p)
        }
        $times = [Math]::Max(1, $Repeat)
        for ($r = 0; $r -lt $times; $r++) {
            [ComputerUseNative]::CheckFailSafe()
            [ComputerUseNative]::SendKeyChord([uint16[]]$vks)
            if ($r -lt ($times - 1)) { Start-Sleep -Milliseconds 50 }
        }
        Write-AuditLog -ActionName 'hotkey' -Details @{ Keys = $Keys; Repeat = $times; Title = $targetTitle }
        [pscustomobject]@{ Action = 'hotkey'; Keys = $Keys; Repeat = $times } | ConvertTo-Json
    }

    'clipboard-get' {
        $val = Get-Clipboard -Raw -ErrorAction SilentlyContinue
        if ($null -eq $val) { $val = '' }
        [pscustomobject]@{
            Action = 'clipboard-get'
            Length = $val.Length
            Text   = $val
        } | ConvertTo-Json -Depth 3
    }

    'clipboard-set' {
        Assert-ActionAllowed -EvalAction 'clipboard-set' | Out-Null
        if ($null -eq $Text) { $Text = '' }
        Set-Clipboard -Value $Text
        Write-AuditLog -ActionName 'clipboard-set' -Details @{ Length = $Text.Length }
        [pscustomobject]@{
            Action = 'clipboard-set'
            Length = $Text.Length
        } | ConvertTo-Json -Depth 3
    }

    'wait' {
        Start-Sleep -Milliseconds $Ms
        [pscustomobject]@{ Action = 'wait'; Ms = $Ms } | ConvertTo-Json
    }
}
