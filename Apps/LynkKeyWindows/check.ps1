# Installs the build of build.ps1, types with it, takes pictures of its windows, and uninstalls it.
# Side effects: installs, takes the screen, deletes the Lynk Key settings of this account
#
# Usage: Apps/LynkKeyWindows/check.ps1    (as an administrator, on a PC nobody is typing on)
# Output: build/windows/pictures. Exit status: 0 all as expected, 1 not.
$ErrorActionPreference = 'Stop'
$out = (Resolve-Path "$PSScriptRoot/../../build/windows").Path
$setup = (Get-ChildItem "$out/LynkKey-*-windows-x64.exe" | Select-Object -Last 1).FullName
$app = "$env:ProgramFiles/Lynk Key"
$class = 'Registry::HKEY_LOCAL_MACHINE\Software\Classes\CLSID\{EBB686E6-1601-4278-AF89-DF31DE88DBA2}'
$wrong = @()

function Test-Step([string]$name, [scriptblock]$step) {
    Write-Host "--- $name"
    $passed = $false
    try { $passed = [bool](& $step | Select-Object -Last 1) } catch { Write-Host $_ }
    Write-Host $(if ($passed) { "ok   $name" } else { "FAIL $name" })
    if (-not $passed) { $script:wrong += $name }
}
function Invoke-App([string]$file, [string[]]$arguments, [int]$seconds = 120) {
    $process = Start-Process $file -ArgumentList $arguments -PassThru
    $null = $process.Handle
    if (-not $process.WaitForExit($seconds * 1000)) { $process.Kill(); throw "$file did not end" }
    $process.ExitCode
}
function Test-Typing([string[]]$mode) {
    & "$out/cmake/Release/TypingTest.exe" @mode | Out-Host
    $LASTEXITCODE -eq 0
}

Test-Step 'installs' {
    (Invoke-App $setup '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/LOG=$out/install.log" 300) -eq 0 -and
        (Test-Path "$app/LynkKey.exe") -and (Test-Path $class)
}
Test-Step 'the settings app and its core answer' {
    $code = Invoke-App "$app/LynkKey.exe" '--check'
    Get-Content "$env:TEMP/check.txt" -ErrorAction Ignore | Out-Host
    $code -eq 0
}
Test-Step 'joins the keyboard list' { (Invoke-App "$app/LynkKey.exe" '--turn-on') -eq 0 }
Test-Step 'types Telex' { Test-Typing @() }
# Windows starts the text service at another moment once a program has used it.
Test-Step 'types Telex in a second program' { Test-Typing @() }
Test-Step 'types in Notepad and Edge' { Test-Typing 'apps' }
reg.exe add 'HKCU\Software\Lynk Key' /v TypingOptions /t REG_DWORD /d 0x80000099 /f | Out-Null
Test-Step 'types VNI once the settings say so' { Test-Typing 'vni' }
Test-Step 'switches Vietnamese and English' {
    $code = Invoke-App "$app/LynkKey.exe" '--switch'
    Write-Host "Ended with $code"
    $code -eq 0
}
# An AI service that knows one key, and by the question which of its answers is wanted.
$service = Start-Job {
    $server = [Net.HttpListener]::new()
    $server.Prefixes.Add('http://localhost:48213/')
    $server.Start()
    while ($true) {
        $call = $server.GetContext()
        $isAllowed = $call.Request.Headers['Authorization'] -eq 'Bearer right-key'
        $call.Response.StatusCode = if ($isAllowed) { 200 } else { 401 }
        $asked = [IO.StreamReader]::new($call.Request.InputStream, [Text.Encoding]::UTF8).ReadToEnd()
        # What was read in a picture; the test looks for it.
        $isPicture = $asked -match 'ferry'
        if ($isPicture) { [IO.File]::AppendAllText("$using:out/asked.txt", "$asked`n") }
        $said = if ($isPicture) { '{\"kind\":\"text\",\"translation\":\"T\u00e0u r\u1eddi b\u1ebfn\"}' }
            elseif ($asked -cmatch 'SENTENCE: (?<sentence>[^"\\]+)') { "$($Matches.sentence) t\u1edbi mai" }
            elseif ($asked -notmatch 'Give 3 versions') { 'T\u00f4i xem t\u1ec7p r\u1ed3i' }
            elseif ($asked -match 'Mai 8 gio gap nhau nhe') { '- Mai em ngh\u1ec9 nha ch\u1ecb\n- Mai em ngh\u1ec9 \u1ea1' }
            else { '- Lynk Key sent no conversation' }
        $answer = if ($call.Request.Url.AbsolutePath -like '*/models') { '{"data":[{"id":"gpt-check"}]}' }
            else { '{"choices":[{"message":{"role":"assistant","content":"' + $said + '"}}]}' }
        $bytes = [Text.Encoding]::UTF8.GetBytes($answer)
        $call.Response.OutputStream.Write($bytes, 0, $bytes.Length)
        $call.Response.Close()
    }
}
Start-Sleep 3
$address = 'http://localhost:48213/v1'
Test-Step 'refuses a wrong key of an AI service' { (Invoke-App "$app/LynkKey.exe" '--connect', $address, 'wrong') -eq 1 }
Test-Step 'connects an AI service' { (Invoke-App "$app/LynkKey.exe" '--connect', $address, 'right-key') -eq 0 }
Start-Process "$app/LynkKey.exe" -ArgumentList '--background'
Start-Sleep 4
Test-Step 'rewrites the text selected in Notepad' { Test-Typing 'help' }
Test-Step 'underlines a wrong word in Notepad and corrects it' { Test-Typing 'mistakes' }
# Pictures: Windows reads them only with a language that has text recognition.
$ocr = @(Get-ChildItem "$env:windir/OCR" -Directory -ErrorAction Ignore).Name
if (-not $ocr) {
    Write-Host 'This Windows has no text recognition; adding the one of English'
    try { Add-WindowsCapability -Online -Name 'Language.OCR~~~en-US~0.0.1.0' | Out-Host } catch { Write-Host $_ }
}
Add-Type -AssemblyName System.Drawing
$picture = "$out/picture to read.png"
$bitmap = [Drawing.Bitmap]::new(520, 130)
$drawing = [Drawing.Graphics]::FromImage($bitmap)
$drawing.Clear([Drawing.Color]::White)
$drawing.DrawString("The ferry leaves the harbour`nat noon on Friday", [Drawing.Font]::new('Segoe UI', 18), [Drawing.Brushes]::Black, 20, 20)
$drawing.Dispose()
$bitmap.Save($picture, [Drawing.Imaging.ImageFormat]::Png)
$bitmap.Dispose()
$code = Invoke-App "$app/LynkKey.exe" '--picture-text', "`"$picture`""
Write-Host "Reading a picture ended with $code; languages, then text:"
$read = Get-Content "$env:TEMP/picture.txt" -Encoding utf8 -ErrorAction Ignore
$read | Out-Host
# Ends with 2 when Windows has no such language; the panel then says so.
$canRead = $code -ne 2
if (-not $canRead) { Write-Host 'SKIP text in pictures: this Windows cannot read any' }
function Wait-Asked {
    for ($i = 0; $i -lt 40 -and -not (Test-Path "$out/asked.txt"); $i++) { Start-Sleep -Milliseconds 500 }
    Get-Content "$out/asked.txt" -ErrorAction Ignore | Out-Host
    Test-Path "$out/asked.txt"
}
if ($canRead) {
    Test-Step 'reads the text in a picture' {
        $code -eq 0 -and ($read | Select-Object -Skip 1 | Out-String) -match 'The ferry leaves the harbour\s+at noon on Friday'
    }
    Test-Step 'the menu of a picture sends its text to the running app' {
        $menu = 'Registry::HKEY_LOCAL_MACHINE\Software\Classes\SystemFileAssociations\image\shell\LynkKey'
        $command = (Get-ItemProperty "$menu\command").'(default)'
        Write-Host "$((Get-ItemProperty $menu).MUIVerb): $command"
        Remove-Item "$out/asked.txt" -ErrorAction Ignore
        $isOwn = $command -eq "`"$((Resolve-Path $app).Path)\LynkKey.exe`" --picture `"%1`""
        $isOwn -and (Invoke-App "$app/LynkKey.exe" '--picture', "`"$picture`"" 20) -eq 0 -and (Wait-Asked)
    }
}
Remove-Item "$out/asked.txt" -ErrorAction Ignore
Test-Step 'reads an area drawn on the screen' {
    (Test-Typing 'area') -and (-not $canRead -or (Wait-Asked))
}
$kept = "$env:LOCALAPPDATA/Lynk Key/settings.json"
$settings = Get-Content $kept -Raw | ConvertFrom-Json -AsHashtable
$settings.aiApps = @('notepad.exe')
# Only the hints, so that a panel on the screen is one of them.
($settings.checkSpelling, $settings.checkGrammar) = ($false, $false)
[IO.File]::WriteAllText($kept, (ConvertTo-Json $settings -Depth 20))
Test-Step 'suggests the next words in Notepad' { Test-Typing 'hints' }
# A chat app is known by its name.
$chat = Copy-Item "$out/cmake/Release/TypingTest.exe" "$out/zalo.exe" -PassThru
Test-Step 'suggests ways to say a message in a chat, once asked' {
    & $chat.FullName 'chat' | Out-Host
    $LASTEXITCODE -eq 0 -and (Get-Content $kept -Raw | ConvertFrom-Json).aiApps -contains 'zalo.exe'
}
$settings = Get-Content $kept -Raw | ConvertFrom-Json -AsHashtable
($settings.checkSpelling, $settings.checkGrammar) = ($true, $true)
[IO.File]::WriteAllText($kept, (ConvertTo-Json $settings -Depth 20))
Receive-Job $service -ErrorAction Continue | Out-Host
Remove-Job $service -Force
Test-Step 'deletes the settings and the key when asked' {
    $hadKey = (cmdkey.exe /list | Out-String) -match 'LynkKey/ai-service'
    $code = Invoke-App "$app/LynkKey.exe" '--forget'
    $hadKey -and $code -eq 0 -and -not (Test-Path "$env:LOCALAPPDATA/Lynk Key") -and
        -not (Test-Path 'HKCU:\Software\Lynk Key') -and
        (cmdkey.exe /list | Out-String) -notmatch 'LynkKey/ai-service'
}
Test-Step 'pictures of the windows' {
    (Invoke-App "$app/LynkKey.exe" '--capture', "`"$out/pictures`"") -eq 0 -and
        (Get-ChildItem "$out/pictures/*.png").Count -eq 88
}
# An app that has the text service open during the update.
$library = (Get-ItemProperty "$class\InprocServer32").'(default)'
$user = Start-Job { [Runtime.InteropServices.NativeLibrary]::Load($using:library); Start-Sleep 600 }
while (-not (Receive-Job $user -Keep) -and $user.State -eq 'Running') { Start-Sleep 1 }
Test-Step 'updates over a version in use, without a restart' {
    $iscc = "${env:ProgramFiles(x86)}/Inno Setup 6/ISCC.exe"
    & $iscc /Qp /DVersion=999.0.0 "/DStage=$out/stage" "/DOutput=$out/update" "$PSScriptRoot/Installer/LynkKey.iss" | Out-Host
    $code = Invoke-App "$out/update/LynkKey-999.0.0-windows-x64.exe" '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/RESTARTEXITCODE=3010', "/LOG=$out/update.log" 300
    Write-Host "Ended with $code; the old version is still there: $(Test-Path $library)"
    $code -eq 0 -and (Test-Path $library) -and
        (Get-ItemProperty "$class\InprocServer32").'(default)' -like '*999.0.0*'
}
Test-Step 'types with the update' { Test-Typing @() }
Remove-Job $user -Force
Test-Step 'uninstalls' {
    $code = Invoke-App "$app/unins000.exe" '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' 300
    # The uninstaller goes on in a copy of itself.
    for ($i = 0; $i -lt 60 -and (Test-Path "$app/LynkKey.exe"); $i++) { Start-Sleep 1 }
    # What an open app still has loaded goes at the next restart.
    Get-ChildItem $app -Recurse -File -ErrorAction Ignore | ForEach-Object { Write-Host "Left: $($_.FullName)" }
    $code -eq 0 -and -not (Test-Path "$app/LynkKey.exe") -and -not (Test-Path $class)
}
if ($wrong) { Write-Host "Not as expected: $($wrong -join '; ')"; exit 1 }
Write-Host 'All as expected'
