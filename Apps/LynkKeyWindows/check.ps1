# Installs the build of build.ps1, types with it, takes pictures of its windows, and uninstalls it.
# Side effects: installs, takes the screen, deletes the Lynk Key settings of this account, trusts a certificate for localhost until it ends
#
# Usage: Apps/LynkKeyWindows/check.ps1 [-Quick]    (as an administrator, on a PC nobody is typing on)
#   -Quick  only that it installs, types in apps and browsers and shows its windows
# Output: build/windows/pictures. Exit status: 0 all as expected, 1 not.
param([switch]$Quick)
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
    if (-not $passed) {
        $script:wrong += $name
        try { Save-Screen $name } catch { Write-Host $_ }
    }
}
# What was on the screen when a step went wrong.
function Save-Screen([string]$name) {
    Add-Type -AssemblyName System.Drawing, System.Windows.Forms
    $all = [Windows.Forms.SystemInformation]::VirtualScreen
    $screen = [Drawing.Bitmap]::new($all.Width, $all.Height)
    $drawing = [Drawing.Graphics]::FromImage($screen)
    $drawing.CopyFromScreen($all.Location, [Drawing.Point]::Empty, $all.Size)
    New-Item "$out/pictures/wrong" -ItemType Directory -Force | Out-Null
    $screen.Save("$out/pictures/wrong/$name.png", [Drawing.Imaging.ImageFormat]::Png)
    $drawing.Dispose()
    $screen.Dispose()
}
function Invoke-App([string]$file, [string[]]$arguments, [int]$seconds = 120) {
    $process = Start-Process $file -ArgumentList $arguments -PassThru
    $null = $process.Handle
    if (-not $process.WaitForExit($seconds * 1000)) { $process.Kill(); throw "$file did not end" }
    $process.ExitCode
}
function Get-Installed { "$((Get-Item "$app/LynkKey.exe" -ErrorAction Ignore).VersionInfo.ProductVersion)".Split('+')[0] }
function Test-Typing([string[]]$mode) {
    & "$out/cmake/Release/TypingTest.exe" @mode | Out-Host
    $LASTEXITCODE -eq 0
}

# The page of the test of browsers, and a browser that is open while Lynk Key is installed.
$page = '<!doctype html><meta charset=utf-8><title>NAME:</title><style>body{margin:0;background:#fff}#t{position:fixed;left:20px;top:0;right:20px;bottom:0;border:0;outline:0;background:#fff;color:#000;font:60px Arial;padding-top:35vh;box-sizing:border-box;resize:none;overflow:hidden}</style><textarea id=t autofocus spellcheck=false oninput="document.title=''NAME:''+t.value"></textarea>'
$page.Replace('NAME', 'LK') | Set-Content "$env:TEMP/lynkkey-page.html" -Encoding utf8
$page.Replace('NAME', 'LK-before') | Set-Content "$env:TEMP/lynkkey-page-before.html" -Encoding utf8
New-Item "$env:TEMP/lynkkey-firefox" -ItemType Directory -Force | Out-Null
'user_pref("browser.aboutwelcome.enabled", false);', 'user_pref("datareporting.policy.dataSubmissionEnabled", false);',
'user_pref("termsofuse.bypassNotification", true);', 'user_pref("browser.shell.checkDefaultBrowser", false);' |
    Set-Content "$env:TEMP/lynkkey-firefox/user.js" -Encoding utf8
Start-Process "${env:ProgramFiles(x86)}/Microsoft/Edge/Application/msedge.exe" -ArgumentList "--app=`"$env:TEMP/lynkkey-page-before.html`"", '--no-first-run', "--user-data-dir=`"$env:TEMP/lynkkey-edge-before`""
Start-Sleep 5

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
if (-not $Quick) {
    Test-Step 'types Telex' { Test-Typing @() }
    # Windows starts the text service at another moment once a program has used it.
    Test-Step 'types Telex in a second program' { Test-Typing @() }
}
Test-Step 'types in Notepad and Edge' { Test-Typing 'apps' }
Test-Step 'no line under the word typed in a browser' {
    New-Item "$out/pictures" -ItemType Directory -Force | Out-Null
    Push-Location "$out/pictures"
    try { Test-Typing 'browsers' } finally { Pop-Location }
}
if ($Quick) {
    Test-Step 'pictures of the windows' { (Invoke-App "$app/LynkKey.exe" '--capture', "`"$out/pictures`"" 300) -eq 0 }
    if ($wrong) { Write-Host "Not as expected: $($wrong -join '; ')"; exit 1 }
    exit 0
}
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
        [IO.File]::WriteAllText("$using:out/last asked.txt", $asked)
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
$login = 'HKCU:/Software/Microsoft/Windows/CurrentVersion/Run'
function Get-LoginCommand { (Get-ItemProperty $login -ErrorAction Ignore).'Lynk Key' }
Test-Step 'opens at login, until the user turns that off' {
    $installed = Get-LoginCommand
    Write-Host "At login: $installed"
    $isOff = (Invoke-App "$app/LynkKey.exe" '--at-login', 'off') -eq 0 -and -not (Get-LoginCommand)
    $isOn = (Invoke-App "$app/LynkKey.exe" '--at-login', 'on') -eq 0 -and (Get-LoginCommand) -eq $installed
    $installed -like '"*\LynkKey.exe" --background' -and $isOff -and $isOn
}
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
# Only told: the same words in the small letters of Notepad, as the next step reads them.
$bitmap = [Drawing.Bitmap]::new(421, 61, [Drawing.Imaging.PixelFormat]::Format24bppRgb)
$drawing = [Drawing.Graphics]::FromImage($bitmap)
$drawing.Clear([Drawing.Color]::White)
$drawing.DrawString('The ferry leaves the harbour at noon', [Drawing.Font]::new('Consolas', 11), [Drawing.Brushes]::Black, 2, 1)
$drawing.Dispose()
$bitmap.Save("$out/small.bmp", [Drawing.Imaging.ImageFormat]::Bmp)
$bitmap.Dispose()
$code = Invoke-App "$app/LynkKey.exe" '--picture-text', "`"$out/small.bmp`""
Write-Host "Small letters ended with $code; languages, then text:"
Get-Content "$env:TEMP/picture.txt" -Encoding utf8 -ErrorAction Ignore | Out-Host
Remove-Item "$out/asked.txt" -ErrorAction Ignore
Test-Step 'reads an area drawn on the screen' {
    Remove-Item "$out/last asked.txt" -ErrorAction Ignore
    $isDrawn = Test-Typing 'area'
    if ($isDrawn -and (-not $canRead -or (Wait-Asked))) { return $true }
    # What was read instead, if anything, and what it was read from.
    $asked = Get-Content "$out/last asked.txt" -Raw -ErrorAction Ignore
    Write-Host "Last asked: $(if ($asked) { $asked.Substring([Math]::Max(0, $asked.Length - 300)) } else { 'nothing' })"
    Write-Host 'What was over the text:'
    Get-Content 'area.txt' -ErrorAction Ignore | Out-Host
    $false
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
        (Get-ChildItem "$out/pictures/*.png").Count -eq 113
}
# An app that has the text service open during the update.
$library = (Get-ItemProperty "$class\InprocServer32").'(default)'
$user = Start-Job { [Runtime.InteropServices.NativeLibrary]::Load($using:library); Start-Sleep 600 }
while (-not (Receive-Job $user -Keep) -and $user.State -eq 'Running') { Start-Sleep 1 }
Test-Step 'updates over a version in use, without a restart' {
    $iscc = "${env:ProgramFiles(x86)}/Inno Setup 6/ISCC.exe"
    # A later build of the same version, as the next beta is.
    $version = (Get-Installed)
    & $iscc /Qp "/DVersion=$version" /DBuild=99999999 "/DStage=$out/stage" "/DOutput=$out/update" "$PSScriptRoot/Installer/LynkKey.iss" | Out-Host
    $code = Invoke-App "$out/update/LynkKey-$version-windows-x64.exe" '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/RESTARTEXITCODE=3010', "/LOG=$out/update.log" 300
    Write-Host "Ended with $code; the old version is still there: $(Test-Path $library)"
    $code -eq 0 -and (Test-Path $library) -and
        (Get-ItemProperty "$class\InprocServer32").'(default)' -like '*.99999999-*'
}
# Keeps the text service loaded, as every open app does.
function Start-User {
    $library = (Get-ItemProperty "$class\InprocServer32").'(default)'
    $user = Start-Job { [Runtime.InteropServices.NativeLibrary]::Load($using:library); Start-Sleep 900 }
    while (-not (Receive-Job $user -Keep) -and $user.State -eq 'Running') { Start-Sleep 1 }
    $user
}
$users = @()
Test-Step 'installs the same build again while it is in use, without a restart' {
    $script:users += Start-User
    $code = Invoke-App "$out/update/LynkKey-$(Get-Installed)-windows-x64.exe" '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/RESTARTEXITCODE=3010', "/LOG=$out/again.log" 300
    Write-Host "Ended with $code"
    $code -eq 0 -and (Test-Path (Get-ItemProperty "$class\InprocServer32").'(default)')
}
Test-Step 'installs right after it was uninstalled while in use, without a restart' {
    $script:users += Start-User
    $setup = "$out/update/LynkKey-$(Get-Installed)-windows-x64.exe"
    $gone = Invoke-App "$app/unins000.exe" '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' 300
    for ($i = 0; $i -lt 60 -and (Test-Path "$app/LynkKey.exe"); $i++) { Start-Sleep 1 }
    Start-Sleep 3
    $code = Invoke-App $setup '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/RESTARTEXITCODE=3010', "/LOG=$out/after.log" 300
    Write-Host "Ended with $gone and $code"
    $code -eq 0 -and (Test-Path "$app/LynkKey.exe") -and (Test-Path (Get-ItemProperty "$class\InprocServer32").'(default)') -and
        (Test-Path "$env:PUBLIC/Desktop/Lynk Key.lnk") -and (Test-Path "$env:ProgramData/Microsoft/Windows/Start Menu/Programs/Lynk Key.lnk") -and
        (Invoke-App "$app/LynkKey.exe" '--turn-on') -eq 0
}
Test-Step 'types with the update' { Test-Typing @() }
Remove-Job $user, $users[0], $users[1] -Force

# Updates (D7): the app and installer as they are released, but with a feed on this PC and a key made
# here, which nothing but these two builds knows.
$feed = 'https://localhost:48443/windows-appcast.xml'
$site = "$out/updates/site"
Add-Type -Path "$out/stage/App/BouncyCastle.Cryptography.dll"
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
$secret = [Security.Cryptography.RandomNumberGenerator]::GetBytes(32)
$public = [byte[]]::new(32)
[Org.BouncyCastle.Math.EC.Rfc8032.Ed25519]::GeneratePublicKey($secret, 0, $public, 0)

function New-Release([string]$version, [int]$build) {
    $folder = "$out/updates/$build"
    if (Test-Path $folder) { Remove-Item $folder -Recurse -Force }
    Copy-Item "$out/stage" $folder -Recurse
    dotnet publish "$PSScriptRoot/App/LynkKey.csproj" -c Release -o "$folder/App" "-p:Version=$version" "-p:LynkKeyBuildNumber=$build" "-p:LynkKeyUpdateFeed=$feed" "-p:LynkKeyUpdateKey=$([Convert]::ToBase64String($public))" | Out-Host
    if ($LASTEXITCODE -ne 0) { throw 'dotnet publish failed' }
    $iscc = "${env:ProgramFiles(x86)}/Inno Setup 6/ISCC.exe"
    & $iscc /Qp "/DVersion=$version" "/DBuild=$build" "/DStage=$folder" "/DOutput=$out/updates" "$PSScriptRoot/Installer/LynkKey.iss" | Out-Host
    if ($LASTEXITCODE -ne 0) { throw 'ISCC failed' }
}
# The part of a window of Lynk Key with this name in its XAML; null when it does not come.
function Find-Part([string]$name, [int]$seconds = 20) {
    $automation = [Windows.Automation.AutomationElement]
    $byName = [Windows.Automation.PropertyCondition]::new($automation::AutomationIdProperty, $name)
    for ($end = (Get-Date).AddSeconds($seconds); (Get-Date) -lt $end; Start-Sleep -Milliseconds 300) {
        foreach ($process in Get-Process LynkKey -ErrorAction Ignore) {
            $own = [Windows.Automation.PropertyCondition]::new($automation::ProcessIdProperty, $process.Id)
            foreach ($window in $automation::RootElement.FindAll('Children', $own)) {
                $part = $window.FindFirst('Descendants', $byName)
                if ($part) { return $part }
            }
        }
    }
}
function Push-Part([string]$name) {
    $part = Find-Part $name
    if (-not $part) { throw "No button $name" }
    $part.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke()
}
function Get-Words([string]$name) { (Find-Part $name 5).Current.Name }
function Wait-Words([string]$name, [string]$words, [int]$seconds) {
    for ($end = (Get-Date).AddSeconds($seconds); (Get-Date) -lt $end; Start-Sleep 1) {
        if ((Get-Words $name) -like $words) { return $true }
    }
    Write-Host "$name says '$(Get-Words $name)', not '$words'"
    $false
}
# Empty while the installer replaces the file.

$names = [Security.Cryptography.X509Certificates.SubjectAlternativeNameBuilder]::new()
$names.AddDnsName('localhost')
$request = [Security.Cryptography.X509Certificates.CertificateRequest]::new(
    'CN=localhost', [Security.Cryptography.RSA]::Create(2048),
    [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1)
$request.CertificateExtensions.Add($names.Build())
$certificate = $request.CreateSelfSigned((Get-Date).AddDays(-1), (Get-Date).AddDays(1))
$trusted = [Security.Cryptography.X509Certificates.X509Store]::new('Root', 'LocalMachine')
$server = $null
try {
    Test-Step 'makes two releases' {
        New-Item $site -ItemType Directory -Force | Out-Null
        New-Release 1000.0.1 1
        New-Release 1000.0.2 2
        $setup = "$out/updates/LynkKey-1000.0.2-windows-x64.exe"
        $bytes = [IO.File]::ReadAllBytes($setup)
        $signature = [byte[]]::new(64)
        [Org.BouncyCastle.Math.EC.Rfc8032.Ed25519]::Sign($secret, 0, $bytes, 0, $bytes.Length, $signature, 0)
        @"
<?xml version="1.0" encoding="utf-8"?>
<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" version="2.0"><channel><item>
<sparkle:channel>beta</sparkle:channel><sparkle:version>2</sparkle:version><sparkle:shortVersionString>1000.0.2</sparkle:shortVersionString>
<description><![CDATA[<h3>What's new</h3><ul><li>Nothing</li></ul>]]></description>
<enclosure url="https://localhost:48443/setup.exe" length="$($bytes.Length)" sparkle:os="windows" sparkle:edSignature="$([Convert]::ToBase64String($signature))"/>
</item></channel></rss>
"@ | Set-Content "$site/windows-appcast.xml"
        # One bit is wrong at first.
        $bytes[$bytes.Length - 1] = $bytes[$bytes.Length - 1] -bxor 1
        [IO.File]::WriteAllBytes("$site/setup.exe", $bytes)
        $found = (Get-Item $setup).VersionInfo
        Write-Host "The installer says it is '$($found.ProductName)' '$($found.ProductVersion)'"
        $found.ProductVersion.Trim() -eq '1000.0.2.2'
    }
    $trusted.Open('ReadWrite')
    $trusted.Add([Security.Cryptography.X509Certificates.X509Certificate2]::new($certificate.Export('Cert')))
    $server = Start-Job -ArgumentList $certificate.Export('Pfx', 'localhost'), $site {
        param([byte[]]$pfx, [string]$site)
        $own = [Security.Cryptography.X509Certificates.X509Certificate2]::new($pfx, 'localhost')
        $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 48443)
        $listener.Start()
        while ($true) {
            $client = $listener.AcceptTcpClient()
            try {
                $stream = [Net.Security.SslStream]::new($client.GetStream())
                $stream.AuthenticateAsServer($own)
                $reader = [IO.StreamReader]::new($stream)
                $call = $reader.ReadLine()
                while ($reader.ReadLine()) { }
                $file = Join-Path $site ($call.Split(' ')[1].TrimStart('/'))
                $body = [IO.File]::ReadAllBytes($file)
                $head = [Text.Encoding]::ASCII.GetBytes("HTTP/1.1 200 OK`r`nContent-Length: $($body.Length)`r`nConnection: close`r`n`r`n")
                $stream.Write($head, 0, $head.Length)
                $stream.Write($body, 0, $body.Length)
                $stream.Flush()
                "$call $($body.Length)"
            }
            catch { "$call $_" }
            finally { $client.Dispose() }
        }
    }
    Start-Sleep 3
    Get-Process LynkKey -ErrorAction Ignore | Stop-Process -Force
    Remove-Item 'HKCU:\Software\Lynk Key\Updates' -Recurse -ErrorAction Ignore
    Test-Step 'refuses an update that was changed on the way' {
        $code = Invoke-App "$out/updates/LynkKey-1000.0.1-windows-x64.exe" '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' 300
        Write-Host "Installed $(Get-Installed), ended with $code"
        # Opening Lynk Key looks for an update.
        Start-Process "$app/LynkKey.exe"
        if (-not (Wait-Words 'Heading' 'A new version of Lynk Key is out' 40)) { return $false }
        Write-Host (Get-Words 'Detail')
        Push-Part 'Act'
        (Wait-Words 'Detail' 'The downloaded file is not the one Lynk released*' 60) -and (Get-Installed) -eq '1000.0.1' -and
            -not (Get-ChildItem "$env:LOCALAPPDATA/Lynk Key/Update" -File -ErrorAction Ignore)
    }
    Test-Step 'updates itself and opens again' {
        Copy-Item "$out/updates/LynkKey-1000.0.2-windows-x64.exe" "$site/setup.exe" -Force
        $before = (Get-Process LynkKey).Id
        Push-Part 'Act'
        for ($wait = 0; $wait -lt 180; $wait++) {
            $now = Get-Process LynkKey -ErrorAction Ignore
            if ((Get-Installed) -eq '1000.0.2' -and $now -and $now.Id -notcontains $before) { break }
            Start-Sleep 1
        }
        Write-Host "After $wait s: installed $(Get-Installed); running $($now.Id), before $before"
        $wait -lt 180
    }
    Test-Step 'has nothing newer then' {
        (Find-Part 'Tabs').FindFirst('Children', [Windows.Automation.PropertyCondition]::new(
            [Windows.Automation.AutomationElement]::NameProperty, 'Advanced')).GetCurrentPattern(
            [Windows.Automation.SelectionItemPattern]::Pattern).Select()
        Push-Part 'CheckUpdates'
        Wait-Words 'Heading' 'You have the newest version' 40
    }
    Test-Step 'fills in a problem report' {
        Push-Part 'ReportProblem'
        $isRight = Wait-Words 'Included' 'Included: Windows*Lynk Key 1000.0.2*Telex*Lynk is in the keyboard list*' 40
        Write-Host (Get-Words 'Included')
        $isRight
    }
}
catch { Write-Host $_; $wrong += 'updates' }
finally {
    if ($server) {
        Receive-Job $server -ErrorAction Continue | Out-Host
        Remove-Job $server -Force
    }
    $trusted.Open('ReadWrite')
    $trusted.Certificates | Where-Object Thumbprint -eq $certificate.Thumbprint | ForEach-Object { $trusted.Remove($_) }
    $trusted.Close()
}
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
