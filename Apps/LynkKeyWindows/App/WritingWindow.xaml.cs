using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using Forms = System.Windows.Forms;

namespace LynkKey;

/// <summary>Beside the pointer: what the AI can do with the selected text of an app (D46), or what a
/// text says (D47). Only the text the user selected is sent, and only for what they chose.</summary>
public partial class WritingWindow : Window
{
    private static readonly (string Key, string Action)[] Offers =
    [
        ("Fix Mistakes", "correct"), ("Make It Better", "clarify"), ("Translate", "translate"),
        ("Shorter", "shorten"), ("Friendlier", "friendly"), ("More Formal", "formal"),
        ("More Natural", "natural"), ("Summarize", "summarize"),
    ];

    private readonly IntPtr _app;
    private readonly string _text;
    private readonly string _settings = Settings.Load().Json;
    /// <summary>Only the newest request may show its answer.</summary>
    private int _request;

    public WritingWindow(IntPtr app, string text, bool isReading)
    {
        InitializeComponent();
        (_app, _text) = (app, text);
        foreach (var (key, action) in Offers)
        {
            var button = new Button { Content = Text.Of(key), Margin = new Thickness(0, 0, 8, 8) };
            button.Click += async (_, _) => await RunAsync(action);
            Buttons.Children.Add(button);
        }
        PreviewKeyDown += (_, press) => { if (press.Key == Key.Escape) Close(); };
        if (string.IsNullOrWhiteSpace(text))
        {
            Actions.Visibility = Visibility.Collapsed;
            Answer.Text = Text.Of("Select the text first");
        }
        else if (isReading)
        {
            Actions.Visibility = Visibility.Collapsed;
            ReplaceButton.Visibility = Visibility.Collapsed;
            Loaded += async (_, _) => await RunAsync("read");
        }
        else
        {
            Loaded += (_, _) => Request.Focus();
        }
        SourceInitialized += (_, _) => PlaceByPointer();
        SizeChanged += (_, _) => PlaceByPointer();
    }

    private System.Drawing.Point? _pointer;

    /// <summary>Below the pointer, all of it on the pointer's screen.</summary>
    private void PlaceByPointer()
    {
        var pointer = _pointer ??= Forms.Cursor.Position;
        var screen = Forms.Screen.FromPoint(pointer).WorkingArea;
        var scale = PresentationSource.FromVisual(this)?.CompositionTarget?.TransformFromDevice.M11 ?? 1;
        var (left, top) = (pointer.X * scale, (pointer.Y + 16) * scale);
        Left = Math.Max(screen.Left * scale, Math.Min(left, screen.Right * scale - ActualWidth));
        Top = Math.Max(screen.Top * scale, Math.Min(top, screen.Bottom * scale - ActualHeight));
    }

    private async void AskOnEnter(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Enter && !string.IsNullOrWhiteSpace(Request.Text))
            await RunAsync("ask", Request.Text);
    }

    private async Task RunAsync(string action, string? note = null)
    {
        var request = ++_request;
        Result.Visibility = Visibility.Collapsed;
        Extra.Text = "";
        Answer.Text = Text.Of("Working…");
        var answer = await Core.WriteAsync(_settings, action, _text, note);
        if (request != _request) return;
        Answer.Text = answer.Text ?? answer.Problem ?? "";
        Extra.Text = string.Join("\n", answer.Points.Concat(answer.Terms).Select(line => "• " + line));
        if (answer.Text is null) return;
        Result.Visibility = Visibility.Visible;
        // Return again takes it.
        UpdateLayout();
        (ReplaceButton.IsVisible ? ReplaceButton : CopyButton).Focus();
    }

    private void CopyAnswer(object sender, RoutedEventArgs e)
    {
        if (Selection.Copy(Answer.Text)) Close();
    }

    private async void ReplaceText(object sender, RoutedEventArgs e)
    {
        var text = Answer.Text;
        // Hidden only after it gave the front to the app, which Windows allows to the window there.
        var replacing = Selection.ReplaceAsync(_app, text);
        Hide();
        // Left on the clipboard when the app cannot take it, so that the answer is not lost.
        if (!await replacing) Selection.Copy(text);
        Close();
    }
}
