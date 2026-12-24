using System.Runtime.InteropServices;
using System.Windows.Interop;
using System.Windows.Threading;

namespace LynkKey;

/// <summary>Tells when the mouse may have selected text in another app: a drag or a double click. It sees
/// where the mouse is pressed and let go, and no keys.</summary>
internal sealed partial class SelectionWatch : IDisposable
{
    private const int LowLevelMouse = 14, LeftDown = 0x201, LeftUp = 0x202, RightDown = 0x204, Wheel = 0x20A;
    /// <summary>A hand shakes this far during a click, in pixels at 100%.</summary>
    private const int Slack = 4;

    [StructLayout(LayoutKind.Sequential)]
    private struct MouseEvent
    {
        public int X, Y;
        public uint Data, Flags, Time;
        public IntPtr Extra;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct LastInput
    {
        public uint Size, Time;
    }

    private delegate IntPtr Hook(int code, IntPtr message, IntPtr info);

    [DllImport("user32.dll")] private static extern IntPtr SetWindowsHookExW(int kind, Hook hook, IntPtr module, uint thread);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool UnhookWindowsHookEx(IntPtr hook);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] private static extern IntPtr CallNextHookEx(IntPtr hook, int code, IntPtr message, IntPtr info);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] private static extern uint GetDoubleClickTime();
    [DllImport("user32.dll")] private static extern bool GetLastInputInfo(ref LastInput info);

    private readonly Hook _hook;
    private readonly Dispatcher _own;
    private IntPtr _handle;
    private Dispatcher? _thread;
    private (int X, int Y, uint Time) _down, _click;
    private static uint _lastMouse;

    /// <summary>Text may be selected now; the pointer is there.</summary>
    public event Action<System.Drawing.Point>? MaySelect;
    /// <summary>The mouse was pressed, or turned its wheel.</summary>
    public event Action<System.Drawing.Point>? Pressed;
    /// <summary>The left button was pressed and let go in one place, once.</summary>
    public event Action<System.Drawing.Point>? Clicked;
    /// <summary>The wheel was turned.</summary>
    public event Action? Scrolled;

    public SelectionWatch()
    {
        _own = Dispatcher.CurrentDispatcher;
        _hook = See;
        // On a thread of its own: Windows makes the pointer wait for the hook.
        var thread = new Thread(() =>
        {
            _thread = Dispatcher.CurrentDispatcher;
            _handle = SetWindowsHookExW(LowLevelMouse, _hook, IntPtr.Zero, 0);
            Dispatcher.Run();
            UnhookWindowsHookEx(_handle);
        }) { IsBackground = true, Name = "Mouse" };
        thread.SetApartmentState(ApartmentState.STA);
        thread.Start();
    }

    private IntPtr See(int code, IntPtr message, IntPtr info)
    {
        if (code >= 0)
        {
            var one = Marshal.PtrToStructure<MouseEvent>(info);
            _lastMouse = one.Time;
            Take((int)message, one);
        }
        return CallNextHookEx(_handle, code, message, info);
    }

    private void Take(int message, MouseEvent one)
    {
        var place = new System.Drawing.Point(one.X, one.Y);
        if (message is LeftDown or RightDown or Wheel) _own.BeginInvoke(() => Pressed?.Invoke(place));
        if (message == Wheel) _own.BeginInvoke(() => Scrolled?.Invoke());
        if (message == LeftDown) _down = (one.X, one.Y, one.Time);
        if (message != LeftUp) return;
        bool isNear((int X, int Y, uint Time) other) =>
            Math.Abs(one.X - other.X) <= Slack && Math.Abs(one.Y - other.Y) <= Slack;
        var isDrag = !isNear(_down);
        var isDouble = !isDrag && isNear(_click) && _down.Time - _click.Time <= GetDoubleClickTime();
        _click = (one.X, one.Y, one.Time);
        if (isDrag || isDouble) _own.BeginInvoke(() => MaySelect?.Invoke(place));
        else _own.BeginInvoke(() => Clicked?.Invoke(place));
    }

    /// <summary>When the user, or Lynk Key for them, last did anything, on the clock of Windows.</summary>
    public static uint LastInputTime()
    {
        var last = new LastInput { Size = (uint)Marshal.SizeOf<LastInput>() };
        return GetLastInputInfo(ref last) ? last.Time : 0;
    }

    /// <summary>A key was pressed after `time`, and the mouse not since. Which key is not asked.</summary>
    public static bool HasTyped(uint time)
    {
        var last = LastInputTime();
        return unchecked((int)(last - time)) > 0 && unchecked((int)(last - _lastMouse)) > 30;
    }

    public void Dispose() => _thread?.InvokeShutdown();
}
