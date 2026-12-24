using System.Runtime.InteropServices;

namespace LynkKey;

/// <summary>The keyboard in use, which Windows calls a profile, and changing it for every app at once.</summary>
internal static class InputSources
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
