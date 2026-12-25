using System.Windows.Threading;

namespace LynkKey;

/// <summary>Looks at what the user writes each time they pause (D46, D48), and lets go of it with the next
/// key: typing always goes first. Which key is pressed is never asked; Windows only tells when one
/// was.</summary>
internal sealed class WritingWatch : IDisposable
{
    /// <summary>How long without a key counts as a pause, in milliseconds.</summary>
    private const int Pause = 600;
    private static readonly TimeSpan Slow = TimeSpan.FromMilliseconds(250), Fast = TimeSpan.FromMilliseconds(60);

    private readonly DispatcherTimer _glance = new(DispatcherPriority.Input) { Interval = Slow };
    private uint _seen = SelectionWatch.LastInputTime();
    /// <summary>A key was pressed, and what came of it not looked at yet.</summary>
    private bool _hasTyped;
    /// <summary>Tells the latest pause from older ones still being read.</summary>
    private int _turn;

    /// <summary>Whether anything wants to know. Off, nothing is read.</summary>
    public Func<bool> IsWanted { get; set; } = () => false;
    /// <summary>The user paused in a field, where nothing is selected and nothing of Lynk Key's is
    /// open.</summary>
    public event Action<WritingField>? Paused;
    /// <summary>A key was pressed: whatever is shown about the text goes away at once.</summary>
    public event Action? Typed;
    /// <summary>The mouse was pressed, turned its wheel, or another window came to the front.</summary>
    public event Action? Left;

    /// <param name="mouse">The one watch of the mouse.</param>
    public WritingWatch(SelectionWatch mouse)
    {
        // A click on what Lynk Key shows about the text is no click elsewhere.
        mouse.Pressed += place => { if (!Selection.IsOwnAt(place)) Leave(); };
        _glance.Tick += (_, _) => Look();
        _glance.Start();
    }

    public void Dispose() => _glance.Stop();

    /// <summary>The last keys were Lynk Key's own.</summary>
    public void Settle()
    {
        _seen = SelectionWatch.LastInputTime();
        _hasTyped = false;
    }

    /// <summary>Lynk Key took a press of `key`: it is no typing, and neither is its release.</summary>
    public void Forgive(ushort key)
    {
        Settle();
        _forgiven = key;
    }

    /// <summary>0 for none.</summary>
    private ushort _forgiven;

    [System.Runtime.InteropServices.DllImport("user32.dll", ExactSpelling = true)]
    private static extern short GetAsyncKeyState(int key);

    /// <summary>Looks at the text as after a pause.</summary>
    public async void LookNow()
    {
        var turn = ++_turn;
        _hasTyped = false;
        var field = await WritingField.ReadAsync();
        if (field is not null && turn == _turn && !SelectionWatch.HasTyped(_seen)) Paused?.Invoke(field);
    }

    private IntPtr _front;

    private void Leave()
    {
        _turn++;
        Left?.Invoke();
    }

    private void Look()
    {
        var front = Selection.ForegroundApp();
        if (front != _front && !Selection.IsOwn(front))
        {
            _front = front;
            Leave();
        }
        if (_forgiven != 0)
        {
            // Asked first: a release after it is seen by the next look.
            var isHeld = GetAsyncKeyState(_forgiven) < 0;
            Settle();
            if (!isHeld) _forgiven = 0;
            return;
        }
        if (SelectionWatch.HasTyped(_seen))
        {
            _seen = SelectionWatch.LastInputTime();
            if (Selection.IsOwn(front)) return;
            _turn++;
            Typed?.Invoke();
            _hasTyped = true;
            _glance.Interval = Fast;
            return;
        }
        if (!_hasTyped || unchecked((uint)Environment.TickCount) - _seen < Pause) return;
        _glance.Interval = _showing.Count > 0 ? Fast : Slow;
        _hasTyped = false;
        if (IsWanted()) LookNow();
    }

    /// <summary>While something is shown about the text, the next key should take it away at
    /// once.</summary>
    public void Shows(object who, bool isShown)
    {
        if (isShown) _showing.Add(who);
        else _showing.Remove(who);
        _glance.Interval = _showing.Count > 0 ? Fast : Slow;
    }

    private readonly HashSet<object> _showing = [];
}
