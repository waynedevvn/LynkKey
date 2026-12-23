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
$env:LYNKKEY_TRIAL = '1'; Test-Step 'trial 1' { Test-Typing @() }
$env:LYNKKEY_TRIAL = '2'; Test-Step 'trial 2' { Test-Typing @() }
Test-Step 'types in Notepad and Edge' { Test-Typing 'apps' }
reg.exe add 'HKCU\Software\Lynk Key' /v TypingOptions /t REG_DWORD /d 0x80000099 /f | Out-Null
Test-Step 'types VNI once the settings say so' { Test-Typing 'vni' }
reg.exe delete 'HKCU\Software\Lynk Key' /f | Out-Null
Test-Step 'pictures of the windows' {
    (Invoke-App "$app/LynkKey.exe" '--capture', "`"$out/pictures`"") -eq 0 -and
        (Get-ChildItem "$out/pictures/*.png").Count -eq 8
}
Test-Step 'uninstalls' {
    $code = Invoke-App "$app/unins000.exe" '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' 300
    # The uninstaller goes on in a copy of itself.
    for ($i = 0; $i -lt 60 -and (Test-Path "$app/LynkKey.exe"); $i++) { Start-Sleep 1 }
    $code -eq 0 -and -not (Test-Path "$app/LynkKey.exe") -and -not (Test-Path $class)
}
if ($wrong) { Write-Host "Not as expected: $($wrong -join '; ')"; exit 1 }
Write-Host 'All as expected'
