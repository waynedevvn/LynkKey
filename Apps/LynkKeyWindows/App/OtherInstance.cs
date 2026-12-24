using System.Runtime.InteropServices;
using System.Windows.Interop;

namespace LynkKey;

/// <summary>Hands a picture that the user chose in File Explorer to the Lynk Key that is running.</summary>
internal sealed partial class OtherInstance : IDisposable
{
    private const string Name = "LynkKey.Pictures";
    private const int CopyData = 0x004A;
    /// <summary>Marks the message as this one.</summary>
    private const int Picture = 0x4C4B31;
    private static readonly IntPtr MessageOnly = new(-3);

    [StructLayout(LayoutKind.Sequential)]
    private struct Parcel
    {
        public IntPtr Kind;
        public int Size;
        public IntPtr Data;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr FindWindowExW(IntPtr parent, IntPtr after, string? kind, string? title);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern uint GetWindowThreadProcessId(IntPtr window, out uint process);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool AllowSetForegroundWindow(uint process);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr SendMessageTimeoutW(
        IntPtr window, uint message, IntPtr from, in Parcel parcel, uint flags, uint milliseconds, out IntPtr result);

    private readonly HwndSource _window;

    /// <param name="read">Gets the path of the file.</param>
    public OtherInstance(Action<string> read)
    {
        _window = new HwndSource(new HwndSourceParameters(Name) { ParentWindow = MessageOnly });
        _window.AddHook((IntPtr window, int message, IntPtr from, IntPtr info, ref bool isHandled) =>
        {
            if (message != CopyData) return IntPtr.Zero;
            var parcel = Marshal.PtrToStructure<Parcel>(info);
            if (parcel.Kind != new IntPtr(Picture)) return IntPtr.Zero;
            isHandled = true;
            var path = Marshal.PtrToStringUni(parcel.Data, parcel.Size / sizeof(char));
            // The sender waits for the answer to this message only.
            _ = _window.Dispatcher.BeginInvoke(() => read(path));
            return new IntPtr(1);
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
            var parcel = new Parcel { Kind = new IntPtr(Picture), Size = path.Length * sizeof(char), Data = text };
            return SendMessageTimeoutW(window, CopyData, IntPtr.Zero, parcel, abortIfHung, 5000, out var taken) != IntPtr.Zero
                && taken == new IntPtr(1);
        }
        finally { Marshal.FreeHGlobal(text); }
    }

    public void Dispose() => _window.Dispose();
}
