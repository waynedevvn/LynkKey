using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;

namespace LynkKey;

/// <summary>What the panels are put together from.</summary>
internal static class Parts
{
    public static TextBlock Words(string text, double size = 13, FontWeight? weight = null, string? color = null)
    {
        var words = new TextBlock
        {
            Text = text, FontSize = size, FontWeight = weight ?? FontWeights.Normal,
            VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis,
        };
        if (color is not null) words.SetResourceReference(TextBlock.ForegroundProperty, color);
        return words;
    }

    /// <summary>Text to read, which can be selected and copied.</summary>
    public static TextBox Reading(string text, string color = "PanelText")
    {
        var box = new TextBox
        {
            Text = text, IsReadOnly = true, IsReadOnlyCaretVisible = false, BorderThickness = default,
            TextWrapping = TextWrapping.Wrap, Focusable = true, Margin = new Thickness(-2, 0, -2, 0),
        };
        box.SetResourceReference(Control.ForegroundProperty, color);
        return box;
    }

    /// <param name="color">Of the accent; null for the colour of the rest.</param>
    public static Glyph Icon(string kind, double size, string? color = "Accent", double weight = 2)
    {
        var glyph = new Glyph { Kind = kind, Width = size, Height = size, Weight = weight, IsHitTestVisible = false };
        if (color is not null) glyph.SetResourceReference(Glyph.AccentProperty, color);
        return glyph;
    }

    /// <summary>A white icon in a filled circle.</summary>
    public static Grid Badge(string kind, double size, string color)
    {
        var disc = new Ellipse();
        disc.SetResourceReference(Shape.FillProperty, color);
        return new Grid
        {
            Width = size, Height = size, VerticalAlignment = VerticalAlignment.Center,
            Children = { disc, new Glyph { Kind = kind, Foreground = Brushes.White, Weight = 3, Margin = new Thickness(size * 0.2) } },
        };
    }

    public static Grid Badge(string kind, double size, Color color)
    {
        var badge = Badge(kind, size, "Accent");
        ((Ellipse)badge.Children[0]).Fill = new SolidColorBrush(color);
        return badge;
    }

    /// <summary>Lights up under the pointer.</summary>
    /// <param name="name">For who cannot see it; null when `content` says it.</param>
    public static Button Lit(object content, double corner, Action act, string? name = null)
    {
        var button = new Button { Content = content, Tag = new CornerRadius(corner) };
        button.SetResourceReference(FrameworkElement.StyleProperty, "LitStyle");
        button.Click += (_, _) => act();
        if (name is not null)
        {
            AutomationProperties.SetName(button, name);
            button.ToolTip = name;
        }
        return button;
    }

    /// <summary>One line of a panel: an icon and what it does.</summary>
    public static Button Row(string kind, string title, Action act)
    {
        var icon = Icon(kind, 17);
        icon.Margin = new Thickness(0, 0, 9, 0);
        var words = Words(title, 13, FontWeights.Medium);
        var row = Lit(new StackPanel { Orientation = Orientation.Horizontal, Children = { icon, words } }, 6, act);
        AutomationProperties.SetName(row, title);
        (row.Height, row.Padding) = (30, new Thickness(12, 0, 12, 0));
        row.HorizontalContentAlignment = HorizontalAlignment.Left;
        row.Margin = new Thickness(8, 0, 8, 0);
        return row;
    }

    public static Button Close(Action act)
    {
        var button = Lit(Icon("Close", 11, null, 3), 11, act, Text.Of("Close"));
        (button.Width, button.Height, button.Opacity) = (22, 22, 0.65);
        return button;
    }

    public static Border Line(Thickness margin)
    {
        var line = new Border { Height = 1, Margin = margin };
        line.SetResourceReference(Border.BackgroundProperty, "PanelLine");
        return line;
    }

    /// <summary>Copies `text`, and says so.</summary>
    public static Button CopyButton(string text)
    {
        var button = new Button { Content = Text.Of("Copy"), VerticalAlignment = VerticalAlignment.Center };
        button.SetResourceReference(FrameworkElement.StyleProperty, "Link");
        button.Click += (_, _) => { if (Selection.Copy(text)) button.Content = Text.Of("Copied"); };
        return button;
    }

    public static StackPanel Stack(params UIElement[] parts)
    {
        var stack = new StackPanel();
        foreach (var part in parts) stack.Children.Add(part);
        return stack;
    }

    /// <summary>`right` keeps its width, `left` takes the rest.</summary>
    public static DockPanel Sides(UIElement left, UIElement right)
    {
        DockPanel.SetDock(right, Dock.Right);
        return new DockPanel { Children = { right, left } };
    }
}
