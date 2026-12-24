using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Effects;
using Forms = System.Windows.Forms;

namespace LynkKey;

/// <summary>Where a panel stands about its anchor.</summary>
public enum Standing
{
    /// <summary>A bubble whose arrow points at the text, below it, or above when there is no room.</summary>
    Bubble,
    /// <summary>Near the text on the same side, without an arrow.</summary>
    Bar,
    /// <summary>At the icon by the clock, on the side of it that is on the screen.</summary>
    Icon,
    /// <summary>Its top left corner is at the anchor's.</summary>
    Corner,
    /// <summary>Right below the caret, or above it when the panel has no room there.</summary>
    Caret,
    /// <summary>Exactly over it, there at once; clicks go through.</summary>
    Over,
}

/// <summary>A panel over the other apps: round, on a blurred picture of what is behind it, with a light
/// rim and a shadow. It grows out of what it is about and shrinks back into it. The measures are those
/// of the Mac app (GlassBackground, FloatingPanel, AnchoredPopover).</summary>
public class FloatingPanel : Window
{
    /// <summary>Around the panel, for its shadow.</summary>
    protected const double Room = 28;
    /// <summary>The menu with everything open: all panels of one text stand on the same side of it.</summary>
    private const double Tallest = 420;

    [DllImport("user32.dll")]
    private static extern IntPtr GetWindowLongPtrW(IntPtr window, int index);
    [DllImport("user32.dll")]
    private static extern IntPtr SetWindowLongPtrW(IntPtr window, int index, IntPtr value);
    [DllImport("user32.dll")]
    private static extern bool SetWindowPos(
        IntPtr window, IntPtr after, int x, int y, int width, int height, uint flags);
    [DllImport("user32.dll")]
    private static extern IntPtr MonitorFromPoint(System.Drawing.Point point, uint flags);
    [DllImport("shcore.dll")]
    private static extern int GetDpiForMonitor(IntPtr monitor, int type, out uint x, out uint y);

    private readonly Grid _all = new();
    private readonly PanelSkin _shadow = new(isShadow: true), _skin = new(isShadow: false);
    private readonly ContentPresenter _holder = new();
    private readonly ScaleTransform _size = new(1, 1);
    private readonly bool _takesKeys;
    private Standing _standing;
    /// <summary>In pixels of the screen.</summary>
    private Rect _anchor;
    private Rect _place;
    private Forms.Screen? _screen;
    private double _scale = 1;
    private Backdrop? _backdrop;
    private bool _isLeaving;

    /// <summary>It is on its way out.</summary>
    public event Action? Leaves;

    /// <summary>It is there, and not on its way out.</summary>
    public bool IsOpen => IsVisible && !_isLeaving;

    /// <param name="takesKeys">The panel takes the keyboard, and closes when another window does;
    /// else the app keeps its caret and selection.</param>
    protected FloatingPanel(double corner, bool takesKeys)
    {
        _takesKeys = takesKeys;
        (_shadow.Corner, _skin.Corner) = (corner, corner);
        (Title, WindowStyle, AllowsTransparency) = ("Lynk Key", WindowStyle.None, true);
        (Background, ResizeMode, ShowInTaskbar) = (Brushes.Transparent, ResizeMode.NoResize, false);
        (Topmost, ShowActivated, SizeToContent) = (true, takesKeys, SizeToContent.WidthAndHeight);
        (FontSize, UseLayoutRounding) = (13, true);
        // Letters stand on whole pixels; between them small text comes out thin and pale.
        TextOptions.SetTextFormattingMode(this, TextFormattingMode.Display);
        SetResourceReference(FontFamilyProperty, "Font");
        SetResourceReference(ForegroundProperty, "PanelText");
        foreach (var part in new FrameworkElement[] { _shadow, _skin, _holder })
        {
            part.Margin = new Thickness(Room);
            _all.Children.Add(part);
        }
        (_all.RenderTransform, _all.Opacity) = (_size, 0);
        Content = _all;
        // Windows makes no window narrower than about 136 pixels; a small panel stays as small as it is.
        (_all.HorizontalAlignment, _all.VerticalAlignment) = (HorizontalAlignment.Left, VerticalAlignment.Top);
        _all.SizeChanged += (_, _) => Place();
        PreviewKeyDown += (_, press) =>
        {
            if (press.Key != Key.Escape) return;
            press.Handled = true;
            Leave();
        };
        Deactivated += (_, _) => { if (_takesKeys) Leave(); };
        SourceInitialized += (_, _) => Dress();
        Closed += (_, _) => _backdrop = null;
    }

    /// <summary>False for one that draws all of itself.</summary>
    protected bool HasSkin
    {
        set => _skin.Visibility = _shadow.Visibility = value ? Visibility.Visible : Visibility.Collapsed;
    }

    protected object? Inside { get => _holder.Content; set => _holder.Content = value; }

    /// <summary>Out of Alt+Tab, and without the keyboard unless it needs it.</summary>
    private void Dress()
    {
        const int extended = -20;
        const long tool = 0x80, noActivate = 0x08000000, passesClicks = 0x20;
        var window = new WindowInteropHelper(this).Handle;
        AddStyle(window, extended, tool | (_takesKeys ? 0 : noActivate) | (_standing == Standing.Over ? passesClicks : 0));
    }

    internal static void AddStyle(IntPtr window, int index, long style) =>
        SetWindowLongPtrW(window, index, (IntPtr)(GetWindowLongPtrW(window, index).ToInt64() | style));

    /// <summary>The factor from units to pixels on the screen `place` is on.</summary>
    public static double ScaleAt(Rect place)
    {
        var monitor = MonitorFromPoint(new((int)place.X, (int)place.Y), 2);
        return monitor != IntPtr.Zero && GetDpiForMonitor(monitor, 0, out var dpi, out _) == 0 ? dpi / 96.0 : 1;
    }

    /// <param name="anchor">What it is about, in pixels of the screen.</param>
    public void Open(Rect anchor, Standing standing)
    {
        (_anchor, _standing) = (anchor, standing);
        _screen = Forms.Screen.FromPoint(new((int)anchor.X, (int)anchor.Y));
        _scale = ScaleAt(anchor);
        var all = _screen.Bounds;
        if (_skin.Visibility == Visibility.Visible)
            _backdrop = Backdrop.Take(new Int32Rect(all.X, all.Y, all.Width, all.Height), _scale);
        // On that screen before it is shown, so that Windows gives it the scale of it.
        var window = new WindowInteropHelper(this).EnsureHandle();
        Move(window, anchor.X, anchor.Y);
        if (standing == Standing.Over) _all.Opacity = 1;
        Show();
        UpdateLayout();
        Place();
        if (_takesKeys) Activate();
        if (standing != Standing.Over) Grow();
    }

    /// <summary>Does what `Open` does, and shows nothing.</summary>
    public void Warm()
    {
        var all = Forms.Screen.PrimaryScreen!.Bounds;
        _backdrop = Backdrop.Take(new Int32Rect(all.X, all.Y, all.Width, all.Height), 1);
        new WindowInteropHelper(this).EnsureHandle();
        _all.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
        _all.Arrange(new Rect(_all.DesiredSize));
        _all.UpdateLayout();
    }

    private static void Move(IntPtr window, double x, double y) =>
        // Keeps its size, its place among the windows and who is active.
        SetWindowPos(window, IntPtr.Zero, (int)Math.Round(x), (int)Math.Round(y), 0, 0, 0x1 | 0x4 | 0x10);

    // MARK: - Place

    /// <summary>Where it stands, in pixels of the screen, for `Pictures`.</summary>
    internal Rect Stands => _place;

    private void Place()
    {
        if (_screen is null || _all.ActualWidth == 0) return;
        var area = _screen.WorkingArea;
        var room = Room * _scale;
        var (width, height) = (_all.ActualWidth * _scale - 2 * room, _all.ActualHeight * _scale - 2 * room);
        double inset = (PanelSkin.Bubble + PanelSkin.Base / 2) * _scale, gap = 2 * _scale, away = 8 * _scale;
        double within(double value, double size, double low, double high) => Math.Max(low, Math.Min(value, high - size));
        var isBelow = _anchor.Bottom + Tallest * _scale <= area.Bottom || _anchor.Top - area.Top < Tallest * _scale;
        var tip = _anchor.X + _anchor.Width / 2;
        double x, y;
        Point from;
        switch (_standing)
        {
            case Standing.Bubble:
                x = within(_anchor.X - inset, width, area.Left, area.Right);
                y = within(isBelow ? _anchor.Bottom + gap : _anchor.Top - gap - height, height, area.Top, area.Bottom);
                tip = Math.Clamp(tip, x + Math.Min(inset, width / 2), x + width - Math.Min(inset, width / 2));
                var side = isBelow ? ArrowSide.Top : ArrowSide.Bottom;
                foreach (var skin in new[] { _shadow, _skin }) skin.Point(side, (tip - x) / _scale);
                // After the arrow took its room the size changes, and this runs once more.
                _holder.Margin = new Thickness(
                    Room, Room + (isBelow ? PanelSkin.Arrow : 0), Room, Room + (isBelow ? 0 : PanelSkin.Arrow));
                from = new Point(tip, isBelow ? y : y + height);
                break;
            case Standing.Bar:
                x = within(_anchor.X - inset, width, area.Left, area.Right);
                y = isBelow ? _anchor.Bottom + away : _anchor.Top - away - height;
                y = within(y, height, area.Top, area.Bottom);
                from = new Point(x, isBelow ? y : y + height);
                break;
            case Standing.Icon:
                x = within(tip - width / 2, width, area.Left + away, area.Right - away);
                var middle = _anchor.Y + _anchor.Height / 2;
                var isAbove = middle > area.Top + area.Height / 2;
                y = isAbove
                    ? Math.Min(_anchor.Top, area.Bottom) - away - height
                    : Math.Max(_anchor.Bottom, area.Top) + away;
                y = within(y, height, area.Top, area.Bottom);
                from = new Point(Math.Clamp(tip, x, x + width), isAbove ? y + height : y);
                break;
            case Standing.Caret:
                const double near = 6;
                x = within(_anchor.X, width, area.Left, area.Right);
                var hasRoom = _anchor.Bottom + near * _scale + height <= area.Bottom;
                y = within(hasRoom ? _anchor.Bottom + near * _scale : _anchor.Top - near * _scale - height, height, area.Top, area.Bottom);
                from = new Point(x, hasRoom ? y : y + height);
                break;
            case Standing.Over:
                (x, y, from) = (_anchor.X, _anchor.Y, _anchor.TopLeft);
                break;
            default:
                x = within(_anchor.X, width, area.Left + away, area.Right - away);
                y = within(_anchor.Y, height, area.Top + away, area.Bottom - away);
                from = new Point(x, y);
                break;
        }
        _place = new Rect(x, y, Math.Max(1, width), Math.Max(1, height));
        (_size.CenterX, _size.CenterY) = ((from.X - x) / _scale + Room, (from.Y - y) / _scale + Room);
        _skin.Behind = _backdrop?.Behind(_place);
        Move(new WindowInteropHelper(this).Handle, x - room, y - room);
    }

    /// <summary>Moves with the pointer until the button is up; what is behind it moves the other way.</summary>
    protected void DragAlong()
    {
        var start = Forms.Cursor.Position;
        var first = _place.TopLeft;
        void follow(object sender, MouseEventArgs move)
        {
            var now = Forms.Cursor.Position;
            _place = new Rect(first.X + now.X - start.X, first.Y + now.Y - start.Y, _place.Width, _place.Height);
            // It stays where the user put it when its size changes.
            (_anchor, _standing) = (_place, Standing.Corner);
            _skin.Behind = _backdrop?.Behind(_place);
            Move(new WindowInteropHelper(this).Handle, _place.X - Room * _scale, _place.Y - Room * _scale);
        }
        void end(object sender, MouseEventArgs up)
        {
            MouseMove -= follow;
            LostMouseCapture -= end;
            MouseLeftButtonUp -= release;
        }
        void release(object sender, MouseButtonEventArgs up) => ReleaseMouseCapture();
        MouseMove += follow;
        LostMouseCapture += end;
        MouseLeftButtonUp += release;
        CaptureMouse();
    }

    // MARK: - Motion

    /// <summary>Grows again, to another text or after it began to leave.</summary>
    private void Grow()
    {
        _isLeaving = false;
        _all.IsHitTestVisible = true;
        if (Palette.MovesLess)
        {
            Animate(_all, OpacityProperty, 0, 1, 0.12, new CubicEase());
            return;
        }
        var spring = new Spring();
        _size.BeginAnimation(ScaleTransform.ScaleXProperty, Change(0.3, 1, Spring.Time, spring));
        _size.BeginAnimation(ScaleTransform.ScaleYProperty, Change(0.3, 1, Spring.Time, spring));
        Animate(_all, OpacityProperty, 0, 1, 0.16, new CubicEase());
    }

    /// <summary>Shrinks back and closes.</summary>
    public void Leave()
    {
        if (_isLeaving || !IsVisible) return;
        _isLeaving = true;
        _all.IsHitTestVisible = false;
        Leaves?.Invoke();
        var ease = new QuadraticEase { EasingMode = EasingMode.EaseIn };
        var gone = Change(null, 0, Palette.MovesLess ? 0.12 : 0.18, ease);
        gone.Completed += (_, _) => { if (_isLeaving) Close(); };
        if (!Palette.MovesLess)
        {
            _size.BeginAnimation(ScaleTransform.ScaleXProperty, Change(null, 0.12, 0.18, ease));
            _size.BeginAnimation(ScaleTransform.ScaleYProperty, Change(null, 0.12, 0.18, ease));
        }
        _all.BeginAnimation(OpacityProperty, gone);
    }

    private static void Animate(
        UIElement one, DependencyProperty what, double from, double to, double time, IEasingFunction ease) =>
        one.BeginAnimation(what, Change(from, to, time, ease));

    private static DoubleAnimation Change(double? from, double to, double time, IEasingFunction ease) =>
        new() { From = from, To = to, Duration = TimeSpan.FromSeconds(time), EasingFunction = ease };

    /// <summary>SwiftUI's spring(duration: 0.24, bounce: 0.18).</summary>
    private sealed class Spring : EasingFunctionBase
    {
        public const double Time = 0.4;

        public Spring() => EasingMode = EasingMode.EaseIn;

        protected override double EaseInCore(double part)
        {
            const double damping = 0.82, speed = 2 * Math.PI / 0.24;
            var time = part * Time;
            var turning = speed * Math.Sqrt(1 - damping * damping);
            var left = Math.Exp(-damping * speed * time)
                * (Math.Cos(turning * time) + damping * speed / turning * Math.Sin(turning * time));
            return part >= 1 ? 1 : 1 - left;
        }

        protected override Freezable CreateInstanceCore() => new Spring();
    }
}

public enum ArrowSide { None, Top, Bottom }

/// <summary>The body of a panel without what is in it, or its shadow.</summary>
public sealed class PanelSkin : FrameworkElement
{
    public const double Arrow = 11, Base = 28, Bubble = 18;

    private readonly bool _isShadow;
    private ArrowSide _side;
    private double _tip;
    private Brush? _behind;

    /// <summary>Of the corners; half the height at most.</summary>
    public double Corner { get; set; }

    public Brush? Behind { get => _behind; set { _behind = value; InvalidateVisual(); } }

    public PanelSkin(bool isShadow)
    {
        _isShadow = isShadow;
        IsHitTestVisible = !isShadow;
        if (isShadow)
            Effect = new DropShadowEffect
            {
                BlurRadius = 20, ShadowDepth = 3, Direction = 270, Color = Colors.Black,
                Opacity = Palette.IsDark ? 0.5 : 0.3,
            };
    }

    /// <summary>Has an arrow on `side`, `tip` from the left.</summary>
    public void Point(ArrowSide side, double tip)
    {
        (_side, _tip) = (side, tip);
        InvalidateVisual();
    }

    private Brush Color(string name) => (Brush)FindResource(name);

    protected override void OnRender(DrawingContext drawing)
    {
        if (ActualWidth == 0 || ActualHeight == 0) return;
        if (_isShadow)
        {
            drawing.DrawGeometry(Color("Page"), new Pen(Color("PanelEdge"), 1.5), Shape(0));
            return;
        }
        drawing.DrawGeometry(_behind ?? Color("Page"), null, Shape(0));
        drawing.DrawGeometry(Color("PanelShade"), new Pen(Color("PanelRim"), 1), Shape(0.5));
    }

    private Geometry Shape(double inset)
    {
        var top = _side == ArrowSide.Top ? Arrow : 0;
        var body = new Rect(
            inset, top + inset, Math.Max(0, ActualWidth - 2 * inset),
            Math.Max(0, ActualHeight - (_side == ArrowSide.None ? 0 : Arrow) - 2 * inset));
        var corner = Math.Min(Corner, Math.Min(body.Width, body.Height) / 2);
        var box = new RectangleGeometry(body, corner, corner);
        if (_side == ArrowSide.None) return box;
        // Two curves that leave the side smoothly and meet in a round tip.
        var (from, to) = _side == ArrowSide.Top
            ? (body.Top, inset * 1.4) : (body.Bottom, ActualHeight - inset * 1.4);
        Point at(double along, double away) => new(_tip + along, from + (to - from) * away);
        const double half = Base / 2;
        var arrow = new PathFigure(at(-half, -0.3),
        [
            new LineSegment(at(-half, 0), true),
            new BezierSegment(at(-half * 0.6, 0), at(-5.5, 0.62), at(-2.5, 0.88), true),
            new QuadraticBezierSegment(at(0, 1.1), at(2.5, 0.88), true),
            new BezierSegment(at(5.5, 0.62), at(half * 0.6, 0), at(half, 0), true),
            new LineSegment(at(half, -0.3), true),
        ], true);
        return Geometry.Combine(box, new PathGeometry([arrow]), GeometryCombineMode.Union, null);
    }
}
