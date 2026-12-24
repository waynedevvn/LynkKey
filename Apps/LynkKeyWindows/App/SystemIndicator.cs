using System.Runtime.InteropServices;
using Microsoft.Win32;

namespace LynkKey;

/// <summary>"ENG" and "VIE" by the clock, which Windows shows itself. While the icon of Lynk Key tells the
/// language they are hidden, so that one thing is not told twice, as on the Mac (D2).</summary>
/// <remarks>Windows 11 only: Windows 10 does not tell whether an icon stands in sight or behind the arrow, so
/// there the indicator stays and Lynk Key shows its mark.</remarks>
internal static partial class SystemIndicator
{
    private const uint SetOldBar = 0x1051, KeepAndTell = 3;
    private const string Choices = @"HKEY_CURRENT_USER\Software\Lynk Key", Hidden = "HidesIndicator", Promoted = "PromotedIcon";
    private const string OldBar = @"HKEY_CURRENT_USER\Software\Microsoft\CTF\LangBar", OldBarStatus = "ShowStatus";
    private const string Icons = @"Control Panel\NotifyIconSettings";

    [DllImport("user32.dll", ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool SystemParametersInfoW(uint action, uint number, IntPtr value, uint flags);

    public static bool IsWindows11 => Environment.OSVersion.Version.Build >= 22000;

    /// <summary>Hidden by Lynk Key, and not given back yet.</summary>
    private static bool IsOurs
    {
        get => Registry.GetValue(Choices, Hidden, 0) is 1;
        set => Registry.SetValue(Choices, Hidden, value ? 1 : 0, RegistryValueKind.DWord);
    }

    /// <summary>Windows has its old language bar in place of the indicator. From where Windows keeps it, as
    /// its answer to a call is an old one in another process than the one that changed it.</summary>
    private static bool IsHidden =>
        Registry.GetValue(@"HKEY_CURRENT_USER\Control Panel\Desktop", "UserPreferencesMask", null) is byte[] { Length: > 5 } all
            && (all[5] & 1) != 0;

    /// <summary>True while the icon of Lynk Key is to tell the language. Hides or gives back the indicator
    /// as the settings, the icon and the keyboards of the user now ask.</summary>
    public static bool Follow()
    {
        if (!IsWindows11) return false;
        // The user has turned it on again in the settings of Windows: that is an answer.
        if (IsOurs && !IsHidden)
        {
            IsOurs = false;
            var settings = Settings.Load();
            settings.OneIcon = false;
            settings.Save();
            return false;
        }
        if (Settings.Load().OneIcon && !InputSources.HasOneThatTellsMore() && IsIconInSight())
        {
            if (!IsHidden) Hide();
            return IsHidden;
        }
        GiveBack();
        return false;
    }

    private static void Hide()
    {
        // Else the old bar comes to the top of the screen.
        Registry.SetValue(OldBar, OldBarStatus, 3, RegistryValueKind.DWord);
        IsOurs = SystemParametersInfoW(SetOldBar, 0, new IntPtr(1), KeepAndTell);
    }

    /// <summary>Before Lynk Key goes, whose icon goes with it.</summary>
    public static void GiveBack()
    {
        if (!IsOurs) return;
        IsOurs = false;
        SystemParametersInfoW(SetOldBar, 0, IntPtr.Zero, KeepAndTell);
        using var bar = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\CTF\LangBar", writable: true);
        bar?.DeleteValue(OldBarStatus, throwOnMissingValue: false);
    }

    /// <summary>Windows 11 puts a new icon behind the arrow, where it would tell nothing. Lynk Key takes its own
    /// out once; where the user puts it afterwards stays.</summary>
    private static bool IsIconInSight()
    {
        using var icons = Registry.CurrentUser.OpenSubKey(Icons);
        if (icons is null) return false;
        foreach (var name in icons.GetSubKeyNames())
        {
            using var icon = icons.OpenSubKey(name);
            if (icon?.GetValue("ExecutablePath") is not string path
                || !path.EndsWith(@"\Lynk Key\LynkKey.exe", StringComparison.OrdinalIgnoreCase)) continue;
            if (icon.GetValue("IsPromoted") is 1) return true;
            if (Registry.GetValue(Choices, Promoted, 0) is 1) continue;
            Registry.SetValue(Choices, Promoted, 1, RegistryValueKind.DWord);
            using var own = Registry.CurrentUser.OpenSubKey($@"{Icons}\{name}", writable: true);
            own?.SetValue("IsPromoted", 1, RegistryValueKind.DWord);
            return true;
        }
        return false;
    }
}
