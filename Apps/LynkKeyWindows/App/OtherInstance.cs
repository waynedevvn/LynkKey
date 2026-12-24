using System.Runtime.InteropServices;
using System.Windows.Interop;

namespace LynkKey;

/// <summary>Hands a picture that the user chose in File Explorer to the Lynk Key that is running.</summary>
internal sealed partial class OtherInstance : IDisposable
{
    private const string Name = "LynkKey.Pictures";
    private const int CopyData = 0x004A;
    /// <summary>Marks the message as this one.</summary>
    private const nint Picture = 0x4C4B31;
    private static readonly IntPtr MessageOnly = -3;

    [StructLayout(LayoutKind.Sequential)]
    private struct Parcel
    {
        public nint Kind;
        public int Size;
        public IntPtr Data;
    }

    [LibraryImport("user32.dll", StringMarshalling = StringMarshalling.Utf16)]
    private static partial IntPtr FindWindowExW(IntPtr parent, IntPtr after, string? kind, string? title);
    [LibraryImport("user32.dll")]
    private static partial uint GetWindowThreadProcessId(IntPtr window, out uint process);
    [LibraryImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool AllowSetForegroundWindow(uint process);
    [LibraryImport("user32.dll")]
    private static partial IntPtr SendMessageTimeoutW(
        IntPtr window, uint message, IntPtr from, in Parcel parcel, uint flags, uint milliseconds, out IntPtr result);

    private readonly HwndSource _window;

    /// <param name="read">Gets the path of the file.</param>
    public OtherInstance(Action<string> read)
    {
        _window = new HwndSource(new HwndSourceParameters(Name) { ParentWindow = MessageOnly });
        _window.AddHook((IntPtr window, int message, IntPtr from, IntPtr info, ref bool isHandled) =>
        {
            if (message != CopyData || Marshal.PtrToStructure<Parcel>(info) is not { Kind: Picture } parcel)
                return IntPtr.Zero;
            isHandled = true;
            var path = Marshal.PtrToStringUni(parcel.Data, parcel.Size / sizeof(char));
            // The sender waits for the answer to this message only.
            _ = _window.Dispatcher.BeginInvoke(() => read(path));
            return 1;
        });
    }

    /// <summary>False when no running Lynk Key took it.</summary>
    public static bool Send(string path)
    {
        const uint abortIfHung = 2;
        var window = FindWindowExW(MessageOnly, IntPtr.Zero, null, Name);
        // The one that runs may still be starting.
        for (var wait = 0; wait < 50 && window == IntPtr.Zero; wait++)
        {
            Thread.Sleep(100);
            window = FindWindowExW(MessageOnly, IntPtr.Zero, null, Name);
        }
        if (window == IntPtr.Zero) return false;
        // Explorer let this program come to the front; the panel belongs to the other one.
        _ = GetWindowThreadProcessId(window, out var process);
        AllowSetForegroundWindow(process);
        var text = Marshal.StringToHGlobalUni(path);
        try
        {
            var parcel = new Parcel { Kind = Picture, Size = path.Length * sizeof(char), Data = text };
            return SendMessageTimeoutW(window, CopyData, IntPtr.Zero, parcel, abortIfHung, 5000, out var taken) != 0
                && taken == 1;
        }
        finally { Marshal.FreeHGlobal(text); }
    }

    public void Dispose() => _window.Dispose();
}
