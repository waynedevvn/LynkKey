using System.Runtime.InteropServices;
using System.Windows.Interop;
using System.Windows.Threading;

namespace LynkKey;

/// <summary>Tab, Esc and, where there is something to choose, ↑ and ↓ while something is suggested; Return only
/// once an arrow was pressed. Windows gives them to Lynk Key, without Shift, Ctrl or Alt only, and shows it no
/// other key. They go back to the apps at the first press other than of an arrow, and by themselves when `Hold`
/// is not called in time: Lynk Key may hang, but the user keeps the keys.</summary>
internal sealed partial class SuggestionKeys : IDisposable
{
    public const ushort Tab = 0x09, Escape = 0x1B, Return = 0x0D, Up = 0x26, Down = 0x28;
    private const int Message = 0x0312;
    private const uint NoRepeat = 0x4000;
    private const long Lease = 3_000;

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool RegisterHotKey(IntPtr window, int id, uint modifiers, uint key);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool UnregisterHotKey(IntPtr window, int id);

    private readonly Dispatcher _own = Dispatcher.CurrentDispatcher;
    /// <summary>A thread of its own has the keys, so that it can give them back while a window hangs.</summary>
    private readonly Dispatcher _thread;
    /// <summary>Of that thread.</summary>
    private readonly HashSet<ushort> _held = [];
    private long _until;

    /// <summary>One of the keys held, which the app did not get.</summary>
    public event Action<ushort>? Pressed;

    public SuggestionKeys()
    {
        var started = new TaskCompletionSource<Dispatcher>();
        var thread = new Thread(() =>
        {
            ComponentDispatcher.ThreadFilterMessage += Take;
            var lease = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(500) };
            lease.Tick += (_, _) => { if (_held.Count > 0 && Environment.TickCount64 > Interlocked.Read(ref _until)) GiveBack(); };
            lease.Start();
            started.SetResult(Dispatcher.CurrentDispatcher);
            Dispatcher.Run();
            GiveBack();
        }) { IsBackground = true, Name = "Keys of suggestions" };
        thread.SetApartmentState(ApartmentState.STA);
        thread.Start();
        _thread = started.Task.GetAwaiter().GetResult();
    }

    /// <summary>Whether all of `keys` are Lynk Key's now: another program may have one.</summary>
    public bool Hold(params ushort[] keys)
    {
        Interlocked.Exchange(ref _until, Environment.TickCount64 + Lease);
        return _thread.Invoke(() =>
        {
            foreach (var key in keys)
                if (!_held.Contains(key) && RegisterHotKey(IntPtr.Zero, key, NoRepeat, key)) _held.Add(key);
            return keys.All(_held.Contains);
        });
    }

    /// <summary>Holds them for longer.</summary>
    public void Renew() => Interlocked.Exchange(ref _until, Environment.TickCount64 + Lease);

    public void Release() => _thread.BeginInvoke(DispatcherPriority.Send, GiveBack);

    private void GiveBack()
    {
        foreach (var key in _held) UnregisterHotKey(IntPtr.Zero, key);
        _held.Clear();
    }

    private void Take(ref MSG message, ref bool isHandled)
    {
        if (message.message != Message) return;
        isHandled = true;
        var key = (ushort)message.wParam;
        if (key is Up or Down) Renew();
        else GiveBack();
        _own.BeginInvoke(DispatcherPriority.Input, () => Pressed?.Invoke(key));
    }

    public void Dispose() => _thread.InvokeShutdown();
}
