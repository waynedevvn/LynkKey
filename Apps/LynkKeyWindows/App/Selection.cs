using System.IO;
using System.Runtime.InteropServices;
using System.Windows;

namespace LynkKey;

/// <summary>The selected text of another app, read and replaced through the clipboard, which gets back
/// what the user had there.</summary>
public static partial class Selection
{
    /// <summary>What password managers mark what they copy with, and Lynk Key what only passes through.</summary>
    private const string Private = "ExcludeClipboardContentFromMonitorProcessing";
    /// <summary>What the user copied before, put back after such a passage.</summary>
    private const string GivenBack = "Lynk Key.GivenBack";
    // Copies with Insert: Ctrl+C stops the program running in a terminal.
    private const ushort KeyInsert = 0x2D, KeyV = 0x56, KeyZ = 0x5A, KeyControl = 0x11;
    private const uint IsExtended = 1, IsUp = 2;

    /// <summary>INPUT of 64-bit Windows with a key in it; the mouse input it can also hold is
    /// larger.</summary>
    [StructLayout(LayoutKind.Explicit, Size = 40)]
    private struct KeyInput
    {
        [FieldOffset(0)] public uint Type;
        [FieldOffset(8)] public ushort Key;
        [FieldOffset(10)] public ushort Character;
        [FieldOffset(12)] public uint Flags;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern uint SendInput(uint count, [In] KeyInput[] inputs, int size);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern uint GetClipboardSequenceNumber();
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool SetForegroundWindow(IntPtr window);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern uint GetWindowThreadProcessId(IntPtr window, out uint process);

    public static IntPtr ForegroundApp() => GetForegroundWindow();

    public static bool IsOwn(IntPtr window)
    {
        _ = GetWindowThreadProcessId(window, out var process);
        return process == (uint)Environment.ProcessId;
    }

    [DllImport("user32.dll")]
    private static extern IntPtr WindowFromPoint(System.Drawing.Point place);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int GetWindowLongW(IntPtr window, int index);

    /// <summary>A click at `place`, in pixels of the screen, goes to a window of Lynk Key.</summary>
    public static bool IsOwnAt(System.Drawing.Point place)
    {
        const int extended = -20, passesClicks = 0x20;
        var window = WindowFromPoint(place);
        return IsOwn(window) && (GetWindowLongW(window, extended) & passesClicks) == 0;
    }

    /// <summary>Empty when nothing is selected or the app does not copy.</summary>
    /// <param name="patience">For the app to copy, in milliseconds.</param>
    public static async Task<string> ReadAsync(int patience = 1000)
    {
        await ReleaseKeysAsync();
        // What cannot be given back is not taken.
        if (Keep() is not { } kept) return "";
        var before = GetClipboardSequenceNumber();
        Press(KeyInsert, IsExtended);
        for (var wait = 0; wait < patience / 15 && GetClipboardSequenceNumber() == before; wait++)
            await Task.Delay(15);
        if (GetClipboardSequenceNumber() == before) return "";
        await Task.Delay(20);
        var text = Try(() => Clipboard.ContainsText() ? Clipboard.GetText() : "") ?? "";
        Restore(kept);
        return text;
    }

    public enum Outcome
    {
        Replaced,
        /// <summary>The selection is not the one that was read, or the app cannot come to the front.</summary>
        Moved,
        /// <summary>The app kept its text.</summary>
        OnlyRead,
    }

    public static bool GiveFront(IntPtr app) => SetForegroundWindow(app);

    private static async Task<bool> BringBackAsync(IntPtr app)
    {
        if (GetForegroundWindow() == app) return true;
        if (!SetForegroundWindow(app)) return false;
        await Task.Delay(120);
        return GetForegroundWindow() == app;
    }

    /// <summary>Puts `text` in place of the selection of `app`, if that is still `original`.</summary>
    /// <param name="isSure">The app said that its text can be changed.</param>
    /// <param name="placed">Called as soon as the app has the new text.</param>
    public static async Task<Outcome> ReplaceAsync(
        IntPtr app, string original, string text, bool isSure, Action placed)
    {
        if (!await BringBackAsync(app) || !IsSame(await ReadAsync(original.Length > 0 ? 1000 : 250), original))
            return Outcome.Moved;
        if (Keep() is not { } kept) return Outcome.Moved;
        var answer = new DataObject(DataFormats.UnicodeText, text);
        KeepOutOfHistory(answer);
        if (!Put(answer)) return Outcome.Moved;
        var put = GetClipboardSequenceNumber();
        Press(KeyV);
        await Task.Delay(150);
        if (isSure) placed();
        // The app reads the clipboard only once it handles the key.
        await Task.Delay(850);
        // What the user copied meanwhile is theirs.
        if (GetClipboardSequenceNumber() == put) Restore(kept);
        if (isSure) return Outcome.Replaced;
        if (GetForegroundWindow() == app && !IsSame(text, original) && IsSame(await ReadAsync(250), original))
            return Outcome.OnlyRead;
        placed();
        return Outcome.Replaced;
    }

    /// <summary>The app's own undo; false when it cannot come to the front.</summary>
    public static async Task<bool> UndoAsync(IntPtr app)
    {
        if (!await BringBackAsync(app)) return false;
        await ReleaseKeysAsync();
        Press(KeyZ);
        await Task.Delay(150);
        return true;
    }

    /// <summary>Apps write the end of a line in different ways.</summary>
    private static bool IsSame(string one, string other) =>
        one.ReplaceLineEndings("\n").Trim('\n') == other.ReplaceLineEndings("\n").Trim('\n');

    /// <summary>The text the user copied; empty when there is none. What a password manager copies is
    /// left alone.</summary>
    public static string Copied() => Try(() => HasCopied() ? Clipboard.GetText() : "") ?? "";

    /// <summary>The kinds alone tell; the text is not read.</summary>
    public static bool HasCopied() => Try(() => Clipboard.ContainsText() && IsOpen() ? "yes" : null) is not null;

    /// <summary>The user copied it, not a password manager.</summary>
    private static bool IsOpen() => Clipboard.ContainsData(GivenBack) || !Clipboard.ContainsData(Private);

    /// <summary>Gets the picture the user copied, or the first file they copied, as a file; null when there
    /// is neither.</summary>
    public static Func<byte[]>? CopiedPicture() => Try<Func<byte[]>>(() =>
    {
        if (!IsOpen()) return null;
        if (Clipboard.ContainsFileDropList() && Clipboard.GetFileDropList() is { Count: > 0 } files)
            return files[0] is { } path ? () => File.ReadAllBytes(path) : null;
        // Browsers copy this one with its transparency, which the plain one lacks.
        if (Clipboard.ContainsData("PNG") && Clipboard.GetData("PNG") is MemoryStream png) return png.ToArray;
        if (Clipboard.GetImage() is not { } picture) return null;
        picture.Freeze();
        return () => ScreenArea.Encoded(picture);
    });

    public static bool Copy(string text) => Put(new DataObject(DataFormats.UnicodeText, text));

    private static bool Put(DataObject data) =>
        Try(() => { Clipboard.SetDataObject(data, true); return "done"; }) is not null;

    /// <summary>What only passes through the clipboard stays out of its history (Win+V), of the
    /// user's other devices and of clipboard managers.</summary>
    private static void KeepOutOfHistory(DataObject data)
    {
        foreach (var format in new[] {
            Private, "CanIncludeInClipboardHistory", "CanUploadToCloudClipboard" })
            data.SetData(format, new MemoryStream(new byte[4]));
    }

    /// <summary>The shortcut's own keys would mix with the ones sent.</summary>
    private static async Task ReleaseKeysAsync()
    {
        const int afterMouse = 0x08, last = 0xFE;
        for (var wait = 0; wait < 60 && Enumerable.Range(afterMouse, last - afterMouse + 1).Any(IsDown); wait++)
            await Task.Delay(15);
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern short GetAsyncKeyState(int key);
    private static bool IsDown(int key) => (GetAsyncKeyState(key) & 0x8000) != 0;

    /// <summary>Types `text` into the app in front as it is, whatever keyboard is in use, leaving the
    /// clipboard alone. Return would send a message, so a text with lines is refused.</summary>
    public static async Task<bool> TypeAsync(IntPtr app, string text)
    {
        if (text.Length == 0 || text.IndexOfAny(['\n', '\r']) >= 0) return false;
        await ReleaseKeysAsync();
        if (GetForegroundWindow() != app) return false;
        const uint isCharacter = 4;
        var inputs = text.SelectMany(one => new KeyInput[]
        {
            new() { Type = 1, Character = one, Flags = isCharacter },
            new() { Type = 1, Character = one, Flags = isCharacter | IsUp },
        }).ToArray();
        return SendInput((uint)inputs.Length, inputs, Marshal.SizeOf<KeyInput>()) == inputs.Length;
    }

    /// <summary>`key` while `held` is down.</summary>
    internal static void Send(ushort held, ushort key)
    {
        KeyInput press(ushort one, uint flags) => new() { Type = 1, Key = one, Flags = flags };
        KeyInput[] inputs = [press(held, 0), press(key, 0), press(key, IsUp), press(held, IsUp)];
        SendInput((uint)inputs.Length, inputs, Marshal.SizeOf<KeyInput>());
    }

    /// <summary>Gives the app in front a key that was taken from it.</summary>
    internal static void PassOn(ushort key)
    {
        var scan = (ushort)MapVirtualKeyW(key, 0);
        KeyInput[] inputs =
        [
            new() { Type = 1, Key = key, Character = scan }, new() { Type = 1, Key = key, Character = scan, Flags = IsUp },
        ];
        _ = SendInput((uint)inputs.Length, inputs, Marshal.SizeOf<KeyInput>());
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern uint MapVirtualKeyW(uint code, uint kind);

    /// <summary>Deletes what is selected in the app in front.</summary>
    public static async Task<bool> EraseAsync(IntPtr app)
    {
        const ushort back = 0x08;
        await ReleaseKeysAsync();
        if (GetForegroundWindow() != app) return false;
        KeyInput[] inputs = [new() { Type = 1, Key = back }, new() { Type = 1, Key = back, Flags = IsUp }];
        return SendInput((uint)inputs.Length, inputs, Marshal.SizeOf<KeyInput>()) == inputs.Length;
    }

    /// <summary>`key` with Ctrl.</summary>
    private static void Press(ushort key, uint flags = 0)
    {
        KeyInput input(ushort code, uint flags) => new() { Type = 1, Key = code, Flags = flags };
        KeyInput[] inputs =
        [
            input(KeyControl, 0), input(key, flags), input(key, flags | IsUp), input(KeyControl, IsUp),
        ];
        _ = SendInput((uint)inputs.Length, inputs, Marshal.SizeOf<KeyInput>());
    }

    /// <summary>Everything on the clipboard, to be given back; null when it cannot be read.</summary>
    private static DataObject? Keep() => Try(() =>
    {
        var kept = new DataObject();
        if (Clipboard.GetDataObject() is not { } now) return kept;
        var formats = now.GetFormats(false);
        foreach (var format in formats)
        {
            // Some formats belong to the app that put them there and give nothing.
            try
            {
                if (now.GetData(format, false) is { } data) kept.SetData(format, data, false);
            }
            catch (Exception error) when (error is not OutOfMemoryException && !Matters(format)) { }
        }
        return formats.Length > 0 && kept.GetFormats(false).Length == 0 ? null : kept;
    });

    /// <summary>A format without which the clipboard would not be what the user had.</summary>
    private static bool Matters(string format) =>
        format == DataFormats.UnicodeText || format == DataFormats.FileDrop || format == DataFormats.Bitmap;

    private static void Restore(DataObject kept)
    {
        if (kept.GetFormats(false).Length == 0)
        {
            Try(() => { Clipboard.Clear(); return "done"; });
            return;
        }
        if (!kept.GetDataPresent(Private)) kept.SetData(GivenBack, new MemoryStream(new byte[4]));
        KeepOutOfHistory(kept);
        Put(kept);
    }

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
