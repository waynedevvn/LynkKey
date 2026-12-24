using System.Windows;
using System.Windows.Input;
using System.Windows.Media;

namespace LynkKey;

/// <summary>A window beside the settings: its title and a button to close it, on the page of the settings
/// (`PlainWindow` in Look.xaml).</summary>
public class PlainWindow : Window
{
    /// <summary>As high as its content, on any screen.</summary>
    protected PlainWindow()
    {
        SetResourceReference(StyleProperty, typeof(PlainWindow));
        // As in the settings: the usual mode draws small text fainter.
        TextOptions.SetTextFormattingMode(this, TextFormattingMode.Display);
        MaxHeight = SystemParameters.WorkArea.Height;
        CommandBindings.Add(new CommandBinding(SystemCommands.CloseWindowCommand, (_, _) => Close()));
        CommandBindings.Add(new CommandBinding(SystemCommands.MinimizeWindowCommand, (_, _) => WindowState = WindowState.Minimized));
        PreviewKeyDown += (_, press) =>
        {
            if (press.Key != Key.Escape || !Leave()) return;
            press.Handled = true;
        };
    }

    /// <summary>What Escape does; false when it has no meaning now.</summary>
    protected virtual bool Leave()
    {
        Close();
        return true;
    }

    public void Front()
    {
        Show();
        if (WindowState == WindowState.Minimized) WindowState = WindowState.Normal;
        Activate();
    }
}
