using Microsoft.Win32;

namespace LynkKey;

/// <summary>Lynk Key at login: the icon by the clock, the shortcuts and the hints. Typing needs none of it.
/// </summary>
internal static class LoginStart
{
    private const string Name = "Lynk Key", Quiet = " --background";
    private const string Run = @"Software\Microsoft\Windows\CurrentVersion\Run";
    /// <summary>Where Windows keeps what the user turned off in the Task Manager or in Settings.</summary>
    private const string Approved = @"Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run";

    private static string? Command => Registry.GetValue($@"HKEY_CURRENT_USER\{Run}", Name, null) as string;

    public static bool IsOn => Command is not null
        // The first byte is odd when it is turned off.
        && (Registry.GetValue($@"HKEY_CURRENT_USER\{Approved}", Name, null) is not byte[] { Length: > 0 } state || state[0] % 2 == 0);

    public static bool ShowsWindow => Command is { } command && !command.EndsWith(Quiet, StringComparison.Ordinal);

    public static void Set(bool isOn, bool showsWindow = false)
    {
        using var run = Registry.CurrentUser.CreateSubKey(Run);
        if (isOn) run.SetValue(Name, $"\"{Environment.ProcessPath}\"{(showsWindow ? "" : Quiet)}");
        else run.DeleteValue(Name, throwOnMissingValue: false);
        using var approved = Registry.CurrentUser.OpenSubKey(Approved, writable: true);
        approved?.DeleteValue(Name, throwOnMissingValue: false);
    }
}
