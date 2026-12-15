#requires -Version 7.0
[CmdletBinding(DefaultParameterSetName='Build')]
param(
    [Parameter(Mandatory, ParameterSetName='Check')][switch]$Check,
    [Parameter(ParameterSetName='Build')][string]$GameDataDir=$env:STS2_DATA_DIR,
    [Parameter(ParameterSetName='Build')][string]$ContentDir,
    [Parameter(ParameterSetName='Build')][switch]$VerifyRelease
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Find-DotNet9 {
    $paths = @(
        (Join-Path $HOME '.dotnet/dotnet.exe')
        (Join-Path $HOME '.dotnet/dotnet')
        (Get-Command dotnet -CommandType Application -All -ErrorAction SilentlyContinue | ForEach-Object Source)
    ) | Select-Object -Unique
    foreach ($path in $paths) {
        if ($path -and (Test-Path -LiteralPath $path -PathType Leaf)) {
            if (& $path --list-sdks | Where-Object { $_ -match '^9\.0\.\d+ ' }) { return $path }
        }
    }
    throw 'Install the .NET 9 SDK, then retry. The runtime alone is insufficient.'
}

function Invoke-DotNet9 {
    & $dot @args
    if ($LASTEXITCODE -ne 0) { throw "dotnet exited with code $LASTEXITCODE." }
}

function Get-DirectoryPath([string]$Path) {
    if (!(Test-Path -LiteralPath $Path -PathType Container)) { throw "Directory not found: $Path" }
    return (Get-Item -LiteralPath $Path).FullName
}

# Resolve caller-relative paths before switching to the repository.
if (!$Check) {
    if (!$GameDataDir) { throw 'Pass -GameDataDir or set STS2_DATA_DIR. For a standalone check, run ./build.ps1 -Check.' }
    $GameDataDir = Get-DirectoryPath $GameDataDir
    foreach ($name in 'sts2.dll','GodotSharp.dll','0Harmony.dll') {
        if (!(Test-Path -LiteralPath (Join-Path $GameDataDir $name) -PathType Leaf)) {
            throw "Missing $name. Point -GameDataDir at data_sts2_windows_x86_64."
        }
    }
    if ($VerifyRelease -and !$ContentDir) { throw '-VerifyRelease requires -ContentDir.' }
    if ($ContentDir) {
        $ContentDir = Get-DirectoryPath $ContentDir
        if (!(Test-Path -LiteralPath "$ContentDir/HiroIronclad/HiroIronclad.pck")) {
            throw 'Point -ContentDir at the Workshop folder containing HiroIronclad and HiroCards.'
        }
    }
}

Push-Location -LiteralPath $PSScriptRoot
try {
    $dot = Find-DotNet9
    $helper = 'tools/Hiro.Build/bin/Release/net9.0/Hiro.Build.dll'
    Invoke-DotNet9 build tools/Hiro.Build/Hiro.Build.csproj -c Release --nologo '-v:q'
    if ($Check) {
        Invoke-DotNet9 $helper check
        return
    }

    # Each invocation has private staging and output directories. A failed build
    # never overwrites a successful one or writes to the installed game or mod.
    $run = Join-Path $PSScriptRoot ('artifacts/' + [guid]::NewGuid().ToString('N').Substring(0,12))
    New-Item -ItemType Directory -Path $run | Out-Null
    $portraits = ''
    if ($ContentDir) {
        $target = Join-Path $run 'content'
        Invoke-DotNet9 $helper prepare $run $ContentDir
        $portraits = $run
    } else {
        $target = Join-Path $run 'code'
        Invoke-DotNet9 $helper scripts $target
    }

    foreach ($id in 'HiroIronclad','HiroCards') {
        $project = "src/$id/$id.csproj"
        # Rebuild even when switching between development and embedded portraits.
        Invoke-DotNet9 build $project -c Release '-t:Rebuild' --nologo '-v:q' "-p:GameDataDir=$GameDataDir" "-p:PortraitDir=$portraits"
        [IO.Directory]::CreateDirectory("$target/$id") | Out-Null
        Copy-Item -LiteralPath "src/$id/bin/Release/net9.0/$id.dll" -Destination "$target/$id/$id.dll"
    }
    if ($VerifyRelease) { Invoke-DotNet9 $helper verify $target }
    if (!$ContentDir) { Write-Host 'Code check only. No art, music, Spine data or playable mod is included.' }
    Write-Host "Output: $target"
} finally {
    Pop-Location
}
