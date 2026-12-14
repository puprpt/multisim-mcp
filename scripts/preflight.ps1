[CmdletBinding()]
param(
    [string]$RepoRoot,
    [string]$InstallDir,
    [string]$MultisimPath,
    [string]$Python64 = 'python',
    [string]$Python32,
    [switch]$SkipDoctor
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false

$PythonProbe = 'import json,struct,sys; print(json.dumps(dict(path=sys.executable,version=list(sys.version_info[:3]),bits=struct.calcsize(''P'')*8,implementation=sys.implementation.name)))'

function Resolve-Executable {
    param([string]$Command)

    if (-not $Command) {
        return $null
    }
    if (Test-Path -LiteralPath $Command -PathType Leaf) {
        return [IO.Path]::GetFullPath($Command)
    }
    $found = Get-Command $Command -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($found) {
        return $found.Source
    }
    return $null
}

function Invoke-Captured {
    param(
        [string]$Executable,
        [string[]]$Arguments
    )

    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $Executable @Arguments 2>$null
        $code = $LASTEXITCODE
        return [pscustomobject]@{
            ExitCode = [int]$code
            Output = (($output | Out-String).Trim())
            Error = $null
        }
    }
    catch {
        return [pscustomobject]@{
            ExitCode = -1
            Output = ''
            Error = $_.Exception.Message
        }
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }
}

function Get-PythonInfo {
    param(
        [string]$Command,
        [string[]]$Prefix = @()
    )

    $exe = Resolve-Executable $Command
    $result = [ordered]@{
        command = $Command
        executable = $exe
        ok = $false
        path = $null
        bits = $null
        version = $null
        implementation = $null
        reason = $null
    }
    if (-not $exe) {
        $result.reason = 'not_found'
        return [pscustomobject]$result
    }

    $arguments = @($Prefix) + @('-I', '-c', $PythonProbe)
    $probe = Invoke-Captured -Executable $exe -Arguments $arguments
    if ($probe.ExitCode -ne 0 -or -not $probe.Output) {
        $result.reason = 'probe_failed'
        if ($probe.Error) {
            $result.probe_error = $probe.Error
        }
        return [pscustomobject]$result
    }

    try {
        $data = $probe.Output | ConvertFrom-Json
        $result.ok = $true
        $result.path = [string]$data.path
        $result.bits = [int]$data.bits
        $result.version = @($data.version | ForEach-Object { [int]$_ })
        $result.implementation = [string]$data.implementation
    }
    catch {
        $result.reason = 'invalid_probe_json'
        $result.probe_error = $_.Exception.Message
    }
    return [pscustomobject]$result
}

function Test-GatewayPython {
    param([object]$Info)

    if (-not $Info.ok -or -not $Info.version) {
        return $false
    }
    $major = [int]$Info.version[0]
    $minor = [int]$Info.version[1]
    return $Info.bits -eq 64 -and ($major -gt 3 -or ($major -eq 3 -and $minor -ge 11))
}

function Test-BackendPython {
    param([object]$Info)

    if (-not $Info.ok -or -not $Info.version) {
        return $false
    }
    $major = [int]$Info.version[0]
    $minor = [int]$Info.version[1]
    return $Info.bits -eq 32 -and $major -eq 3 -and $minor -eq 12 -and $Info.implementation -eq 'cpython'
}

function Get-InstalledPythonInfo {
    param([string]$Path)

    if (-not $Path -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return [pscustomobject]@{
            ok = $false
            path = $Path
            bits = $null
            version = $null
            implementation = $null
            reason = 'not_found'
        }
    }
    return Get-PythonInfo -Command $Path
}

if (-not $RepoRoot) {
    $RepoRoot = Join-Path (Split-Path -Parent $PSScriptRoot) 'vendor\multisim-mcp'
}
$RepoRoot = [IO.Path]::GetFullPath($RepoRoot)
if (-not $InstallDir) {
    $InstallDir = Join-Path $RepoRoot '.install'
}
$InstallDir = [IO.Path]::GetFullPath($InstallDir)

if (-not $MultisimPath -and ${env:ProgramFiles(x86)}) {
    $MultisimPath = Join-Path ${env:ProgramFiles(x86)} 'National Instruments\Circuit Design Suite 14.3'
}
if ($MultisimPath) {
    $MultisimPath = [IO.Path]::GetFullPath($MultisimPath)
}

$hostIsWindows = [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT
$hostReport = [ordered]@{
    platform = [Environment]::OSVersion.Platform.ToString()
    is_windows = $hostIsWindows
    is_64_bit_os = [Environment]::Is64BitOperatingSystem
    powershell = $PSVersionTable.PSVersion.ToString()
}

$repoExists = Test-Path -LiteralPath $RepoRoot -PathType Container
$installScript = Join-Path $RepoRoot 'install.ps1'
$pyproject = Join-Path $RepoRoot 'pyproject.toml'
$sourceVersion = $null
if (Test-Path -LiteralPath $pyproject -PathType Leaf) {
    $pyprojectText = Get-Content -LiteralPath $pyproject -Raw
    if ($pyprojectText -match '(?m)^version\s*=\s*"([^"]+)"') {
        $sourceVersion = $Matches[1]
    }
}
$repoReport = [ordered]@{
    path = $RepoRoot
    exists = $repoExists
    version = $sourceVersion
    has_installer = Test-Path -LiteralPath $installScript -PathType Leaf
}

$multisimExe = $null
$multisimExists = $false
$multisimVersion = $null
if ($MultisimPath) {
    $multisimExe = Join-Path $MultisimPath 'multisim.exe'
    $multisimExists = Test-Path -LiteralPath $multisimExe -PathType Leaf
    if ($multisimExists) {
        $multisimVersion = (Get-Item -LiteralPath $multisimExe).VersionInfo.FileVersion
    }
}
$multisimReport = [ordered]@{
    path = $MultisimPath
    executable = $multisimExe
    exists = $multisimExists
    file_version = $multisimVersion
    supported_build = ($multisimVersion -eq '14.3.1500.0')
}

$gatewaySource = Get-PythonInfo -Command $Python64
$gatewaySource | Add-Member -NotePropertyName meets_requirements -NotePropertyValue (Test-GatewayPython $gatewaySource)

if ($Python32) {
    $backendSource = Get-PythonInfo -Command $Python32
}
else {
    $backendSource = Get-PythonInfo -Command 'py' -Prefix @('-3.12-32')
}
$backendSource | Add-Member -NotePropertyName meets_requirements -NotePropertyValue (Test-BackendPython $backendSource)

$pythonReport = [ordered]@{
    gateway_source = $gatewaySource
    backend_source_3_12_32 = $backendSource
}

$gatewayPython = Join-Path $InstallDir 'gateway\Scripts\python.exe'
$nativePython = Join-Path $InstallDir 'native\Scripts\python.exe'
$comPython = Join-Path $InstallDir 'com\Scripts\python.exe'
$gatewayExe = Join-Path $InstallDir 'gateway\Scripts\multisim-unified-mcp.exe'
$localConfig = Join-Path $InstallDir 'multisim.local.toml'
$clientConfig = Join-Path $InstallDir 'multisim.client.toml'

$installedGateway = Get-InstalledPythonInfo -Path $gatewayPython
$installedNative = Get-InstalledPythonInfo -Path $nativePython
$installedCom = Get-InstalledPythonInfo -Path $comPython

$installReport = [ordered]@{
    path = $InstallDir
    exists = (Test-Path -LiteralPath $InstallDir -PathType Container)
    local_config = (Test-Path -LiteralPath $localConfig -PathType Leaf)
    client_config = (Test-Path -LiteralPath $clientConfig -PathType Leaf)
    gateway_executable = (Test-Path -LiteralPath $gatewayExe -PathType Leaf)
    gateway_python = $installedGateway
    gateway_python_ok = (Test-GatewayPython $installedGateway)
    native_python = $installedNative
    native_python_ok = (Test-BackendPython $installedNative)
    com_python = $installedCom
    com_python_ok = (Test-BackendPython $installedCom)
}
$installReport.complete = (
    $installReport.exists -and
    $installReport.local_config -and
    $installReport.client_config -and
    $installReport.gateway_executable -and
    $installReport.gateway_python_ok -and
    $installReport.native_python_ok -and
    $installReport.com_python_ok
)

$doctorReport = [ordered]@{
    ran = $false
    ok = $null
    exit_code = $null
    report = $null
}
if (-not $SkipDoctor -and $installReport.gateway_executable -and $installReport.local_config) {
    $doctorReport.ran = $true
    $doctor = Invoke-Captured -Executable $gatewayExe -Arguments @('--config', $localConfig, '--doctor')
    $doctorReport.exit_code = $doctor.ExitCode
    if ($doctor.Output) {
        try {
            $parsedDoctor = $doctor.Output | ConvertFrom-Json
            $doctorReport.report = $parsedDoctor
            $doctorReport.ok = ($doctor.ExitCode -eq 0 -and $parsedDoctor.ok -eq $true)
        }
        catch {
            $doctorReport.ok = $false
            $doctorReport.parse_error = $_.Exception.Message
            $doctorReport.raw_output = $doctor.Output
        }
    }
    else {
        $doctorReport.ok = $false
        if ($doctor.Error) {
            $doctorReport.error = $doctor.Error
        }
    }
}

$sourcePrerequisitesOk = (
    $hostReport.is_windows -and
    $hostReport.is_64_bit_os -and
    $repoReport.exists -and
    $repoReport.has_installer -and
    $multisimReport.supported_build -and
    $gatewaySource.meets_requirements -and
    $backendSource.meets_requirements
)
$doctorOk = $true
if ($doctorReport.ran) {
    $doctorOk = ($doctorReport.ok -eq $true)
}
$ready = ($sourcePrerequisitesOk -and $installReport.complete -and $doctorOk)

$report = [ordered]@{
    checked_at = [DateTime]::UtcNow.ToString('o')
    ok = $ready
    summary = [ordered]@{
        source_prerequisites_ok = $sourcePrerequisitesOk
        installation_complete = $installReport.complete
        doctor_ran = $doctorReport.ran
        doctor_ok = $doctorReport.ok
        ready = $ready
    }
    host = $hostReport
    repository = $repoReport
    multisim = $multisimReport
    python = $pythonReport
    install = $installReport
    doctor = $doctorReport
}

$report | ConvertTo-Json -Depth 12
if (-not $ready) {
    exit 2
}
