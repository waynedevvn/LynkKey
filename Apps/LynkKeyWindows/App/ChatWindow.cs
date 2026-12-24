using System.Windows;
using System.Windows.Automation;

namespace LynkKey;

/// <summary>Reads what a chat window shows above the field the user writes in (D48), only where they let the
/// service read by itself. `Conversation` of the core makes the messages out of it.</summary>
internal static class ChatWindow
{
    private const int MostElements = 6_000, MostText = 6_000;
    /// <summary>How far messages may stand out from the field on both sides, as in `Conversation`.</summary>
    private const double Margin = 110;
    private static readonly TimeSpan MostTime = TimeSpan.FromSeconds(3), Patience = TimeSpan.FromSeconds(4);

    /// <summary>The texts, and the field, in units of the screen; no texts when the app does not tell.</summary>
    public static async Task<(Core.HintPiece[] Pieces, Core.HintFrame? Field)> ReadAsync(
        IntPtr window, Rect field, CancellationToken end)
    {
        if (field.IsEmpty || field.Width <= 0) return ([], null);
        var scale = FloatingPanel.ScaleAt(field);
        Core.HintFrame unscaled(Rect place) => new(place.X / scale, place.Y / scale, place.Width / scale, place.Height / scale);
        var reading = Task.Run(() =>
        {
            try { return Read(window, field, Margin * scale, end); }
            // The window closed, or whatever else the app does wrong comes out as some error here.
            catch (Exception) { return []; }
        }, CancellationToken.None);
        var texts = await Task.WhenAny(reading, Task.Delay(Patience, CancellationToken.None)) == reading ? await reading : [];
        return ([.. texts.Select(one => new Core.HintPiece(unscaled(one.Place), one.Text))], unscaled(field));
    }

    private static List<(Rect Place, string Text)> Read(IntPtr window, Rect field, double margin, CancellationToken end)
    {
        var until = DateTime.UtcNow + MostTime;
        while (true)
        {
            var texts = Texts(window, field, margin, until, end);
            // Apps made of web pages begin to tell their text only once asked.
            if (texts.Count > 1 || end.IsCancellationRequested || DateTime.UtcNow > until) return texts;
            Thread.Sleep(400);
        }
    }

    private static List<(Rect Place, string Text)> Texts(
        IntPtr window, Rect field, double margin, DateTime until, CancellationToken end)
    {
        var found = new List<(Rect, string)>();
        var cache = new CacheRequest();
        foreach (var property in new[]
        {
            AutomationElement.NameProperty, AutomationElement.BoundingRectangleProperty,
            AutomationElement.ControlTypeProperty, AutomationElement.IsOffscreenProperty,
        }) cache.Add(property);
        using var use = cache.Activate();
        var whole = AutomationElement.FromHandle(window);
        var frame = whole.Cached.BoundingRectangle;
        if (frame.IsEmpty || field.Top <= frame.Top) return found;
        var region = new Rect(new Point(field.Left - margin, frame.Top), new Point(field.Right + margin, field.Top));
        var waiting = new Stack<AutomationElement>([whole]);
        var (count, length) = (0, 0);
        // The last children first: the newest messages stand right above the field.
        while (waiting.TryPop(out var next) && length < MostText)
        {
            if (++count > MostElements || DateTime.UtcNow > until || end.IsCancellationRequested) break;
            var about = next.Cached;
            var (place, kind) = (about.BoundingRectangle, about.ControlType);
            var hasPlace = place is { IsEmpty: false, Width: > 0, Height: > 0 };
            if (hasPlace && !place.IntersectsWith(region)) continue;
            if (kind == ControlType.Edit || kind == ControlType.ComboBox || kind == ControlType.Button) continue;
            var parts = kind == ControlType.Text ? null : next.FindAll(TreeScope.Children, System.Windows.Automation.Condition.TrueCondition);
            if (parts is { Count: > 0 })
            {
                foreach (AutomationElement part in parts) waiting.Push(part);
                continue;
            }
            // Some apps draw a whole message as one element.
            var isMessage = kind == ControlType.Text || kind == ControlType.ListItem || kind == ControlType.DataItem
                || kind == ControlType.Group || kind == ControlType.Custom;
            if (!isMessage || !hasPlace || about.IsOffscreen || string.IsNullOrWhiteSpace(about.Name)) continue;
            found.Add((place, about.Name));
            length += about.Name.Length;
        }
        found.Reverse();
        return found;
    }
}
