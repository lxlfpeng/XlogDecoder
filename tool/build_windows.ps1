# Requires Visual Studio with Desktop development with C++ and Inno Setup 6.3+.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$stage = $null
Push-Location (Join-Path $PSScriptRoot '..')
try {
    $version = dart tool/version.dart
    if ($LASTEXITCODE) { throw 'Invalid pubspec version' }
    $name = $version.Split('+')[0]
    $fileVersion = $version.Replace('+', '.')
    $base = "XlogDecoder-$name-windows-x64"
    $programFiles = [Environment]::GetFolderPath('ProgramFilesX86')
    $iscc = Get-Command ISCC.exe -ErrorAction SilentlyContinue
    $compiler = if ($iscc) { $iscc.Source } else { "$programFiles\Inno Setup 6\ISCC.exe" }
    if (!(Test-Path $compiler)) { throw 'Install Inno Setup 6.3+ or add ISCC.exe to PATH' }

    flutter build windows --release
    if ($LASTEXITCODE) { throw 'Flutter Windows build failed' }
    $release = 'build\windows\runner\Release'
    if (Test-Path 'build\windows\x64\runner\Release\XlogDecoder.exe') {
        $release = 'build\windows\x64\runner\Release'
    }
    if ((Get-Item "$release\XlogDecoder.exe").VersionInfo.ProductVersion -ne $version) {
        throw 'Windows ProductVersion differs from pubspec.yaml'
    }
    $output = (New-Item -ItemType Directory -Force release_app).FullName
    $stage = (New-Item -ItemType Directory "build\package-$([guid]::NewGuid())").FullName
    Copy-Item "$release\*" $stage -Recurse -Exclude '*.pdb','*.exp','*.lib'

    # Bundle the app-local x64 C++ runtime for machines without Visual Studio.
    $vswhere = "$programFiles\Microsoft Visual Studio\Installer\vswhere.exe"
    $vs = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if (!$vs) { throw 'Missing Visual Studio C++ tools' }
    $crt = Get-ChildItem "$vs\VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT" -Directory |
        Sort-Object { [version]$_.Parent.Parent.Name } -Descending | Select-Object -First 1
    if (!$crt) { throw 'Missing x64 VC++ redistributable files' }
    Copy-Item "$($crt.FullName)\*.dll" $stage -Force
    foreach ($file in @('XlogDecoder.exe','xlog-decoder.exe','flutter_windows.dll',
        'vcruntime140.dll','msvcp140.dll','data\app.so','data\icudtl.dat',
        'data\flutter_assets\assets\images\app_icon.png')) {
        if (!(Test-Path "$stage\$file" -PathType Leaf)) { throw "Missing $file" }
    }

    & $compiler "/DAppVersion=$name" "/DFileVersion=$fileVersion" "/DSourceDirPath=$stage" "/O$output" 'windows\packaging\XlogDecoder.iss'
    if ($LASTEXITCODE) { throw 'Inno Setup build failed' }
    Compress-Archive -Path "$stage\*" -DestinationPath "$output\$base.zip" -Force
    foreach ($file in @("$base-setup.exe", "$base.zip")) {
        $hash = (Get-FileHash "$output\$file" -Algorithm SHA256).Hash.ToLowerInvariant()
        Set-Content -LiteralPath "$output\$file.sha256" -Value "$hash  $file" -Encoding ascii
    }
} finally {
    if ($stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
    Pop-Location
}
