using System.Diagnostics;
using System.Diagnostics.Eventing.Reader;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.Win32;

namespace LynkKey;

/// <summary>An app the report can be about.</summary>
public sealed record ReportedApp(string Name, string? Version, string Path);

/// <summary>What a report says of this PC. Read when the report window opens, kept in memory only (D8).</summary>
/// <param name="Apps">Those with a window, by name.</param>
/// <param name="Last">The one used right before Lynk Key, the likely subject.</param>
/// <param name="Crashes">Of Lynk Key in the last days; null without one.</param>
public sealed partial record ReportFacts(string Windows, ReportedApp[] Apps, ReportedApp? Last, string? Crashes)
{
    private const int CrashDays = 7;

    /// <summary>Slow parts of Windows answer here, so not for the thread of a window.</summary>
    public static ReportFacts Read()
    {
        var apps = OpenApps();
        return new ReportFacts(
            WindowsName(), [.. apps.OrderBy(app => app.Name, StringComparer.CurrentCultureIgnoreCase)],
            apps.FirstOrDefault(), LastCrash());
    }

    /// <summary>How the user types, from the settings and the keyboard list.</summary>
    /// <param name="isOn">Lynk Key is in the keyboard list; null when Windows does not tell.</param>
    public static string Typing(Settings settings, bool? isOn)
    {
        var first = Settings.Of("{}");
        var parts = new List<string>
        {
            settings.TypingMethod switch { "vni" => "VNI", "simpleTelex" => Text.Of("Simple Telex"), _ => "Telex" },
            settings.TonePlacement == "classic" ? "hòa" : "hoà",
        };
        void add(string key, bool now, bool before)
        {
            if (now != before) parts.Add($"{Text.Of(key)}: {Text.Of(now ? "On" : "Off")}");
        }
        add("Mark keys anywhere in the word", settings.FreeMarking, first.FreeMarking);
        add("Leave foreign words as typed", settings.AutoRestore, first.AutoRestore);
        add("Add marks to a finished word", settings.AddMarks, first.AddMarks);
        if (settings.Advanced == "consonantShortcuts") parts.Add(Text.Of("f → ph, g → ng…"));
        if (settings.Advanced == "allowZFWJ") parts.Add(Text.Of("Keep z, f, w, j"));
        if (isOn is { } known) parts.Add(Text.Of(known ? "Lynk is in the keyboard list" : "Lynk is not in the keyboard list"));
        return string.Join(" · ", parts);
    }

    /// <summary>"Windows 11 24H2 (26100.2314)".</summary>
    private static string WindowsName()
    {
        const string key = @"HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion";
        string value(string name) => Registry.GetValue(key, name, null)?.ToString() ?? "";
        var build = Environment.OSVersion.Version.Build;
        // Windows 11 still calls itself Windows 10 there.
        var name = value("InstallationType") == "Server" ? value("ProductName") : build >= 22000 ? "Windows 11" : "Windows 10";
        return string.Join(" ", new[] { name, value("DisplayVersion"), $"({build}.{value("UBR")})" }.Where(part => part.Length > 0));
    }

    // MARK: - Apps

    private const uint NextWindow = 2, OwnerWindow = 4, MayAskName = 0x1000;
    private const int ExtendedStyle = -20, Cloaked = 14;
    private const long ToolWindow = 0x80;

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr GetTopWindow(IntPtr parent);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr GetWindow(IntPtr window, uint relation);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr GetShellWindow();
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll", EntryPoint = "GetWindowTextLengthW", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int GetWindowTextLength(IntPtr window);
    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr GetWindowLong(IntPtr window, int index);
    [DllImport("user32.dll", EntryPoint = "FindWindowExW", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string kind, string? title);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern uint GetWindowThreadProcessId(IntPtr window, out uint process);
    [DllImport("dwmapi.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int DwmGetWindowAttribute(IntPtr window, int attribute, out int value, int size);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr OpenProcess(uint access, [MarshalAs(UnmanagedType.Bool)] bool inherits, uint process);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CloseHandle(IntPtr handle);
    [DllImport("kernel32.dll", EntryPoint = "QueryFullProcessImageNameW", CharSet = CharSet.Unicode, ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool QueryFullProcessImageName(IntPtr process, uint flags, [Out] char[] name, ref uint length);

    /// <summary>The app of every window a person sees, the one used last first.</summary>
    private static List<ReportedApp> OpenApps()
    {
        // The order of the windows can change while it is read.
        const int most = 5000;
        var apps = new List<ReportedApp>();
        var (window, shell) = (GetTopWindow(IntPtr.Zero), GetShellWindow());
        for (var count = 0; window != IntPtr.Zero && count < most; count++, window = GetWindow(window, NextWindow))
        {
            if (window == shell || !IsWindowVisible(window) || GetWindow(window, OwnerWindow) != IntPtr.Zero
                || ((long)GetWindowLong(window, ExtendedStyle) & ToolWindow) != 0 || GetWindowTextLength(window) == 0
                || DwmGetWindowAttribute(window, Cloaked, out var cloaked, sizeof(int)) == 0 && cloaked != 0) continue;
            // Apps of the Store stand in a frame that belongs to Windows.
            var inside = FindWindowEx(window, IntPtr.Zero, "Windows.UI.Core.CoreWindow", null);
            _ = GetWindowThreadProcessId(inside != IntPtr.Zero ? inside : window, out var process);
            if (process == Environment.ProcessId || PathOf(process) is not { } path || apps.Any(app => app.Path == path)) continue;
            apps.Add(AppAt(path));
        }
        return apps;
    }

    private static string? PathOf(uint process)
    {
        var handle = OpenProcess(MayAskName, false, process);
        if (handle == IntPtr.Zero) return null;
        var name = new char[1024];
        var length = (uint)name.Length;
        var isKnown = QueryFullProcessImageName(handle, 0, name, ref length);
        CloseHandle(handle);
        return isKnown ? new string(name, 0, (int)length) : null;
    }

    private static ReportedApp AppAt(string path)
    {
        var name = Path.GetFileNameWithoutExtension(path);
        try
        {
            var info = FileVersionInfo.GetVersionInfo(path);
            var version = info.ProductVersion?.Split('+')[0].Trim();
            return new ReportedApp(
                string.IsNullOrWhiteSpace(info.FileDescription) ? name : info.FileDescription.Trim(),
                string.IsNullOrEmpty(version) ? null : version, path);
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException) { return new ReportedApp(name, null, path); }
    }

    // MARK: - Crashes

    /// <summary>"Once, on 10/12 at 14:02 · 0xc0000005, LynkKeyTextService.dll": from the event log of Windows, where
    /// the text service crashes together with the app it types in. That app is not named (D8).</summary>
    private static string? LastCrash()
    {
        // Places in the event "Application Error" of Windows.
        const int app = 0, module = 3, code = 6, modulePath = 11;
        var query = new EventLogQuery("Application", PathType.LogName,
            "*[System[Provider[@Name='Application Error'] and (EventID=1000) and "
            + $"TimeCreated[timediff(@SystemTime) <= {CrashDays * 24 * 60 * 60 * 1000L}]]]") { ReverseDirection = true };
        try
        {
            using var reader = new EventLogReader(query);
            var (count, newest) = (0, "");
            var time = DateTime.MinValue;
            while (reader.ReadEvent() is { } entry)
            {
                using (entry)
                {
                    string value(int place) => place < entry.Properties.Count ? entry.Properties[place].Value?.ToString() ?? "" : "";
                    if (value(app) != "LynkKey.exe" && !value(modulePath).Contains(@"\Lynk Key\Typing\", StringComparison.OrdinalIgnoreCase)) continue;
                    if (count++ > 0) continue;
                    (newest, time) = ($"0x{value(code).Replace("0x", "")}, {value(module)}", entry.TimeCreated ?? DateTime.Now);
                }
            }
            if (count == 0) return null;
            var when = Text.Of("%@ at %@", time.ToString("dd/MM", CultureInfo.InvariantCulture), time.ToString("HH:mm", CultureInfo.InvariantCulture));
            return (count == 1 ? Text.Of("Once, on %@", when) : Text.Of("%lld times, last on %@", count, when)) + $" · {newest}";
        }
        catch (Exception error) when (error is EventLogException or UnauthorizedAccessException or InvalidOperationException) { return null; }
    }
}
