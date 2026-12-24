using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

namespace LynkKey;

/// <summary>What newer versions of .NET have and the one of every Windows 10 and 11 does not, under the same
/// names. The app stands on that one, so that its installer brings none (D1).</summary>
internal static class Compat
{
    private static readonly int OwnProcess = Process.GetCurrentProcess().Id;

    [DllImport("kernel32.dll")]
    private static extern ulong GetTickCount64();

    extension(Environment)
    {
        public static int ProcessId => OwnProcess;
        public static string ProcessPath => System.Reflection.Assembly.GetExecutingAssembly().Location;
        public static long TickCount64 => (long)GetTickCount64();
    }

    extension(Math)
    {
        public static double Clamp(double value, double least, double most) => Math.Min(Math.Max(value, least), most);
        public static int Clamp(int value, int least, int most) => Math.Min(Math.Max(value, least), most);
    }

    extension(Marshal)
    {
        public static string? PtrToStringUTF8(IntPtr text)
        {
            if (text == IntPtr.Zero) return null;
            var length = 0;
            while (Marshal.ReadByte(text, length) != 0) length++;
            var bytes = new byte[length];
            Marshal.Copy(text, bytes, 0, length);
            return Encoding.UTF8.GetString(bytes);
        }
    }

    extension(Convert)
    {
        /// <summary>Null when `text` is not base64.</summary>
        public static byte[]? BytesOfBase64(string? text)
        {
            try { return Convert.FromBase64String(text ?? ""); }
            catch (FormatException) { return null; }
        }
    }

    extension(File)
    {
        /// <summary>Whole or not at all, over what is there.</summary>
        public static void Replace(string draft, string path)
        {
            if (File.Exists(path)) File.Replace(draft, path, null);
            else File.Move(draft, path);
        }
    }

    public static string ReplaceLineEndings(this string text, string end = "\r\n") =>
        text.Replace("\r\n", "\n").Replace('\r', '\n').Replace("\n", end);

    public static bool TryPop<T>(this Stack<T> stack, out T item)
    {
        var isThere = stack.Count > 0;
        item = isThere ? stack.Pop() : default!;
        return isThere;
    }

    public static bool TryDequeue<T>(this Queue<T> queue, out T item)
    {
        var isThere = queue.Count > 0;
        item = isThere ? queue.Dequeue() : default!;
        return isThere;
    }

    public static bool TryAdd<TKey, TValue>(this Dictionary<TKey, TValue> all, TKey key, TValue value)
    {
        if (all.ContainsKey(key)) return false;
        all.Add(key, value);
        return true;
    }

    public static IEnumerable<T> DistinctBy<T, TKey>(this IEnumerable<T> all, Func<T, TKey> key)
    {
        var seen = new HashSet<TKey>();
        return all.Where(one => seen.Add(key(one)));
    }

    public static IEnumerable<T> TakeLast<T>(this T[] all, int count) => all.Skip(Math.Max(0, all.Length - count));

    public static async Task<T> WaitAsync<T>(this Task<T> task, TimeSpan patience)
    {
        if (await Task.WhenAny(task, Task.Delay(patience)) != task) throw new TimeoutException();
        return await task;
    }
}
