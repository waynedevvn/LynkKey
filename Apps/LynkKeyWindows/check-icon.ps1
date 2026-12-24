# Installs a build and checks its icon by the clock: that it tells the language in place of Windows, that
# a click opens and closes its panel, and that Windows has its own indicator back afterwards. Then that
# Win+Space goes between two keyboards only, also after Lynk Key was uninstalled and installed again.
# Side effects: installs, takes the screen, changes the keyboards of this account
#
# Usage: Apps/LynkKeyWindows/check-icon.ps1 -Setup FILE [-Over FOLDER]    (on a PC nobody is typing on)
#   -Over  files of a newer app, copied over the installed ones: a quick look at a change of the app only
# Output: build/icon. Exit status: 0 all as expected, 1 not.
param([Parameter(Mandatory)][string]$Setup, [string]$Over = '')
$ErrorActionPreference = 'Stop'
$out = "$PSScriptRoot/../../build/icon"
New-Item $out -ItemType Directory -Force | Out-Null
$app = "$env:ProgramFiles/Lynk Key/LynkKey.exe"
$isWindows11 = [Environment]::OSVersion.Version.Build -ge 22000
$wrong = 0
Add-Type -AssemblyName System.Drawing, System.Windows.Forms, WindowsBase, UIAutomationClient, UIAutomationTypes
Add-Type @'
using System; using System.Runtime.InteropServices; using System.Text;
public static class Win {
    [DllImport("user32.dll")] static extern void mouse_event(uint f, int x, int y, uint d, IntPtr e);
    [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] static extern void keybd_event(byte k, byte s, uint f, IntPtr e);
    [DllImport("input.dll", CharSet = CharSet.Unicode)] static extern bool InstallLayoutOrTip(string p, uint f);
    public static bool Add(string keyboard) { return InstallLayoutOrTip(keyboard, 0); }
    delegate bool Each(IntPtr w, IntPtr i);
    [DllImport("user32.dll")] static extern bool EnumWindows(Each e, IntPtr i);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr w);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextW(IntPtr w, StringBuilder t, int n);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr w, out uint p);
    public static bool HasPanel(uint process) {
        var found = false;
        EnumWindows((w, i) => { uint p; GetWindowThreadProcessId(w, out p); var t = new StringBuilder(64); GetWindowTextW(w, t, 64);
            if (p == process && IsWindowVisible(w) && t.ToString() == "Lynk Key") found = true; return !found; }, IntPtr.Zero);
        return found;
    }
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowW(string c, string t);
    public struct Edges { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr w, out Edges r);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr w, IntPtr after, int x, int y, int cx, int cy, uint f);
    public static void ClickIn(string kind) {
        var window = FindWindowW(kind, null); Edges r;
        SetWindowPos(window, new IntPtr(-1), 0, 0, 0, 0, 0x13); GetWindowRect(window, out r);
        SetCursorPos((r.Left + r.Right) / 2, (r.Top + r.Bottom) / 2); System.Threading.Thread.Sleep(100);
        mouse_event(2, 0, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(60); mouse_event(4, 0, 0, 0, IntPtr.Zero);
    }
    public static void WinSpace() {
        foreach (var key in new[] { new[] { 0x5B, 0 }, new[] { 0x20, 0 }, new[] { 0x20, 2 }, new[] { 0x5B, 2 } }) {
            keybd_event((byte)key[0], 0, (uint)key[1], IntPtr.Zero); System.Threading.Thread.Sleep(60); }
    }
    // The time in milliseconds until the panel is there, or gone; -1 when that never comes.
    public static int Click(int x, int y, int hold, uint process, bool opens) {
        SetCursorPos(x - 3, y); System.Threading.Thread.Sleep(150); SetCursorPos(x, y); System.Threading.Thread.Sleep(150);
        mouse_event(2, 0, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(hold); mouse_event(4, 0, 0, 0, IntPtr.Zero);
        var clock = System.Diagnostics.Stopwatch.StartNew(); var time = -1;
        while (clock.ElapsedMilliseconds < 1500) {
            var isThere = HasPanel(process);
            if (isThere == opens) { if (time < 0) time = (int)clock.ElapsedMilliseconds; } else time = -1;
            System.Threading.Thread.Sleep(5);
        }
        return time;
    }
}
'@
# Windows shows its old language bar, which Lynk Key keeps hidden, in place of its indicator.
function Test-OldBar { ((Get-ItemProperty 'HKCU:/Control Panel/Desktop').UserPreferencesMask[5] -band 1) -ne 0 }
function Report([string]$what, [bool]$isRight, $detail = '') {
    Write-Host "$(if ($isRight) { 'ok  ' } else { 'FAIL' }) $what $detail"
    if (-not $isRight) { $script:wrong++ }
}
function Save-Screen([string]$name) {
    $all = [Windows.Forms.SystemInformation]::VirtualScreen
    $screen = [Drawing.Bitmap]::new($all.Width, $all.Height)
    $drawing = [Drawing.Graphics]::FromImage($screen)
    $drawing.CopyFromScreen($all.Location, [Drawing.Point]::Empty, $all.Size)
    $screen.Save("$out/$name.png")
    $drawing.Dispose(); $screen.Dispose()
}
function Get-Icon {
    $bar = [Windows.Automation.AutomationElement]::RootElement.FindFirst('Children', [Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::ClassNameProperty, 'Shell_TrayWnd'))
    foreach ($one in $bar.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition)) {
        if ($one.Current.Name -like 'Lynk Key*' -and $one.Current.ControlType -eq [Windows.Automation.ControlType]::Button) { return $one }
    }
}
function Install {
    (Start-Process $Setup '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/LOG=`"$out/install.log`"" -PassThru -Wait).ExitCode | Write-Host
    if ($Over) { Copy-Item "$Over/*" "$env:ProgramFiles/Lynk Key" -Force }
}
# V and E by turns, in the app in front.
function Test-Switching([string]$when) {
    Start-Process notepad
    Start-Sleep 4
    # Windows does not always put it in front; a click does.
    [Win]::ClickIn('Notepad')
    Start-Sleep 1
    $told = [Collections.Generic.List[string]]::new()
    $seen = foreach ($turn in 0..6) {
        if ($turn) { [Win]::WinSpace(); Start-Sleep 2 }
        switch ((Start-Process $app '--language' -PassThru -Wait).ExitCode) { 0 { 'V' } 1 { 'E' } default { "$_" } }
        $told.Add(((Get-Icon).Current.Name -replace 'Lynk Key:? ?', ''))
    }
    Report "Win+Space changes between two keyboards $when" ((-join $seen) -in 'VEVEVEV', 'EVEVEVE') "$(-join $seen); the icon: $($told -join ', ')"
    Stop-Process -Name notepad -Force -ErrorAction Ignore
}

Install
Start-Sleep 3
Save-Screen '1 before'
Report 'Windows has its indicator' (-not (Test-OldBar))
$process = Start-Process $app '--background' -PassThru
Start-Sleep 12
Save-Screen '2 with Lynk Key'
Start-Process $app '--keyboards' -Wait
Get-Content "$env:TEMP/keyboards.txt" | Out-Host
$icon = Get-Icon
Report 'the icon is in sight' ($null -ne $icon -or -not $isWindows11) $icon.Current.Name
Report 'one of the two tells the language' ((Test-OldBar) -eq $isWindows11)
if ($icon) {
    $place = $icon.Current.BoundingRectangle
    $x = [int]($place.X + $place.Width / 2); $y = [int]($place.Y + $place.Height / 2)
    foreach ($hold in 60, 60, 700) {
        $time = [Win]::Click($x, $y, $hold, $process.Id, $true)
        Report "a click of $hold ms opens the panel" ($time -ge 0) "after $time ms"
        Save-Screen "3 panel $hold"
        $time = [Win]::Click($x, $y, $hold, $process.Id, $false)
        Report "the next one closes it" ($time -ge 0) "after $time ms"
    }
}
Test-Switching 'once installed'
# What many Vietnamese users have beside it: the plain keyboard of Windows and its Telex. Lynk Key passes them.
foreach ($spare in @{ Name = 'the plain Vietnamese keyboard'; Id = '042A:0000042A' },
    @{ Name = 'Vietnamese Telex of Windows'; Id = '042A:{C2CB2CF0-AF47-413E-9780-8BC3A3C16068}{5FB02EC5-0A77-4684-B4FA-DEF8A2195628}' }) {
    Write-Host "Added $($spare.Name): $([Win]::Add($spare.Id))"
    Start-Sleep 5
    Start-Process $app '--keyboards' -Wait
    Get-Content "$env:TEMP/keyboards.txt" | Out-Host
    Test-Switching "with $($spare.Name) too"
    Report 'one of the two still tells the language' ((Test-OldBar) -eq $isWindows11)
    Save-Screen "with $($spare.Name)"
}
# The uninstaller ends the app by force, and has to give back the indicator.
$process.Kill(); Start-Sleep 1
Start-Process "$env:ProgramFiles/Lynk Key/unins000.exe" '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -Wait
Start-Sleep 5
Save-Screen '4 after'
Report 'Windows has its indicator back' (-not (Test-OldBar))
Install
$null = Start-Process $app '--background' -PassThru
Start-Sleep 8
Test-Switching 'once installed again'
exit [Math]::Min($wrong, 1)
