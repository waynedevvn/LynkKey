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

    [DllImport("shell32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int Shell_NotifyIconGetRect(in Identifier icon, out Edges place);

    [DllImport("user32.dll", ExactSpelling = true)]
    private static extern short GetAsyncKeyState(int key);

    /// <summary>A button of the mouse, in whatever window.</summary>
    public static bool IsButtonDown => GetAsyncKeyState(1) < 0 || GetAsyncKeyState(2) < 0;

    /// <summary>In pixels of the screen; the end of the taskbar, where the clock is, when Windows does not
    /// tell.</summary>
    public static Rect PlaceOf(Forms.NotifyIcon? icon)
    {
        // Windows asks by a window and a number, which `NotifyIcon` keeps to itself.
        object? part(string name) => typeof(Forms.NotifyIcon).GetField(name, BindingFlags.NonPublic | BindingFlags.Instance)?.GetValue(icon);
        if (icon is not null && part("window") is Forms.NativeWindow window && part("id") is int id)
        {
            var one = new Identifier { Size = Marshal.SizeOf<Identifier>(), Window = window.Handle, Id = (uint)id };
            if (Shell_NotifyIconGetRect(one, out var place) >= 0 && place.Right > place.Left)
                return new Rect(place.Left, place.Top, place.Right - place.Left, place.Bottom - place.Top);
        }
        var area = Forms.Screen.PrimaryScreen?.WorkingArea ?? default;
        return new Rect(area.Right - 60, area.Bottom, 1, 1);
    }
}
