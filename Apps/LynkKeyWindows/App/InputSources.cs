using System.Runtime.InteropServices;

namespace LynkKey;

/// <summary>`Vietnamese` is Lynk Key; another Vietnamese keyboard is `Spare`.</summary>
internal enum Tongue { Vietnamese, English, Other, Spare }

/// <summary>What the app in front types with.</summary>
/// <param name="Language">The number Windows has for the language.</param>
internal readonly record struct Front(IntPtr Window, Tongue Tongue, int Language);

/// <summary>The keyboard in use, which Windows calls a profile, and changing it for every app at once.</summary>
internal static partial class InputSources
{
    private const int Vietnamese = 0x042A, English = 0x09;
    private const uint TextService = 1, Layout = 2, IsEnabled = 2;
    // For the whole session, whatever language the app in front has now.
    private const uint ForSession = 0x20000000, AnyLanguage = 0x4;
    private static readonly Guid Service = new(Keyboards.Service), Ours = new(Keyboards.Profile);
    private static readonly Guid Keyboard = new("34745C63-B2F0-4784-8B67-5E12C8701A31");

    [StructLayout(LayoutKind.Sequential)]
    private struct Profile
    {
        public uint Type;
        public ushort Language;
        public Guid Service, Id, Category;
        public IntPtr Substitute;
        public uint Abilities;
        public IntPtr Layout;
        public uint Flags;
    }

    [ComImport, Guid("71C6E74D-0F28-11D8-A82A-00065B84435C"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IProfiles
    {
        void Clone(out IProfiles copy);
        [PreserveSig] int Next(uint count, out Profile profile, out uint got);
    }

    [ComImport, Guid("71C6E74C-0F28-11D8-A82A-00065B84435C"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IManager
    {
        [PreserveSig]
        int ActivateProfile(uint type, ushort language, in Guid service, in Guid id, IntPtr layout, uint flags);
        [PreserveSig]
        int DeactivateProfile(uint type, ushort language, in Guid service, in Guid id, IntPtr layout, uint flags);
        [PreserveSig]
        int GetProfile(uint type, ushort language, in Guid service, in Guid id, IntPtr layout, out Profile profile);
        [PreserveSig]
        int EnumProfiles(ushort language, out IProfiles profiles);
        [PreserveSig]
        int ReleaseInputProcessor(in Guid service, uint flags);
        [PreserveSig]
        int RegisterProfile(
            in Guid service, ushort language, in Guid id, IntPtr name, uint nameLength, IntPtr icon, uint iconLength,
            uint iconIndex, IntPtr layout, uint preferred, int isEnabled, uint flags);
        [PreserveSig]
        int UnregisterProfile(in Guid service, ushort language, in Guid id, uint flags);
        [PreserveSig]
        int GetActiveProfile(in Guid category, out Profile profile);
    }

    private static IManager? Manager()
    {
        try
        {
            var type = Type.GetTypeFromCLSID(new Guid("33C53A50-F456-4884-B049-85FD643ECFED"));
            return type is null ? null : Activator.CreateInstance(type) as IManager;
        }
        catch (COMException) { return null; }
    }

    /// <summary>Lynk Key is in the user's keyboard list; null when Windows does not tell.</summary>
    public static bool? IsOn() =>
        Manager() is { } manager
            && manager.GetProfile(TextService, Vietnamese, Service, Ours, IntPtr.Zero, out var own) == 0
            ? (own.Flags & IsEnabled) != 0 : null;

    /// <summary>Lynk Key is the keyboard in use; null when Windows does not tell.</summary>
    public static bool? IsVietnamese() =>
        Manager() is { } manager && manager.GetActiveProfile(Keyboard, out var now) == 0
            ? now.Type == TextService && now.Service == Service : null;

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern uint GetWindowThreadProcessId(IntPtr window, out uint process);

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr GetKeyboardLayout(uint thread);

    [DllImport("user32.dll", EntryPoint = "GetClassNameW", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int GetClassName(IntPtr window, [Out] char[] name, int room);

    /// <summary>Of the app in front, which may differ from app to app; null for the taskbar, for Lynk Key itself
    /// and when Windows does not tell.</summary>
    public static Front? InFront()
    {
        var window = GetForegroundWindow();
        var thread = window == IntPtr.Zero ? 0 : GetWindowThreadProcessId(window, out var process) is var id
            && process != (uint)Environment.ProcessId ? id : 0;
        if (thread == 0) return null;
        var name = new char[64];
        var length = GetClassName(window, name, name.Length);
        if (new string(name, 0, length) is "Shell_TrayWnd" or "Shell_SecondaryTrayWnd" or "NotifyIconOverflowWindow"
            or "TopLevelWindowForOverflowXamlIsland") return null;
        var language = (int)((long)GetKeyboardLayout(thread) & 0xFFFF);
        if (language == 0) return null;
        if ((language & 0x3FF) == English) return new(window, Tongue.English, language);
        if (language != Vietnamese) return new(window, Tongue.Other, language);
        if (IsLynkKeyOn(thread) is { } isOn) return new(window, isOn ? Tongue.Vietnamese : Tongue.Spare, language);
        // On a thread of its own each time: Windows tells a thread the keyboard it had when it began to ask.
        var isAnother = false;
        var asks = new Thread(() => isAnother = Manager() is { } manager && manager.GetActiveProfile(Keyboard, out var now) == 0
            && now.Language == Vietnamese && now.Service != Service);
        asks.SetApartmentState(ApartmentState.STA);
        asks.Start();
        asks.Join();
        return new(window, isAnother ? Tongue.Spare : Tongue.Vietnamese, language);
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr FindWindowExW(IntPtr parent, IntPtr after, string kind, string title);

    /// <summary>What Lynk Key itself, which is in that app, tells (`tell` in TextService.cpp); null when nobody has
    /// typed there with it.</summary>
    private static bool? IsLynkKeyOn(uint thread)
    {
        var hidden = new IntPtr(-3);
        foreach (var isOn in new[] { true, false })
        {
            var mark = IntPtr.Zero;
            while ((mark = FindWindowExW(hidden, mark, "STATIC", isOn ? "LynkKey.On" : "LynkKey.Off")) != IntPtr.Zero)
                if (GetWindowThreadProcessId(mark, out _) == thread) return isOn;
        }
        return null;
    }

    /// <summary>On to the next keyboard of the app in front, as the user does it: Windows lets no other app change
    /// it from behind.</summary>
    public static void Step()
    {
        const ushort windows = 0x5B, space = 0x20;
        Selection.Send(windows, space);
    }

    public static bool UseVietnamese()
    {
        if (IsOn() != true && !Keyboards.Add()) return false;
        return Manager()?.ActivateProfile(
            TextService, Vietnamese, Service, Ours, IntPtr.Zero, ForSession | AnyLanguage) == 0;
    }

    /// <summary>The user's English keyboard, or another that is not Vietnamese when there is none.</summary>
    public static bool UseEnglish() =>
        Other() is { } other && Manager()?.ActivateProfile(
            Layout, other.Language, Guid.Empty, Guid.Empty, other.Layout, ForSession | AnyLanguage) == 0;

    public static bool HasEnglish() => Other() is not null;

    /// <summary>Every keyboard of the user as Windows tells it, for check-icon.ps1.</summary>
    public static IEnumerable<string> All()
    {
        if (Manager() is not { } manager || manager.EnumProfiles(0, out var profiles) != 0) yield break;
        while (profiles.Next(1, out var one, out var got) == 0 && got == 1)
            if ((one.Flags & IsEnabled) != 0)
                yield return $"type {one.Type} language {one.Language:X4} service {one.Service} category {one.Category} layout {one.Layout.ToInt64():X} flags {one.Flags:X}";
    }

    /// <summary>An input method of another language, such as Japanese, whose state only the indicator of Windows
    /// tells.</summary>
    public static bool HasOneThatTellsMore()
    {
        if (Manager() is not { } manager || manager.EnumProfiles(0, out var profiles) != 0) return true;
        while (profiles.Next(1, out var one, out var got) == 0 && got == 1)
            if ((one.Flags & IsEnabled) != 0 && one.Category == Keyboard && one.Type == TextService && one.Language != Vietnamese)
                return true;
        return false;
    }

    private static Profile? Other()
    {
        if (Manager() is not { } manager || manager.EnumProfiles(0, out var profiles) != 0) return null;
        Profile? best = null;
        while (profiles.Next(1, out var one, out var got) == 0 && got == 1)
        {
            if (one.Type != Layout || (one.Flags & IsEnabled) == 0 || one.Language == Vietnamese) continue;
            if ((one.Language & 0x3FF) == English) return one;
            best ??= one;
        }
        return best;
    }
}
