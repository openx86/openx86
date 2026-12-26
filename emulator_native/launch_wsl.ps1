#!/usr/bin/env pwsh
# OpenX86 Emulator Native - PowerShell launcher (Windows -> WSLg native Qt GUI).
param(
    [string] $Distro = $env:WSL_DISTRO,
    [string] $Recording = "",
    [ValidateSet("dark", "light")]
    [string] $Theme = "",
    [switch] $Install,
    [switch] $NoInstall,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $ExtraArgs
)

$ErrorActionPreference = "Stop"
$Repo = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path

if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    Write-Error "WSL is not installed. Install WSL2 with Ubuntu and WSLg (Windows 11)."
    exit 1
}

$wslRoot = (& wsl.exe -e wslpath -a -u "$Repo" 2>$null) | Where-Object { $_ -and -not $_.Contains("failed") } | Select-Object -First 1
if (-not $wslRoot) {
    Write-Error "Cannot map '$Repo' to a WSL path."
    exit 1
}

$launchArgs = @()
if ($Install) { $launchArgs += "--install" }
if ($NoInstall) { $launchArgs += "--no-install" }
if ($Recording) { $launchArgs += @("--recording", $Recording) }
if ($Theme) { $launchArgs += @("--theme", $Theme) }
if ($ExtraArgs) { $launchArgs += $ExtraArgs }

$script = "cd '$wslRoot' && exec ./emulator_native/launch.sh $($launchArgs -join ' ')"
Write-Host "[emulator_native] Launching native GUI in WSL: $wslRoot"
if ($Distro) {
    & wsl.exe -d $Distro -e bash -lc $script
} else {
    & wsl.exe -e bash -lc $script
}
exit $LASTEXITCODE
