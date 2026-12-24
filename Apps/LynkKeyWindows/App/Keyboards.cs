using System.Runtime.InteropServices;

namespace LynkKey;

/// <summary>Lynk Key in the user's keyboard list of Windows, changed only when they ask (N4).</summary>
public static partial class Keyboards
{
    // From TextService/Globals.h.
    internal const string Service = "{EBB686E6-1601-4278-AF89-DF31DE88DBA2}";
    internal const string Profile = "{9E5CD55F-66F1-45DF-984D-2697800516D6}";

    [LibraryImport("input.dll", StringMarshalling = StringMarshalling.Utf16)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool InstallLayoutOrTip(string profiles, uint flags);

    /// <summary>Adds it beside the keyboards there are; true also when it was there.</summary>
    public static bool Add() => InstallLayoutOrTip($"0x042A:{Service}{Profile}", 0);

    /// <summary>Takes it off the list, for the uninstaller.</summary>
    public static bool Remove() => InstallLayoutOrTip($"0x042A:{Service}{Profile}", 1);
}
