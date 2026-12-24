using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Input;

namespace LynkKey;

/// <summary>`KeyShortcut` of the core: a key with modifiers for something Lynk Key does (D47).</summary>
/// <param name="KeyCode">The virtual-key code.</param>
/// <param name="Key">What is printed on it.</param>
/// <param name="Modifiers">As macOS numbers them (`KeyModifiers`).</param>
public sealed record Shortcut(ushort KeyCode, string Key, uint Modifiers)
{
    private const uint Shift = 1 << 17, Control = 1 << 18, Alt = 1 << 19;

    public static Shortcut Of(ushort keyCode, string key, ModifierKeys held) => new(
        keyCode, key,
        (held.HasFlag(ModifierKeys.Control) ? Control : 0) | (held.HasFlag(ModifierKeys.Alt) ? Alt : 0)
            | (held.HasFlag(ModifierKeys.Shift) ? Shift : 0));

    private bool Has(uint modifier) => (Modifiers & modifier) != 0;

    /// <summary>Ctrl or Alt alone with a key belongs to the app in use, and Win to Windows.</summary>
    public bool IsFit => new[] { Control, Alt, Shift }.Count(Has) >= 2;

    public bool IsSame(Shortcut other) => (KeyCode, Modifiers) == (other.KeyCode, other.Modifiers);

    public IEnumerable<string> Caps =>
        new[] { (Control, "Ctrl"), (Alt, "Alt"), (Shift, "Shift") }.Where(one => Has(one.Item1))
            .Select(one => one.Item2).Append(Key);

    /// <summary>For RegisterHotKey: held down it counts once.</summary>
    public uint Flags => (Has(Alt) ? 1u : 0) | (Has(Control) ? 2u : 0) | (Has(Shift) ? 4u : 0) | 0x4000;
}

/// <summary>Shows a shortcut, and takes the next keys pressed once clicked.</summary>
public sealed class ShortcutField : Button
{
    private readonly StackPanel _keys = new() { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center };
    private readonly TextBlock _problem = Parts.Words("", 12);
    private readonly Border _shape = new()
    {
        MinWidth = 104, Height = 32, Padding = new Thickness(4, 0, 4, 0), CornerRadius = new CornerRadius(9), BorderThickness = new Thickness(2),
    };
    private Shortcut? _shortcut;
    private bool _isRecording;

    /// <summary>The name of it in `Shortcuts` of the core.</summary>
    public string Job { get; set; } = "";
    /// <summary>Gets the new keys, or null to turn them off; answers why they cannot be used.</summary>
    internal Func<Shortcut?, string?>? Chosen { get; set; }

    public ShortcutField()
    {
        SetResourceReference(StyleProperty, "Bare");
        // Else a Vietnamese input method takes the letters.
        InputMethod.SetIsInputMethodEnabled(this, false);
        _problem.Foreground = Tiles.Orange;
        _problem.Margin = new Thickness(0, 0, 10, 0);
        _shape.Child = _keys;
        Content = new StackPanel { Orientation = Orientation.Horizontal, Children = { _problem, _shape } };
        Click += (_, _) => { if (_isRecording) Stop(); else Start(); };
        LostKeyboardFocus += (_, _) => Stop();
        IsVisibleChanged += (_, _) => Stop();
        Draw();
    }

    internal void Show(Shortcut? shortcut)
    {
        _shortcut = shortcut;
        if (!_isRecording) Draw();
    }

    private void Draw()
    {
        _keys.Children.Clear();
        if (!_isRecording && _shortcut is { } shortcut)
            foreach (var cap in shortcut.Caps) _keys.Children.Add(new Keycap { Content = cap, Margin = new Thickness(2, 0, 2, 0) });
        else _keys.Children.Add(Parts.Words(Text.Of(_isRecording ? "Press keys…" : "Off"), 13, color: "Soft"));
        _shape.SetResourceReference(Border.BackgroundProperty, _isRecording ? "Control" : "Card");
        _shape.SetResourceReference(Border.BorderBrushProperty, _isRecording ? "Accent" : "Card");
        AutomationProperties.SetItemStatus(this, string.Join(" ", _shortcut?.Caps ?? [Text.Of("Off")]));
    }

    internal void Start()
    {
        _isRecording = true;
        _problem.Text = "";
        // The keys must reach this window, and those in use can be chosen again.
        HotKeys.IsPaused = true;
        Focus();
        Draw();
    }

    private void Stop()
    {
        if (!_isRecording) return;
        _isRecording = false;
        _problem.Text = "";
        HotKeys.IsPaused = false;
        Draw();
    }

    protected override void OnPreviewKeyDown(KeyEventArgs press)
    {
        base.OnPreviewKeyDown(press);
        if (!_isRecording) return;
        press.Handled = true;
        var key = press.Key switch
        {
            Key.System => press.SystemKey, Key.ImeProcessed => press.ImeProcessedKey, _ => press.Key,
        };
        var held = Keyboard.Modifiers;
        if (held == ModifierKeys.None)
        {
            if (key == Key.Escape) { Stop(); return; }
            if (key is Key.Back or Key.Delete)
            {
                Chosen?.Invoke(null);
                Stop();
                return;
            }
        }
        var code = (ushort)KeyInterop.VirtualKeyFromKey(key);
        if (HotKeys.NameOf(code) is not { } name) return;
        if (held.HasFlag(ModifierKeys.Windows)) { _problem.Text = Text.Of("Use Ctrl or Alt, and one more"); return; }
        if (Chosen?.Invoke(Shortcut.Of(code, name, held)) is { } problem) _problem.Text = problem;
        else Stop();
    }
}
