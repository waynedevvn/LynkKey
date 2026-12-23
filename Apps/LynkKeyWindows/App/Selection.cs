using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Input;

namespace LynkKey;

/// <summary>The selected text of another app, read and replaced through the clipboard, which gets back
/// what the user had there.</summary>
public static partial class Selection
{
    private const ushort KeyC = 0x43, KeyV = 0x56, KeyControl = 0x11;

    /// <summary>INPUT of 64-bit Windows with a key in it; the mouse input it can also hold is
    /// larger.</summary>
    [StructLayout(LayoutKind.Explicit, Size = 40)]
    private struct KeyInput
    {
        [FieldOffset(0)] public uint Type;
        [FieldOffset(8)] public ushort Key;
        [FieldOffset(12)] public uint Flags;
    }

    [LibraryImport("user32.dll")]
    private static partial uint SendInput(uint count, [In] KeyInput[] inputs, int size);
    [LibraryImport("user32.dll")]
    private static partial uint GetClipboardSequenceNumber();
    [LibraryImport("user32.dll")]
    private static partial IntPtr GetForegroundWindow();
    [LibraryImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool SetForegroundWindow(IntPtr window);
    [LibraryImport("user32.dll")]
    private static partial uint GetWindowThreadProcessId(IntPtr window, out uint process);

    public static IntPtr ForegroundApp() => GetForegroundWindow();

    public static bool IsOwn(IntPtr window)
    {
        _ = GetWindowThreadProcessId(window, out var process);
        return process == (uint)Environment.ProcessId;
    }

    /// <summary>Empty when nothing is selected or the app does not copy.</summary>
    public static async Task<string> ReadAsync()
    {
        await ReleaseKeysAsync();
        var kept = Keep();
        var before = GetClipboardSequenceNumber();
        Press(KeyC);
        for (var wait = 0; wait < 40 && GetClipboardSequenceNumber() == before; wait++)
            await Task.Delay(15);
        if (GetClipboardSequenceNumber() == before) return "";
        await Task.Delay(20);
        var text = Try(() => Clipboard.ContainsText() ? Clipboard.GetText() : "") ?? "";
        Restore(kept);
        return text;
    }

    /// <summary>Puts `text` in place of the selection of `app`; false when that app cannot come back to
    /// the front.</summary>
    public static async Task<bool> ReplaceAsync(IntPtr app, string text)
    {
        if (!SetForegroundWindow(app)) return false;
        await Task.Delay(120);
        if (GetForegroundWindow() != app) return false;
        await ReleaseKeysAsync();
        var kept = Keep();
        if (!Copy(text)) return false;
        Press(KeyV);
        // The app reads the clipboard only once it handles the key.
        await Task.Delay(400);
        Restore(kept);
        return true;
    }

    public static bool Copy(string text) =>
        Try(() => { Clipboard.SetDataObject(text, true); return "done"; }) is not null;

    /// <summary>The shortcut's own keys would mix with the ones sent.</summary>
    private static async Task ReleaseKeysAsync()
    {
        Key[] keys = [Key.LeftCtrl, Key.RightCtrl, Key.LeftShift, Key.RightShift, Key.R, Key.D, Key.Enter];
        for (var wait = 0; wait < 60 && keys.Any(IsDown); wait++) await Task.Delay(15);
    }

    [LibraryImport("user32.dll")]
    private static partial short GetAsyncKeyState(int key);
    private static bool IsDown(Key key) =>
        (GetAsyncKeyState(KeyInterop.VirtualKeyFromKey(key)) & 0x8000) != 0;

    private static void Press(ushort key)
    {
        KeyInput input(ushort code, bool isUp) => new() { Type = 1, Key = code, Flags = isUp ? 2u : 0 };
        KeyInput[] inputs = [input(KeyControl, false), input(key, false), input(key, true), input(KeyControl, true)];
        _ = SendInput((uint)inputs.Length, inputs, Marshal.SizeOf<KeyInput>());
    }

    private static DataObject? Keep() => Try(() =>
    {
        var now = Clipboard.GetDataObject();
        if (now is null) return null;
        var kept = new DataObject();
        foreach (var format in new[] {
            DataFormats.UnicodeText, DataFormats.Rtf, DataFormats.Html, DataFormats.FileDrop, DataFormats.Bitmap })
        {
            if (now.GetDataPresent(format, false) && now.GetData(format, false) is { } data)
                kept.SetData(format, data);
        }
        return kept;
    });

    private static void Restore(DataObject? kept) => Try(() =>
    {
        if (kept is null || kept.GetFormats().Length == 0) Clipboard.Clear();
        else Clipboard.SetDataObject(kept, true);
        return "done";
    });

    /// <summary>Another program may hold the clipboard for a moment.</summary>
    private static T? Try<T>(Func<T?> work) where T : class
    {
        for (var attempt = 0; attempt < 5; attempt++)
        {
            try { return work(); }
            catch (ExternalException) { Thread.Sleep(20); }
        }
        return null;
    }
}
