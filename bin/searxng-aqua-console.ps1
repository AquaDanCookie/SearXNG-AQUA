# SearXNG AQUA: run the server in this console window.
# The server is tied to the window: closing the window stops it.

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Get-Override([string]$Name, [string]$Default) {
    $value = [Environment]::GetEnvironmentVariable($Name)
    if ($value) { return $value }
    return $Default
}

$Root = Split-Path -Parent $PSScriptRoot
$App = Get-Override 'SEARXNG_AQUA_APP' (Join-Path $Root 'app')
$Url = Get-Override 'SEARXNG_AQUA_URL' 'http://localhost:8855/'
$Settings = Get-Override 'SEARXNG_AQUA_SETTINGS' (Join-Path $App 'searx\settings.yml')
$Placeholder = 'CHANGE_ME_BEFORE_STARTING'

# Windows retries a refused ::1 connection for about two seconds, so probe IPv4.
$ProbeUri = New-Object UriBuilder $Url
if ($ProbeUri.Host -eq 'localhost') { $ProbeUri.Host = '127.0.0.1' }
$ProbeUri = $ProbeUri.Uri

# Returns the page text, or $null when nothing speaks HTTP there.
function Get-Page {
    $request = [Net.WebRequest]::Create($ProbeUri)
    $request.Proxy = $null
    $request.Timeout = 5000
    $request.ReadWriteTimeout = 5000
    $response = $null
    try {
        $response = $request.GetResponse()
    } catch {
        $inner = $_.Exception.GetBaseException()
        if ($inner -is [Net.WebException]) { $response = $inner.Response }
        if ($null -eq $response) { return $null }
    }
    try {
        $reader = New-Object IO.StreamReader $response.GetResponseStream()
        return $reader.ReadToEnd()
    } catch {
        return $null
    } finally {
        $response.Close()
    }
}

function Test-PortInUse {
    $client = New-Object Net.Sockets.TcpClient
    try {
        $client.Connect($ProbeUri.Host, $ProbeUri.Port)
        return $true
    } catch {
        return $false
    } finally {
        $client.Close()
    }
}

function Get-PortOwner {
    try {
        $connection = Get-NetTCPConnection -State Listen -LocalPort $ProbeUri.Port | Select-Object -First 1
        $process = Get-Process -Id $connection.OwningProcess
        return " by $($process.ProcessName) (process $($process.Id))"
    } catch {
        return ''
    }
}

function Open-Browser {
    try {
        Start-Process $Url
    } catch {
        Write-Host "Could not open a browser. Open $Url yourself."
    }
}

# Reads the version from Python itself: the Microsoft Store stub is also called python.exe.
function Get-PythonVersion([string]$Command, [string[]]$Arguments) {
    $ErrorActionPreference = 'Continue'
    try {
        $text = & $Command @Arguments -c "import sys; print('%d.%d' % sys.version_info[:2])" 2>$null
        if ($LASTEXITCODE -eq 0 -and "$text" -match '^\d+\.\d+$') { return [Version]"$text" }
    } catch {
        return $null
    }
    return $null
}

function New-Venv([string]$Path) {
    # Without this, the Python install manager may download a runtime unasked.
    $env:PYTHON_MANAGER_AUTOMATIC_INSTALL = 'false'
    $found = @()
    foreach ($candidate in @(@('py', '-3'), @('python'), @('python3'))) {
        $command = $candidate[0]
        $arguments = @($candidate | Select-Object -Skip 1)
        if (-not (Get-Command $command -CommandType Application -ErrorAction SilentlyContinue)) { continue }
        $version = Get-PythonVersion $command $arguments
        if ($null -eq $version) { continue }
        if ($version -ge [Version]'3.11') {
            Write-Host "Creating app\venv with Python $version."
            & $command @arguments -m venv $Path | Out-Host
            if ($LASTEXITCODE -ne 0) { throw 'Could not create the Python environment. See the messages above.' }
            return
        }
        $found += "$version"
    }
    $message = 'SearXNG AQUA needs Python 3.11 or newer.'
    if ($found) { $message += " Found only: $($found -join ', ')." } else { $message += ' No Python was found.' }
    throw "$message`nInstall it from https://www.python.org/downloads/windows/, or use the release zip, which includes Python."
}

function Get-FileSha256([string]$Path) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        return [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes($Path))) -replace '-', ''
    } finally {
        $sha.Dispose()
    }
}

function Get-ServerPython {
    $override = Get-Override 'SEARXNG_AQUA_PYTHON' ''
    if ($override) {
        if (-not (Test-Path -LiteralPath $override)) { throw "SEARXNG_AQUA_PYTHON does not exist: $override" }
        return $override
    }

    $bundled = Join-Path $Root 'python\python.exe'
    if (Test-Path -LiteralPath $bundled) { return $bundled }

    $venv = Join-Path $App 'venv'
    $python = Join-Path $venv 'Scripts\python.exe'
    if (-not (Test-Path -LiteralPath $python)) { New-Venv $venv }

    # The stamp is written last, so an interrupted install is repeated.
    $requirements = Join-Path $App 'requirements.txt'
    $stamp = Join-Path $venv 'requirements.sha256'
    $wanted = Get-FileSha256 $requirements
    $installed = ''
    if (Test-Path -LiteralPath $stamp) { $installed = [IO.File]::ReadAllText($stamp) }
    if ($installed -ne $wanted) {
        Write-Host 'Installing the Python packages. This needs an internet connection.'
        & $python -m pip install --disable-pip-version-check -r $requirements | Out-Host
        if ($LASTEXITCODE -ne 0) { throw 'Could not install the Python packages. See the messages above.' }
        [IO.File]::WriteAllText($stamp, $wanted)
    }
    return $python
}

function New-SecretKey {
    $bytes = New-Object byte[] 32
    $random = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $random.GetBytes($bytes) } finally { $random.Dispose() }
    return ([BitConverter]::ToString($bytes) -replace '-', '').ToLowerInvariant()
}

# Creates settings.yml from the example, or fills in a key that was never set.
function Initialize-Settings {
    $source = $Settings
    if (-not (Test-Path -LiteralPath $Settings)) { $source = Join-Path $App 'searx\settings.example.yml' }
    $text = [IO.File]::ReadAllText($source)
    if (-not $text.Contains($Placeholder)) {
        if ($source -eq $Settings) { return }
        throw "No secret_key placeholder in $source"
    }

    $temporary = "$Settings.new"
    [IO.File]::WriteAllText($temporary, '')
    $user = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    & "$env:SystemRoot\System32\icacls.exe" $temporary /inheritance:r /grant:r "*${user}:F" '*S-1-5-18:F' /q | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'Warning: this drive does not support file permissions, so other users of this PC can read settings.yml.'
    }
    [IO.File]::WriteAllText($temporary, $text.Replace($Placeholder, (New-SecretKey)))
    Move-Item -LiteralPath $temporary -Destination $Settings -Force
    Write-Host "Wrote a new secret key to $Settings"
}

function Start-Server([string]$Python) {
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = $Python
    $info.Arguments = '-X utf8 -u -m searx.webapp'
    $info.WorkingDirectory = $App
    $info.UseShellExecute = $false
    $info.EnvironmentVariables['SEARXNG_SETTINGS_PATH'] = $Settings
    return [Diagnostics.Process]::Start($info)
}

$server = $null
$mutex = $null
$exitCode = 0
try {
    try { $Host.UI.RawUI.WindowTitle = 'SearXNG AQUA' } catch { Write-Verbose 'No window title here.' }

    # Python's HTTP server can share a port on Windows, so allow one launcher per port.
    $mutex = New-Object Threading.Mutex $false, "SearXNG-AQUA-$($ProbeUri.Port)"
    try { $first = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $first = $true }

    if (Test-PortInUse) {
        $page = Get-Page
        if ($page -and $page.Contains('name="generator" content="searxng/')) {
            Write-Host "SearXNG AQUA is already running. Opening $Url"
            Open-Browser
            Start-Sleep -Seconds 2
            exit 0
        }
        throw "Port $($ProbeUri.Port) is already in use$(Get-PortOwner). Close that program and start SearXNG AQUA again."
    }
    if (-not $first) {
        Write-Host 'SearXNG AQUA is already starting in another window.'
        Start-Sleep -Seconds 3
        exit 0
    }

    if (-not (Test-Path -LiteralPath (Join-Path $App 'searx\webapp.py'))) { throw "The app folder is missing: $App" }
    $python = Get-ServerPython
    Initialize-Settings

    Write-Host 'SearXNG AQUA: starting. The log below is live.'
    Write-Host 'Close this window to stop the server.'
    Write-Host ''

    $server = Start-Server $python
    $deadline = [DateTime]::UtcNow.AddSeconds(120)
    $waiting = $true
    while (-not $server.WaitForExit(500)) {
        if (-not $waiting) { continue }
        if ((Test-PortInUse) -and $null -ne (Get-Page)) {
            $waiting = $false
            Open-Browser
        } elseif ([DateTime]::UtcNow -gt $deadline) {
            $waiting = $false
            Write-Host "Server did not come up within 120s. Open $Url manually."
        }
    }
    $exitCode = $server.ExitCode
    if ($exitCode -ne 0) { throw "The server stopped with code $exitCode. See the log above." }
} catch {
    Write-Host ''
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = 1
} finally {
    if ($null -ne $server -and -not $server.HasExited) { $server.Kill() }
    if ($null -ne $mutex) { $mutex.Dispose() }
}
exit $exitCode
