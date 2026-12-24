using System.Runtime.InteropServices;
using System.Windows.Interop;

namespace LynkKey;

/// <summary>The shortcuts that work in every app. Windows gives one to the program that asked for it
/// first and shows that program no other key.</summary>
public sealed partial class HotKeys : IDisposable
{
    private const int Message = 0x0312, Probe = 100;
    private static readonly IntPtr MessageOnly = new(-3);
    private static HotKeys? _only;
    private static bool _isPaused;

    private readonly HwndSource _window;
    private readonly List<(string Job, Action Act)> _jobs = [];

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool RegisterHotKey(IntPtr window, int id, uint modifiers, uint key);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool UnregisterHotKey(IntPtr window, int id);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern uint MapVirtualKeyW(uint code, uint kind);

    public HotKeys()
    {
        _window = new HwndSource(new HwndSourceParameters("LynkKey.HotKeys") { ParentWindow = MessageOnly });
        _window.AddHook(Handle);
        _only = this;
    }

    /// <summary>`Update` makes it work.</summary>
    public void Add(string job, Action act) => _jobs.Add((job, act));

    /// <summary>The user is typing a new shortcut.</summary>
    public static bool IsPaused
    {
        get => _isPaused;
        set
        {
            _isPaused = value;
            Update();
        }
    }

    /// <summary>Takes the keys of the settings; the ones another program has are left to it.</summary>
    public static void Update()
    {
        if (_only is not { } keys) return;
        var settings = Settings.Load();
        for (var id = 0; id < keys._jobs.Count; id++)
        {
            UnregisterHotKey(keys._window.Handle, id);
            if (!_isPaused && settings.KeysFor(keys._jobs[id].Job) is { } wanted)
                RegisterHotKey(keys._window.Handle, id, wanted.Flags, wanted.KeyCode);
        }
    }

    /// <summary>No other program has `keys`; Lynk Key's own must be paused.</summary>
    internal static bool IsFree(Shortcut keys)
    {
        if (!RegisterHotKey(IntPtr.Zero, Probe, keys.Flags, keys.KeyCode)) return false;
        UnregisterHotKey(IntPtr.Zero, Probe);
        return true;
    }

    /// <summary>What is printed on a key; null for one that is no shortcut by itself.</summary>
    public static string? NameOf(ushort code) => code switch
    {
        0x20 => "Space",
        0x21 => "PgUp",
        0x22 => "PgDn",
        0x23 => "End",
        0x24 => "Home",
        0x25 => "←",
        0x26 => "↑",
        0x27 => "→",
        0x28 => "↓",
        0x2D => "Ins",
        >= 0x30 and <= 0x5A => ((char)code).ToString(),
        >= 0x70 and <= 0x87 => $"F{code - 0x6F}",
        // The signs, which stand elsewhere on every layout.
        >= 0xBA and <= 0xE2 when (MapVirtualKeyW(code, 2) & 0xFFFF) is > 0x20 and var sign => ((char)sign).ToString(),
        _ => null,
    };

    private IntPtr Handle(IntPtr window, int message, IntPtr id, IntPtr info, ref bool isHandled)
    {
        if (message != Message || (int)id < 0 || (int)id >= _jobs.Count) return IntPtr.Zero;
        isHandled = true;
        _jobs[(int)id].Act();
        return IntPtr.Zero;
    }

    public void Dispose()
    {
        for (var id = 0; id < _jobs.Count; id++) UnregisterHotKey(_window.Handle, id);
        _window.Dispose();
        _only = null;
    }
}
