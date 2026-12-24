# Builds Lynk Key for Windows (x64) from the shared core, and its installer.
# Side effects: builds, network
#
# Usage: Apps/LynkKeyWindows/build.ps1 [-Version X.Y.Z] [-Build N] [-UpdateKey KEY]
#   -Build      the number updates are compared by; ten times the number of commits when left out.
#   -UpdateKey  the public Ed25519 key of updates, only for a build that is released (D7,
#               docs/internal/Releasing.md): without it the app neither checks for updates nor shows them.
# Needs: Swift, Visual Studio 2022 with C++ and CMake, .NET SDK 10, Inno Setup 6.
# Output, in build/windows: LynkKey-X.Y.Z-windows-x64.exe, stage/ (what it installs), cmake/ (the
# typing test).
param([string]$Version = '', [long]$Build = 0, [string]$UpdateKey = '')
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$root = (Resolve-Path "$here/../..").Path
$out = "$root/build/windows"
$feed = 'https://waynedevvn.github.io/LynkKey/windows-appcast.xml'
$stage = "$out/stage"

function Invoke-Tool {
    $tool, $rest = $args
    & $tool @rest
    if ($LASTEXITCODE -ne 0) { throw "$tool ended with $LASTEXITCODE" }
}

if (-not $Version) {
    # The version of the Mac app, so that both say the same.
    $Version = [regex]::Match((Get-Content "$root/project.yml" -Raw), 'MARKETING_VERSION: (\S+)').Groups[1].Value
}
if (-not $Build) { $Build = 10 * [long](Invoke-Tool git -C $root rev-list --count HEAD) }
$release = @()
if ($UpdateKey) {
    if ((Invoke-Tool git -C $root rev-parse --is-shallow-repository) -eq 'true') { throw 'A released build needs all commits, for its number' }
    if ([Convert]::FromBase64String($UpdateKey).Length -ne 32) { throw 'UpdateKey is not a public Ed25519 key' }
    $release = "-p:LynkKeyUpdateFeed=$feed", "-p:LynkKeyUpdateKey=$UpdateKey"
}
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item "$stage/App", "$stage/Typing" -ItemType Directory -Force | Out-Null

# 1. The shared core
$core = "$root/Packages/LynkKeyWindowsCore"
foreach ($product in 'LynkKeyTyping', 'LynkKeyService') {
    Invoke-Tool swift build --package-path $core -c release --product $product
}
$coreOut = (Invoke-Tool swift build --package-path $core -c release --show-bin-path).Trim()

# 2. The text service
Invoke-Tool cmake -S $here -B "$out/cmake" -A x64
Invoke-Tool cmake --build "$out/cmake" --config Release

# 3. The settings app
Invoke-Tool dotnet publish "$here/App/LynkKey.csproj" -c Release -o "$stage/App" "-p:Version=$Version" "-p:LynkKeyBuildNumber=$Build" @release

# 4. The libraries that the core needs, and theirs: a PC has neither Swift nor the C++ runtime.
$vs = & "${env:ProgramFiles(x86)}/Microsoft Visual Studio/Installer/vswhere.exe" -latest -products * -property installationPath
$dumpbin = (Get-ChildItem "$vs/VC/Tools/MSVC/*/bin/Hostx64/x64/dumpbin.exe" | Select-Object -Last 1).FullName
$swift = Split-Path (Get-Command swiftCore.dll -CommandType Application | Select-Object -First 1).Source
$cpp = (Get-ChildItem "$vs/VC/Redist/MSVC/*/x64/Microsoft.VC*.CRT" -Directory | Select-Object -Last 1).FullName
function Copy-WithLibraries([string]$file, [string]$folder) {
    Copy-Item $file $folder -Force
    foreach ($line in & $dumpbin /nologo /dependents $file) {
        if ($line -notmatch '^\s+(\S+\.dll)$') { continue }
        $name = $Matches[1]
        if (Test-Path "$folder/$name") { continue }
        foreach ($source in $swift, $cpp) {
            if (Test-Path "$source/$name") { Copy-WithLibraries "$source/$name" $folder; break }
        }
    }
}
Copy-WithLibraries "$coreOut/LynkKeyTyping.dll" "$stage/Typing"
Copy-WithLibraries "$coreOut/LynkKeyService.dll" "$stage/App"
Copy-Item "$out/cmake/Release/LynkKeyTextService.dll" "$stage/Typing"
Copy-Item "$root/Apps/LynkKeyRefine/Resources/Viet74K*.txt" "$stage/App"
Copy-Item "$root/LICENSE" "$stage/LICENSE.txt"
Get-ChildItem "$stage/Typing", "$stage/App" -Recurse -File | Sort-Object Length -Descending |
    Format-Table Name, Length | Out-String | Write-Host

# 5. The installer
$iscc = "${env:ProgramFiles(x86)}/Inno Setup 6/ISCC.exe"
Invoke-Tool $iscc /Qp "/DVersion=$Version" "/DBuild=$Build" "/DStage=$stage" "/DOutput=$out" "$here/Installer/LynkKey.iss"
Write-Host "Built $out/LynkKey-$Version-windows-x64.exe, build $Build"
