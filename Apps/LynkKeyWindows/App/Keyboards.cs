using System.Runtime.InteropServices;
using Microsoft.Win32;

namespace LynkKey;

/// <summary>Lynk Key in the user's keyboard list of Windows, changed only when they ask (N4).</summary>
public static partial class Keyboards
{
    // From TextService/Globals.h.
    internal const string Service = "{EBB686E6-1601-4278-AF89-DF31DE88DBA2}";
    internal const string Profile = "{9E5CD55F-66F1-45DF-984D-2697800516D6}";

    [DllImport("input.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool InstallLayoutOrTip(string profiles, uint flags);

    [DllImport("user32.dll", ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool UnloadKeyboardLayout(IntPtr layout);

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr LoadKeyboardLayoutW(string layout, uint flags);

    /// <summary>Adds it beside the keyboards there are; true also when it was there.</summary>
    public static bool Add()
    {
        if (!InstallLayoutOrTip($"0x042A:{Service}{Profile}", 0)) return false;
        // Windows takes a moment, and does not change to a keyboard before that.
        for (var wait = 0; wait < 30 && InputSources.IsOn() == false; wait++) Thread.Sleep(100);
        RemoveSpares();
        return true;
    }

    /// <summary>Takes it off the list, for the uninstaller.</summary>
    public static bool Remove()
    {
        var isDone = InstallLayoutOrTip($"0x042A:{Service}{Profile}", 1);
        RemoveSpares(isLeaving: true);
        return isDone;
    }

    /// <summary>With an input method of a language that was not in the list, Windows also loads plain keyboards of
    /// that language, which its settings do not show: one more "VIE" at Win+Space that types no marks. One of
    /// them has to stay under the input method, and none without it. A Vietnamese keyboard that the user
    /// chose is in the settings, and then nothing is touched.</summary>
    public static void RemoveSpares(bool isLeaving = false)
    {
        const string language = "042a";
        try
        {
            using var chosen = Registry.CurrentUser.OpenSubKey(@"Control Panel\International\User Profile");
            string[] vietnamese = [.. (chosen?.GetSubKeyNames() ?? []).SelectMany(name =>
            {
                using var one = chosen!.OpenSubKey(name);
                return one?.GetValueNames() ?? [];
            }).Where(name => name.StartsWith(language + ":", StringComparison.OrdinalIgnoreCase))];
            if (vietnamese.Any(name => name.IndexOf('{') < 0)) return;
            // Another input method of the language stands on one too.
            var isNeeded = isLeaving ? vietnamese.Length > 0 : vietnamese.Length > 0 || InputSources.IsOn() != false;

            using var loaded = Registry.CurrentUser.OpenSubKey(@"Keyboard Layout\Preload", writable: true);
            using var others = Registry.CurrentUser.OpenSubKey(@"Keyboard Layout\Substitutes", writable: true);
            if (loaded is null) return;
            var all = loaded.GetValueNames().Where(name => int.TryParse(name, out _)).OrderBy(int.Parse)
                .Select(name => loaded.GetValue(name) as string ?? "").ToList();
            // The keys each stands for: its own, unless another layout is put in its place.
            string keys(string layout) => others?.GetValue(layout) as string ?? layout;
            IntPtr handle(string layout) => new((long)(int)(Convert.ToUInt32(keys(layout).Substring(4), 16) << 16 | 0x042A));
            var ours = all.Where(layout => layout.EndsWith(language, StringComparison.OrdinalIgnoreCase))
                .OrderByDescending(layout => keys(layout).EndsWith(language, StringComparison.OrdinalIgnoreCase)).ToArray();
            const uint putInPlace = 2;
            // Under the input method, so before the others go.
            if (isNeeded && ours.Length > 0) LoadKeyboardLayoutW(ours[0], putInPlace);
            var stays = isNeeded && ours.Length > 0 ? handle(ours[0]) : IntPtr.Zero;
            var spares = ours.Skip(isNeeded ? 1 : 0).ToArray();
            if (spares.Length == 0) return;
            foreach (var spare in spares)
            {
                // Two entries may stand for the same keys.
                if (handle(spare) != stays) UnloadKeyboardLayout(handle(spare));
                all.Remove(spare);
                others?.DeleteValue(spare, throwOnMissingValue: false);
            }
            foreach (var name in loaded.GetValueNames()) loaded.DeleteValue(name);
            for (var index = 0; index < all.Count; index++) loaded.SetValue($"{index + 1}", all[index]);
        }
        // The list works with a spare one too.
        catch (Exception error) when (error is UnauthorizedAccessException or System.IO.IOException or System.Security.SecurityException or FormatException) { }
    }
}
