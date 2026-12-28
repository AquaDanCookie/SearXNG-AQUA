# Add or remove the per-user Start menu shortcut for SearXNG AQUA.
param([switch]$Uninstall)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
$Launcher = Join-Path $Root 'SearXNG-AQUA.cmd'
$Icon = Join-Path $PSScriptRoot 'searxng-aqua.ico'
$Shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'SearXNG AQUA.lnk'

try {
    if ($Uninstall) {
        if (Test-Path -LiteralPath $Shortcut) {
            Remove-Item -LiteralPath $Shortcut
            Write-Host 'Removed the SearXNG AQUA Start menu shortcut.'
        } else {
            Write-Host 'There is no SearXNG AQUA Start menu shortcut to remove.'
        }
        Write-Host 'The program and your settings are still in:'
        Write-Host "  $Root"
        Write-Host 'Delete that folder to remove them too.'
        exit 0
    }

    foreach ($file in $Launcher, $Icon) {
        if (-not (Test-Path -LiteralPath $file)) { throw "Missing file: $file" }
    }

    $shell = New-Object -ComObject WScript.Shell
    $link = $shell.CreateShortcut($Shortcut)
    $link.TargetPath = $Launcher
    $link.WorkingDirectory = $Root
    $link.IconLocation = "$Icon,0"
    $link.Description = 'Run your local SearXNG AQUA metasearch instance'
    $link.Save()

    # WScript.Shell drops characters outside the system code page without an error.
    if ($shell.CreateShortcut($Shortcut).TargetPath -ne $Launcher) {
        Remove-Item -LiteralPath $Shortcut
        throw "Windows cannot store this folder name in a shortcut. Move SearXNG AQUA to a folder with a plain name and try again: $Root"
    }

    Write-Host 'Added SearXNG AQUA to the Start menu.'
    Write-Host 'If you move this folder, run install-windows.cmd again.'
    exit 0
} catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
