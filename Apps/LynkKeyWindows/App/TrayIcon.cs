using System.Reflection;
using System.Runtime.InteropServices;
using System.Windows;
using Forms = System.Windows.Forms;

namespace LynkKey;

/// <summary>Where the icon by the clock is.</summary>
internal static partial class TrayIcon
{
    [StructLayout(LayoutKind.Sequential)]
    private struct Identifier
    {
        public int Size;
        public IntPtr Window;
        public uint Id;
        public Guid Guid;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct Edges
    {
        public int Left, Top, Right, Bottom;
    }

    [LibraryImport("shell32.dll")]
    private static partial int Shell_NotifyIconGetRect(in Identifier icon, out Edges place);

    /// <summary>In pixels of the screen; the end of the taskbar, where the clock is, when Windows does not
    /// tell.</summary>
    public static Rect PlaceOf(Forms.NotifyIcon? icon)
    {
        // Windows asks by a window and a number, which `NotifyIcon` keeps to itself.
        object? part(string name) => typeof(Forms.NotifyIcon).GetField(name, BindingFlags.NonPublic | BindingFlags.Instance)?.GetValue(icon);
        if (icon is not null && part("_window") is Forms.NativeWindow window && part("_id") is uint id)
        {
            var one = new Identifier { Size = Marshal.SizeOf<Identifier>(), Window = window.Handle, Id = id };
            if (Shell_NotifyIconGetRect(one, out var place) >= 0 && place.Right > place.Left)
                return new Rect(place.Left, place.Top, place.Right - place.Left, place.Bottom - place.Top);
        }
        var area = Forms.Screen.PrimaryScreen?.WorkingArea ?? default;
        return new Rect(area.Right - 60, area.Bottom, 1, 1);
    }
}
