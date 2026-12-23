using System.IO;
using System.Windows;
using Forms = System.Windows.Forms;

namespace LynkKey;

/// <summary>The settings window, the icon by the clock, and the shortcuts of D46 and D47. Typing
/// needs none of it: that is the text service, in every app.</summary>
public partial class App : Application
{
    private const string InstanceName = "LynkKey.App";

    private Mutex? _instance;
    private EventWaitHandle? _show;
    private Forms.NotifyIcon? _icon;
    private HotKeys? _hotKeys;
    private MainWindow? _window;
    private WritingWindow? _writing;

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        if (e.Args is ["--check"])
        {
            Shutdown(SelfCheck.Run());
            return;
        }
        if (e.Args is ["--connect", var address, var key])
        {
            Shutdown(SelfCheck.Connect(address, key));
            return;
        }
        if (e.Args is ["--turn-on"] or ["--turn-off"])
        {
            Shutdown((e.Args is ["--turn-on"] ? Keyboards.Add() : Keyboards.Remove()) ? 0 : 1);
            return;
        }
        if (e.Args is ["--forget"])
        {
            Settings.Forget();
            Shutdown(0);
            return;
        }
        if (e.Args is ["--capture", var folder])
        {
            SelfCheck.Capture(folder);
            Shutdown(0);
            return;
        }

        _instance = new Mutex(true, InstanceName, out var isFirst);
        _show = new EventWaitHandle(false, EventResetMode.AutoReset, InstanceName + ".Show");
        if (!isFirst)
        {
            _show.Set();
            Shutdown();
            return;
        }
        ThreadPool.RegisterWaitForSingleObject(
            _show, (_, _) => Dispatcher.BeginInvoke(ShowSettings), null, Timeout.Infinite, false);

        AddIcon();
        _hotKeys = new HotKeys();
        // Ctrl+Shift with the letters of the Mac's shortcuts.
        _hotKeys.Add('R', () => Help(isReading: false));
        _hotKeys.Add('D', () => Help(isReading: true));
        if (e.Args is not ["--background"]) ShowSettings();
    }

    protected override void OnExit(ExitEventArgs e)
    {
        _icon?.Dispose();
        _hotKeys?.Dispose();
        base.OnExit(e);
    }

    private void AddIcon()
    {
        var menu = new Forms.ContextMenuStrip();
        menu.Items.Add(Text.Of("Lynk Settings…"), null, (_, _) => ShowSettings());
        menu.Items.Add(new Forms.ToolStripSeparator());
        menu.Items.Add(Text.Of("Quit Lynk Key"), null, (_, _) => Shutdown());
        using var image = GetResourceStream(new Uri("pack://application:,,,/AppIcon.ico")).Stream;
        _icon = new Forms.NotifyIcon
        {
            Icon = new System.Drawing.Icon(image, Forms.SystemInformation.SmallIconSize),
            Text = "Lynk Key",
            ContextMenuStrip = menu,
            Visible = true,
        };
        _icon.MouseClick += (_, click) =>
        {
            if (click.Button == Forms.MouseButtons.Left) ShowSettings();
        };
    }

    public void ShowSettings()
    {
        if (_window is null)
        {
            _window = new MainWindow();
            _window.Closed += (_, _) => _window = null;
        }
        _window.Show();
        if (_window.WindowState == WindowState.Minimized) _window.WindowState = WindowState.Normal;
        _window.Activate();
    }

    private async void Help(bool isReading)
    {
        if (!Settings.Load().AiRefine) return;
        var app = Selection.ForegroundApp();
        // Lynk Key's own windows have nothing to help with.
        if (app == IntPtr.Zero || Selection.IsOwn(app)) return;
        var text = await Selection.ReadAsync();
        _writing?.Close();
        _writing = new WritingWindow(app, text, isReading);
        _writing.Closed += (sender, _) => { if (ReferenceEquals(sender, _writing)) _writing = null; };
        _writing.Show();
        _writing.Activate();
    }
}
