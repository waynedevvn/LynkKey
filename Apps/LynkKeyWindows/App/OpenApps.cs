using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Microsoft.Win32;

namespace LynkKey;

/// <summary>The apps with a window open, by the names the settings have for them (`WritingField.App`).</summary>
internal static partial class OpenApps
{
    /// <param name="Id">Its file name in small letters, as "winword.exe".</param>
    public sealed record App(string Id, string Name, ImageSource? Icon);

    private delegate bool EachWindow(IntPtr window, IntPtr info);

    [DllImport("user32.dll")] private static extern bool EnumWindows(EachWindow each, IntPtr info);
    [DllImport("user32.dll")] private static extern bool EnumChildWindows(IntPtr window, EachWindow each, IntPtr info);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] private static extern int GetWindowTextLengthW(IntPtr window);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] private static extern int GetWindowLongW(IntPtr window, int index);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] private static extern IntPtr GetWindow(IntPtr window, uint which);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] private static extern uint GetWindowThreadProcessId(IntPtr window, out uint process);

    /// <summary>What the user may write in, by name. Without the desktop and Lynk Key itself.</summary>
    public static App[] Now()
    {
        var found = new Dictionary<string, App>();
        EnumWindows((window, info) =>
        {
            const int extended = -20, tool = 0x80;
            const uint owner = 4;
            if (!IsWindowVisible(window) || GetWindowTextLengthW(window) == 0 || GetWindow(window, owner) != IntPtr.Zero
                || (GetWindowLongW(window, extended) & tool) != 0) return true;
            if (Of(ProcessOf(window)) is { Id: not "explorer.exe" } app) found.TryAdd(app.Id, app);
            return true;
        }, IntPtr.Zero);
        return [.. found.Values.OrderBy(app => app.Name, StringComparer.CurrentCultureIgnoreCase)];
    }

    /// <summary>The window of an app from the Store belongs to Windows, and what is in it to the app.</summary>
    private static uint ProcessOf(IntPtr window)
    {
        _ = GetWindowThreadProcessId(window, out var host);
        var inside = host;
        EnumChildWindows(window, (child, info) =>
        {
            _ = GetWindowThreadProcessId(child, out var process);
            if (process == host) return true;
            inside = process;
            return false;
        }, IntPtr.Zero);
        return IsStoreHost(host) ? inside : host;
    }

    private static bool IsStoreHost(uint id)
    {
        try
        {
            using var process = Process.GetProcessById((int)id);
            return process.ProcessName.Equals("ApplicationFrameHost", StringComparison.OrdinalIgnoreCase);
        }
        catch (Exception error) when (error is ArgumentException or InvalidOperationException) { return false; }
    }

    private static App? Of(uint id)
    {
        if (id == 0 || id == Environment.ProcessId) return null;
        try
        {
            using var process = Process.GetProcessById((int)id);
            var name = process.ProcessName.ToLowerInvariant() + ".exe";
            string? file = null;
            // A program that runs as administrator does not show its file.
            try { file = process.MainModule?.FileName; }
            catch (Exception) { }
            return name == "applicationframehost.exe" ? null : Of(name, file);
        }
        // It has ended.
        catch (Exception error) when (error is ArgumentException or InvalidOperationException) { return null; }
    }

    private static readonly Dictionary<string, App> Known = [];

    /// <summary>The app the settings call `id`, open or not.</summary>
    public static App Find(string id)
    {
        if (Known.TryGetValue(id, out var known)) return known;
        string? file = null;
        foreach (var root in new[] { "HKEY_CURRENT_USER", "HKEY_LOCAL_MACHINE" })
            file ??= Registry.GetValue($@"{root}\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\{id}", "", null) as string;
        if (file is null)
        {
            foreach (var process in Process.GetProcessesByName(Path.GetFileNameWithoutExtension(id)))
            {
                using (process)
                {
                    try { file ??= process.MainModule?.FileName; }
                    catch (Exception) { }
                }
            }
        }
        return Of(id, file?.Trim('"'));
    }

    private static App Of(string id, string? file)
    {
        if (Known.TryGetValue(id, out var known)) return known;
        var name = Path.GetFileNameWithoutExtension(id);
        if (name.Length > 0) name = char.ToUpperInvariant(name[0]) + name[1..];
        ImageSource? picture = null;
        if (file is not null && File.Exists(file))
        {
            // Files of some apps have no name or icon, or cannot be read.
            try
            {
                if (FileVersionInfo.GetVersionInfo(file).FileDescription is { Length: > 0 } described) name = described.Trim();
                using var icon = System.Drawing.Icon.ExtractAssociatedIcon(file);
                if (icon is not null)
                {
                    picture = Imaging.CreateBitmapSourceFromHIcon(icon.Handle, Int32Rect.Empty, BitmapSizeOptions.FromEmptyOptions());
                    picture.Freeze();
                }
            }
            catch (Exception) { }
        }
        return Known[id] = new App(id, name, picture);
    }
}
