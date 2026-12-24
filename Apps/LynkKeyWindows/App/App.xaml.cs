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
    private OtherInstance? _pictures;
    private MainWindow? _window;
    private Desk? _desk;
    private TrayPanel? _panel;
    /// <summary>A click on the icon first closes the panel, which must not open it again.</summary>
    private DateTime _panelClosed;

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        Palette.Follow();
        if (e.Args is ["--check"])
        {
            Shutdown(SelfCheck.Run());
            return;
        }
        if (e.Args is ["--switch"])
        {
            Shutdown(SelfCheck.Switch());
            return;
        }
        if (e.Args is ["--selected"])
        {
            Shutdown(SelfCheck.Selected());
            return;
        }
        if (e.Args is ["--picture-text", var file])
        {
            Shutdown(SelfCheck.PictureText(file));
            return;
        }
        if (e.Args is ["--field"])
        {
            Shutdown(SelfCheck.Field());
            return;
        }
        if (e.Args is ["--connect", var address, var key])
        {
            Shutdown(SelfCheck.Connect(address, key));
            return;
        }
        if (e.Args is ["--at-login", "on" or "off"])
        {
            LoginStart.Set(e.Args[1] == "on");
            Shutdown();
            return;
        }
        if (e.Args is ["--turn-on"] or ["--turn-off"])
        {
            if (e.Args is ["--turn-off"]) LoginStart.Set(false);
            Shutdown((e.Args is ["--turn-on"] ? Keyboards.Add() : Keyboards.Remove()) ? 0 : 1);
            return;
        }
        if (e.Args is ["--forget"])
        {
            Shutdown(Settings.Forget() ? 0 : 1);
            return;
        }
        if (e.Args is ["--capture", var folder, .. var kinds])
        {
            Pictures.Take(folder, kinds);
            Shutdown(0);
            return;
        }

        _instance = new Mutex(true, InstanceName, out var isFirst);
        _show = new EventWaitHandle(false, EventResetMode.AutoReset, InstanceName + ".Show");
        // From the menu of a picture in File Explorer.
        var picture = e.Args is ["--picture", var path] ? path : null;
        if (!isFirst)
        {
            if (picture is null) _show.Set();
            else OtherInstance.Send(picture);
            Shutdown();
            return;
        }
        ThreadPool.RegisterWaitForSingleObject(
            _show, (_, _) => Dispatcher.BeginInvoke(ShowSettings), null, Timeout.Infinite, false);

        // Written on the first run too, so that the text service has them.
        var settings = Settings.Load();
        settings.WriteOptions();
        Typefaces.Use(Typefaces.Current(settings.Typeface));
        AddIcon();
        _desk = new Desk();
        _desk.AddsService += AddService;
        _desk.ChatsTurnedOff += TurnChatsOff;
        _hotKeys = new HotKeys();
        _hotKeys.Add("help", () => { if (Settings.Load().AiRefine) _desk.OpenMenu(); });
        _hotKeys.Add("translate", () => _desk.Read());
        _hotKeys.Add("area", () => _desk.ReadArea());
        HotKeys.Update();
        _pictures = new OtherInstance(_desk.ReadPicture);
        if (picture is not null) _desk.ReadPicture(picture);
        else if (e.Args is not ["--background"]) ShowSettings();
    }

    protected override void OnExit(ExitEventArgs e)
    {
        _icon?.Dispose();
        _hotKeys?.Dispose();
        _pictures?.Dispose();
        _desk?.Dispose();
        base.OnExit(e);
    }

    private void AddIcon()
    {
        using var image = GetResourceStream(new Uri("pack://application:,,,/AppIcon.ico")).Stream;
        _icon = new Forms.NotifyIcon
        {
            Icon = new System.Drawing.Icon(image, Forms.SystemInformation.SmallIconSize),
            Text = "Lynk Key",
            Visible = true,
        };
        _icon.MouseUp += (_, _) => TogglePanel();
    }

    /// <summary>Where the pointer is on the icon: Windows does not tell the place of the icon itself.</summary>
    private void TogglePanel()
    {
        if (_panel is { IsOpen: true } || DateTime.UtcNow - _panelClosed < TimeSpan.FromMilliseconds(300))
        {
            _panel?.Leave();
            return;
        }
        // Asked before the panel is in front.
        var panel = new TrayPanel(InputSources.IsVietnamese(), InputSources.HasEnglish());
        panel.OpensSettings += ShowSettings;
        panel.ReadsArea += () => _desk?.ReadArea(isCovered: true);
        var pointer = Forms.Cursor.Position;
        var place = new Rect(pointer.X, pointer.Y, 1, 1);
        panel.ReadsCopied += () => _desk?.ReadCopied(place);
        panel.Quits += Shutdown;
        panel.Leaves += () => _panelClosed = DateTime.UtcNow;
        _panel = panel;
        panel.Open(place, Standing.Icon);
    }

    /// <summary>The user is writing somewhere else: says where to turn the suggestions on again.</summary>
    private void TurnChatsOff()
    {
        static void keep(bool isOn)
        {
            var settings = Settings.Load();
            settings.SuggestVersions = isOn;
            settings.Save();
        }
        keep(false);
        var notice = new ChatsAreOffPanel(() => keep(true));
        notice.Open(TrayIcon.PlaceOf(_icon), Standing.Icon);
        var life = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromSeconds(7) };
        life.Tick += (_, _) => { life.Stop(); notice.Leave(); };
        life.Start();
    }

    private void AddService()
    {
        ShowSettings();
        _window?.ShowForm(null);
    }

    public void ShowSettings()
    {
        if (_window is null)
        {
            _window = new MainWindow();
            _window.ChoosesArea += () => _desk?.ReadArea(isCovered: true);
            _window.Closed += (_, _) => _window = null;
        }
        _window.Show();
        if (_window.WindowState == WindowState.Minimized) _window.WindowState = WindowState.Normal;
        _window.Activate();
        UpdateWindow.CheckIfDue();
    }
}
