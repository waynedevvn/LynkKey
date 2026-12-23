using System.Runtime.InteropServices;
using System.Windows.Interop;

namespace LynkKey;

/// <summary>Ctrl+Shift shortcuts that work in every app. One that another program has is left to it.</summary>
public sealed partial class HotKeys : IDisposable
{
    private const int Message = 0x0312, Control = 0x2, Shift = 0x4, NoRepeat = 0x4000;
    private static readonly IntPtr MessageOnly = -3;

    private readonly HwndSource _window;
    private readonly List<Action> _actions = [];

    [LibraryImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool RegisterHotKey(IntPtr window, int id, uint modifiers, uint key);
    [LibraryImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool UnregisterHotKey(IntPtr window, int id);

    public HotKeys()
    {
        _window = new HwndSource(new HwndSourceParameters("LynkKey.HotKeys") { ParentWindow = MessageOnly });
        _window.AddHook(Handle);
    }

    public void Add(char letter, Action action)
    {
        if (RegisterHotKey(_window.Handle, _actions.Count, Control | Shift | NoRepeat, letter))
            _actions.Add(action);
    }

    private IntPtr Handle(IntPtr window, int message, IntPtr id, IntPtr info, ref bool isHandled)
    {
        if (message != Message || id < 0 || id >= _actions.Count) return IntPtr.Zero;
        isHandled = true;
        _actions[(int)id]();
        return IntPtr.Zero;
    }

    public void Dispose()
    {
        for (var id = 0; id < _actions.Count; id++) UnregisterHotKey(_window.Handle, id);
        _window.Dispose();
    }
}
