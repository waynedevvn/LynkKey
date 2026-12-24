# A trial, taken out again: how Windows reads the small letters of Notepad, drawn in several ways.
# For Windows PowerShell 5.1, which knows WinRT.
Add-Type -AssemblyName System.Drawing, System.Windows.Forms, System.Runtime.WindowsRuntime
Add-Type @'
using System; using System.Runtime.InteropServices; using System.Drawing;
public static class Win {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr p, IntPtr a, string c, string t);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr SendMessage(IntPtr w, int m, IntPtr a, string s);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr w, ref Point p);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr w, IntPtr a, int x, int y, int cx, int cy, uint f);
}
'@ -ReferencedAssemblies System.Drawing
$null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Foundation, ContentType = WindowsRuntime]
$null = [Windows.Globalization.Language, Windows.Foundation, ContentType = WindowsRuntime]
$null = [Windows.Storage.Streams.IRandomAccessStream, Windows.Storage.Streams, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Foundation, ContentType = WindowsRuntime]
$null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
$asTask = ([WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
function Wait-For($job, $type) { $task = $asTask.MakeGenericMethod($type).Invoke($null, @($job)); $task.Wait(); $task.Result }
$engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage([Windows.Globalization.Language]::new('en-US'))
function Read-Picture($bitmap) {
    $file = "$env:TEMP\trial.png"
    $bitmap.Save($file, [Drawing.Imaging.ImageFormat]::Png)
    $stored = Wait-For ([Windows.Storage.StorageFile]::GetFileFromPathAsync($file)) ([Windows.Storage.StorageFile])
    $stream = Wait-For ($stored.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
    $decoder = Wait-For ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
    $soft = Wait-For ($decoder.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
    $text = (Wait-For ($engine.RecognizeAsync($soft)) ([Windows.Media.Ocr.OcrResult])).Text
    $stream.Dispose()
    $text
}
function Get-Grey($from) {
    $to = [Drawing.Bitmap]::new($from.Width, $from.Height)
    for ($y = 0; $y -lt $from.Height; $y++) { for ($x = 0; $x -lt $from.Width; $x++) {
        $c = $from.GetPixel($x, $y); $g = [int](($c.R + $c.G + $c.B) / 3); $to.SetPixel($x, $y, [Drawing.Color]::FromArgb($g, $g, $g)) } }
    $to
}
function Get-Scaled($from, $scale, $mode, $margin) {
    $to = [Drawing.Bitmap]::new([int]($from.Width * $scale) + 2 * $margin, [int]($from.Height * $scale) + 2 * $margin)
    $g = [Drawing.Graphics]::FromImage($to)
    $g.Clear($from.GetPixel(0, 0))
    $g.InterpolationMode = $mode
    $g.PixelOffsetMode = 'HighQuality'
    $g.DrawImage($from, $margin, $margin, [int]($from.Width * $scale), [int]($from.Height * $scale))
    $g.Dispose()
    $to
}
$notepad = Start-Process notepad -PassThru
Start-Sleep 5
$notepad.Refresh()
$window = $notepad.MainWindowHandle
$null = [Win]::SetWindowPos($window, [IntPtr](-1), 100, 100, 900, 500, 0)
$field = [Win]::FindWindowEx($window, [IntPtr]::Zero, 'Edit', $null)
foreach ($said in 'The ferry leaves the harbour at noon', "Settings are saved for each user.`r`nClick Apply to use them now, or Cancel to go back.") {
    $null = [Win]::SendMessage($field, 12, [IntPtr]::Zero, $said)
    Start-Sleep 1
    $at = [Drawing.Point]::new(0, 0)
    $null = [Win]::ClientToScreen($field, [ref]$at)
    $shot = [Drawing.Bitmap]::new(421, 61)
    $g = [Drawing.Graphics]::FromImage($shot)
    $g.CopyFromScreen($at, [Drawing.Point]::Empty, $shot.Size)
    $g.Dispose()
    Write-Host "=== $said"
    for ($y = 0; $y -lt 40; $y++) {
        $row = ''
        for ($x = 0; $x -lt 200; $x++) { $c = $shot.GetPixel($x, $y); $row += '{0:x}' -f [int][Math]::Floor(($c.R + $c.G + $c.B) / 48.0001) }
        Write-Host "| $row"
    }
    foreach ($color in 'colour', 'grey') {
        $base = if ($color -eq 'grey') { Get-Grey $shot } else { $shot }
        foreach ($mode in 'HighQualityBicubic', 'HighQualityBilinear', 'NearestNeighbor') {
            foreach ($scale in 1, 1.5, 2, 2.5, 3, 4, 5) {
                foreach ($margin in 0, 24, 60) {
                    $read = Read-Picture (Get-Scaled $base $scale $mode $margin)
                    $isRight = ($read -replace '\s+', ' ') -eq ($said -replace '\s+', ' ')
                    Write-Host "$(if ($isRight) { 'RIGHT' } else { 'wrong' }) $color $mode x$scale margin $margin -> $read"
                }
            }
        }
    }
}
Stop-Process $notepad -Force
