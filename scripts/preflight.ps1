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

function Get-PropertyValue {
    param(
        [object]$InputObject,
        [string]$Name
    )

    if ($null -eq $InputObject) {
        return $null
    }
    $property = $InputObject.PSObject.Properties[$Name]
    if ($null -eq $property) {
        return $null
    }
    return $property.Value
}

function Get-MultisimInstallation {
    param([string]$Executable)

    $item = Get-Item -LiteralPath $Executable
    $fileVersion = $item.VersionInfo.FileVersion
    $productVersion = $item.VersionInfo.ProductVersion
    $sortVersion = $null
    try {
        $sortVersion = [version]$fileVersion
    }
    catch {
        $sortVersion = [version]'0.0'
    }
    return [pscustomobject]@{
        path = $item.DirectoryName
        executable = $item.FullName
        file_version = $fileVersion
        product_version = $productVersion
        sort_version = $sortVersion
        tested_native_build = ($fileVersion -eq '14.3.1500.0')
    }
}

function Find-MultisimInstallations {
    param([string[]]$SuiteRoots)

    $found = @()
    $seen = @{}
    foreach ($suiteRoot in $SuiteRoots) {
        if (-not $suiteRoot -or -not (Test-Path -LiteralPath $suiteRoot -PathType Container)) {
            continue
        }
        $directories = @()
        if (Test-Path -LiteralPath (Join-Path $suiteRoot 'multisim.exe') -PathType Leaf) {
            $directories += Get-Item -LiteralPath $suiteRoot
        }
        $directories += Get-ChildItem -LiteralPath $suiteRoot -Directory -ErrorAction SilentlyContinue
        foreach ($directory in $directories) {
            $executable = Join-Path $directory.FullName 'multisim.exe'
            if (-not (Test-Path -LiteralPath $executable -PathType Leaf)) {
                continue
            }
            $resolved = [IO.Path]::GetFullPath($executable)
            if ($seen.ContainsKey($resolved)) {
                continue
            }
            $seen[$resolved] = $true
            $found += Get-MultisimInstallation -Executable $resolved
        }
    }
    return @($found | Sort-Object -Property sort_version -Descending)
}

function Test-ComRegistered32 {
    $result = [ordered]@{
        checked = $false
        registered = $false
        clsid = $null
        reason = $null
    }
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
        $result.reason = 'windows_required'
        return [pscustomobject]$result
    }
    $baseKey = $null
    $key = $null
    try {
        $baseKey = [Microsoft.Win32.RegistryKey]::OpenBaseKey(
            [Microsoft.Win32.RegistryHive]::ClassesRoot,
            [Microsoft.Win32.RegistryView]::Registry32
        )
        $key = $baseKey.OpenSubKey('MultisimInterface.MultisimApp.1\CLSID')
        $result.checked = $true
        if ($null -ne $key) {
            $result.registered = $true
            $result.clsid = [string]$key.GetValue('')
        }
    }
    catch {
        $result.reason = $_.Exception.Message
    }
    finally {
        if ($null -ne $key) {
            $key.Dispose()
        }
        if ($null -ne $baseKey) {
            $baseKey.Dispose()
        }
    }
    return [pscustomobject]$result
}

if (-not $RepoRoot) {
    $RepoRoot = Join-Path (Split-Path -Parent $PSScriptRoot) 'vendor\multisim-mcp'
}
$RepoRoot = [IO.Path]::GetFullPath($RepoRoot)
if (-not $InstallDir) {
    $InstallDir = Join-Path $RepoRoot '.install'
}
$InstallDir = [IO.Path]::GetFullPath($InstallDir)

$suiteRoots = @()
if (${env:ProgramFiles(x86)}) {
    $suiteRoots += Join-Path ${env:ProgramFiles(x86)} 'National Instruments'
}
if ($env:ProgramFiles) {
    $suiteRoots += Join-Path $env:ProgramFiles 'National Instruments'
}
$installations = @(Find-MultisimInstallations -SuiteRoots $suiteRoots)
$explicitInstallationMissing = $false
if ($MultisimPath) {
    $MultisimPath = [IO.Path]::GetFullPath($MultisimPath)
    $explicitExecutable = Join-Path $MultisimPath 'multisim.exe'
    if (Test-Path -LiteralPath $explicitExecutable -PathType Leaf) {
        $explicitInstallation = Get-MultisimInstallation -Executable $explicitExecutable
        $otherInstallations = @($installations | Where-Object {
            $_.executable -ne $explicitInstallation.executable
        })
        $installations = @($explicitInstallation) + $otherInstallations
    }
    else {
        $explicitInstallationMissing = $true
    }
}

$selectedInstallation = $null
if (-not $explicitInstallationMissing -and $installations.Count -gt 0) {
    $selectedInstallation = $installations[0]
}
if ($selectedInstallation) {
    $MultisimPath = $selectedInstallation.path
}
elseif ($MultisimPath) {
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

$multisimReport = [ordered]@{
    path = $MultisimPath
    executable = $null
    exists = $false
    file_version = $null
    product_version = $null
    tested_native_build = $false
    supported_build = $false
    candidates = @()
}
if ($selectedInstallation) {
    $multisimReport.executable = $selectedInstallation.executable
    $multisimReport.exists = $true
    $multisimReport.file_version = $selectedInstallation.file_version
    $multisimReport.product_version = $selectedInstallation.product_version
    $multisimReport.tested_native_build = $selectedInstallation.tested_native_build
    $multisimReport.supported_build = $selectedInstallation.tested_native_build
    $multisimReport.candidates = @($installations | ForEach-Object {
        [ordered]@{
            path = $_.path
            file_version = $_.file_version
            product_version = $_.product_version
            tested_native_build = $_.tested_native_build
        }
    })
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
$installReport.gateway_com_tooling = (
    $installReport.exists -and
    $installReport.local_config -and
    $installReport.gateway_executable -and
    $installReport.gateway_python_ok -and
    $installReport.com_python_ok
)
$installReport.complete = ($installReport.gateway_com_tooling -and $installReport.native_python_ok)

$configText = ''
if (Test-Path -LiteralPath $localConfig -PathType Leaf) {
    $configText = Get-Content -LiteralPath $localConfig -Raw
}

function Get-TomlSectionValues {
    param(
        [string]$Text,
        [string]$Section
    )

    $values = @{}
    if (-not $Text) {
        return $values
    }
    $currentSection = ''
    foreach ($rawLine in ($Text -split "`r?`n")) {
        $line = $rawLine.Trim()
        if (-not $line -or $line.StartsWith('#')) {
            continue
        }
        if ($line -match '^\[([^\]]+)\]') {
            $currentSection = $Matches[1].Trim()
            continue
        }
        if ($currentSection -ne $Section) {
            continue
        }
        if ($line -match '^([A-Za-z0-9_]+)\s*=\s*(.*)$') {
            $key = $Matches[1]
            $value = $Matches[2].Trim()
            if ($value -match "^'(.*)'\s*(?:#.*)?$") {
                $value = $Matches[1]
            }
            elseif ($value -match '^"(.*)"\s*(?:#.*)?$') {
                $value = $Matches[1]
            }
            else {
                $value = ($value -replace '\s+#.*$', '').Trim()
            }
            $values[$key] = $value
        }
    }
    return $values
}

function Resolve-ConfiguredFile {
    param(
        [string]$Value,
        [string]$BaseDirectory
    )

    if (-not $Value) {
        return $null
    }
    try {
        if ([IO.Path]::IsPathRooted($Value)) {
            $candidate = [IO.Path]::GetFullPath($Value)
        }
        else {
            $candidate = [IO.Path]::GetFullPath((Join-Path $BaseDirectory $Value))
        }
    }
    catch {
        return $null
    }
    if (Test-Path -LiteralPath $candidate -PathType Leaf) {
        return $candidate
    }
    return $null
}

$comEnvironment = Get-TomlSectionValues -Text $configText -Section 'com.env'
$configDirectory = Split-Path -Parent $localConfig
$ewdValue = if ($comEnvironment.ContainsKey('MULTISIM_MCP_EWD')) { [string]$comEnvironment['MULTISIM_MCP_EWD'] } else { $null }
$eweValue = if ($comEnvironment.ContainsKey('MULTISIM_MCP_EWE')) { [string]$comEnvironment['MULTISIM_MCP_EWE'] } else { $null }
$templateValue = if ($comEnvironment.ContainsKey('MULTISIM_MCP_TEMPLATE_DIR')) { [string]$comEnvironment['MULTISIM_MCP_TEMPLATE_DIR'] } else { $null }
$ngspiceValue = if ($comEnvironment.ContainsKey('MULTISIM_MCP_NGSPICE')) { [string]$comEnvironment['MULTISIM_MCP_NGSPICE'] } else { $null }

$ewdPath = Resolve-ConfiguredFile -Value $ewdValue -BaseDirectory $configDirectory
$ewePath = Resolve-ConfiguredFile -Value $eweValue -BaseDirectory $configDirectory
$templatePath = $null
if ($templateValue) {
    try {
        if ([IO.Path]::IsPathRooted($templateValue)) {
            $templateCandidate = [IO.Path]::GetFullPath($templateValue)
        }
        else {
            $templateCandidate = [IO.Path]::GetFullPath((Join-Path $configDirectory $templateValue))
        }
        if (Test-Path -LiteralPath $templateCandidate -PathType Container) {
            $templatePath = $templateCandidate
        }
    }
    catch {
        $templatePath = $null
    }
}
$ngspicePath = $null
if ($ngspiceValue) {
    if ([IO.Path]::IsPathRooted($ngspiceValue) -or $ngspiceValue.Contains('\') -or $ngspiceValue.Contains('/')) {
        $ngspicePath = Resolve-ConfiguredFile -Value $ngspiceValue -BaseDirectory $configDirectory
    }
    else {
        $ngspicePath = Resolve-Executable $ngspiceValue
    }
}
$nodePath = Resolve-Executable 'node'
$codecReady = [bool]($ewdPath -and $ewePath -and $nodePath)
$ngspiceReady = [bool]$ngspicePath
$offlineReport = [ordered]@{
    codec_ewd_configured = [bool]$ewdPath
    codec_ewe_configured = [bool]$ewePath
    codec_ewd_path = $ewdPath
    codec_ewe_path = $ewePath
    node_executable = $nodePath
    node_available = [bool]$nodePath
    codec_ready = $codecReady
    template_pack_ready = [bool]$templatePath
    template_pack_path = $templatePath
    ngspice_ready = $ngspiceReady
    ngspice_executable = $ngspicePath
    offline_prerequisites_ready = [bool]($codecReady -or $ngspiceReady)
}

$comProbe = Test-ComRegistered32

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

$doctorBackends = Get-PropertyValue -InputObject $doctorReport.report -Name 'backends'
$nativeBackend = Get-PropertyValue -InputObject $doctorBackends -Name 'native'
$nativeRuntime = Get-PropertyValue -InputObject $nativeBackend -Name 'runtime'
$comBackend = Get-PropertyValue -InputObject $doctorBackends -Name 'com'
$comRuntime = Get-PropertyValue -InputObject $comBackend -Name 'runtime'

$nativeBasicValue = Get-PropertyValue -InputObject $nativeRuntime -Name 'basic_ok'
$nativeF5Value = Get-PropertyValue -InputObject $nativeRuntime -Name 'f5_logic_compatible'
$comRuntimeValue = Get-PropertyValue -InputObject $comRuntime -Name 'ok'
$comSyncValue = Get-PropertyValue -InputObject $comRuntime -Name 'synchronized_transient'

$nativeBasicVerified = ($nativeBasicValue -eq $true)
$nativeF5Verified = ($nativeBasicVerified -and $nativeF5Value -eq $true)
$comRuntimeVerified = ($comRuntimeValue -eq $true)
$comSyncVerified = ($comRuntimeVerified -and $comSyncValue -eq $true)

$sourcePrerequisitesOk = (
    $hostReport.is_windows -and
    $hostReport.is_64_bit_os -and
    $repoReport.exists -and
    $repoReport.has_installer -and
    $gatewaySource.meets_requirements -and
    $backendSource.meets_requirements
)

$offlineTools = @()
if ($codecReady) {
    $offlineTools += @(
        'com_decode_ms14_file',
        'com_encode_ms14_file',
        'com_list_lab_instruments',
        'com_configure_lab_instrument',
        'com_configure_ac_indicators',
        'com_list_component_positions',
        'com_set_component_positions',
        'com_update_component_params',
        'com_beautify_schematic',
        'com_export_ms14_spice'
    )
}
if ($codecReady -and $templatePath) {
    $offlineTools += 'com_create_schematic_from_netlist'
}
if ($ngspiceReady) {
    $offlineTools += 'com_simulate_ms14'
}
$comTools = @(
    'com_open_circuit',
    'com_report_netlist',
    'com_run_dc_operating_point',
    'com_run_transient',
    'com_run_ac_sweep'
)
if ($comSyncVerified) {
    $comTools += @('com_run_transient_outputs', 'com_verify_logic_cases (multi-output)')
}
elseif ($comRuntimeVerified) {
    $comTools += 'com_verify_logic_cases (single-output fallback material only; inspect advertised tools)'
}

$route = 'setup_required'
$usable = $false
$candidateReady = $false
if (-not $hostReport.is_windows -or -not $hostReport.is_64_bit_os -or -not $repoReport.exists) {
    $route = 'blocked'
}
elseif ($nativeF5Verified -and $comRuntimeVerified -and $comSyncVerified) {
    $route = 'full_native'
    $usable = $true
}
elseif ($nativeF5Verified) {
    $route = 'native_f5_only'
    $usable = $true
}
elseif ($nativeBasicVerified) {
    $route = 'native_base'
    $usable = $true
}
elseif ($comRuntimeVerified) {
    $route = 'com_candidate'
    $candidateReady = $true
}
elseif ($installReport.gateway_com_tooling -and $offlineReport.offline_prerequisites_ready) {
    $route = 'offline_candidate'
    $candidateReady = $true
}
elseif ($comProbe.registered) {
    $route = 'com_setup_required'
}
elseif ($installReport.gateway_com_tooling) {
    $route = 'offline_setup_required'
}
elseif ($sourcePrerequisitesOk) {
    $route = 'offline_setup_required'
}

if ($route -eq 'full_native') {
    $routeSummary = 'Verified Native base, F5 automation, COM runtime, and synchronized COM transient support are available.'
    $entryTools = @('advertised native_* tools', 'advertised com_* tools')
    if ($offlineReport.offline_prerequisites_ready) {
        $entryTools += 'offline tools only after a separate disposable offline smoke operation'
    }
    $avoid = @()
    $nextAction = 'Proceed with the requested Native workflow and verify the final saved file.'
}
elseif ($route -eq 'native_f5_only') {
    $routeSummary = 'Native base and F5 automation are verified, but the full COM runtime plus synchronized-transient combination is not.'
    $entryTools = @('advertised native_* tools', 'native_verify_f5_cases when advertised')
    $avoid = @('com_* live calls unless an independent COM smoke test passes', 'claiming full Native+COM readiness')
    $nextAction = 'Proceed with Native/F5 work; use only native tools until COM is separately verified and smoke-tested.'
}
elseif ($route -eq 'native_base') {
    $routeSummary = 'Native base runtime is verified, but F5 automation is unavailable or unverified.'
    $entryTools = @('advertised native_* base tools', 'layout and numerical tools actually exposed')
    if ($comRuntimeVerified) {
        $entryTools += 'COM tools only after the mandatory COM smoke test'
    }
    if ($offlineReport.offline_prerequisites_ready) {
        $entryTools += 'offline candidates only after a separate disposable offline smoke operation'
    }
    $avoid = @('native_verify_f5_cases', 'automatic interactive switch/indicator control')
    $nextAction = 'Use verified Native base tools. COM may be added only after its smoke test and when handoff/tools are advertised; otherwise use manual F5 or report the gap.'
}
elseif ($route -eq 'com_candidate') {
    $routeSummary = 'COM worker/runtime checks passed, but no real COM open/netlist/analysis smoke test has been recorded. Treat this as a candidate, not verified COM support.'
    $entryTools = @('mandatory COM smoke test', 'then only advertised live com_* tools') + $comTools
    $avoid = @('native_* mutations', 'Native layout planners', 'native_verify_f5_cases')
    $nextAction = 'Before bulk work, pass the COM smoke test in references/version-compatibility.md; only then describe the operating route as com_only.'
}
elseif ($route -eq 'offline_candidate') {
    $routeSummary = 'Gateway/offline prerequisites were found and at least one referenced offline engine exists, but the MCP tool list and a smoke operation have not yet been verified.'
    $entryTools = @('confirm advertised offline tools', 'run one disposable smoke operation', 'after smoke only:') + $offlineTools
    $avoid = @('native_* live editor calls', 'COM open/simulation calls', 'claims of visual or behavioral verification')
    $nextAction = 'Confirm the advertised offline tools and run a disposable read-only conversion/roundtrip; only then describe the operating route as offline_only.'
}
elseif ($route -eq 'com_setup_required') {
    $routeSummary = 'A 32-bit Multisim COM registration was found, but the gateway/COM environment is not ready.'
    $entryTools = @()
    $avoid = @('running the upstream full installer unchanged on an untested build', 'claiming Native compatibility')
    if ($installReport.gateway_com_tooling) {
        $nextAction = 'Inspect doctor.backends.com.runtime reason codes, repair the 32-bit worker/COM registration, and rerun preflight.'
    }
    else {
        $nextAction = 'Provide 64-bit Python 3.11+ and 32-bit CPython 3.12 if missing; after authorization create the gateway and COM environments with references/version-compatibility.md, then rerun preflight.'
    }
}
elseif ($route -eq 'offline_setup_required') {
    $routeSummary = 'No verified live route exists and offline engines/assets are not fully configured.'
    $entryTools = @()
    $avoid = @('assuming Native support from a version string', 'bypassing fingerprint or license checks')
    if ($installReport.gateway_com_tooling) {
        $nextAction = 'Configure real existing codec files, Node.js, template pack, or ngspice paths in [com.env], then rerun preflight.'
    }
    else {
        $nextAction = 'Install the required Python runtimes and offline tooling after authorization, or provide a licensed build with a verified COM/Native runtime.'
    }
}
elseif ($route -eq 'blocked') {
    $routeSummary = 'Host or bundled repository prerequisites are missing.'
    $entryTools = @()
    $avoid = @('circuit mutation', 'claims of compatibility')
    $nextAction = 'Restore the skill folder on 64-bit Windows and rerun preflight.'
}
else {
    $routeSummary = 'Installation prerequisites are incomplete.'
    $entryTools = @()
    $avoid = @('claiming a working backend')
    $nextAction = 'Install the required 64-bit Python 3.11+ and 32-bit CPython 3.12, then rerun preflight.'
}

$recommended = [ordered]@{
    route = $route
    summary = $routeSummary
    entry_tools = @($entryTools)
    avoid = @($avoid)
    next_action = $nextAction
    smoke_test_required = [bool]($route -eq 'com_candidate' -or $route -eq 'offline_candidate')
    offline_candidate_ready = [bool]$offlineReport.offline_prerequisites_ready
}

$compatibility = [ordered]@{
    route = $route
    usable = $usable
    candidate_ready = $candidateReady
    tested_native_build = [bool]$multisimReport.tested_native_build
    runtime_verified = [ordered]@{
        native_basic = $nativeBasicVerified
        native_f5 = $nativeF5Verified
        com = $comRuntimeVerified
        com_synchronized_transient = $comSyncVerified
    }
    capabilities = [ordered]@{
        native_basic = $nativeBasicVerified
        native_f5 = $nativeF5Verified
        com_runtime = $comRuntimeVerified
        com_synchronized_transient = $comSyncVerified
        offline_prerequisites = [bool]$offlineReport.offline_prerequisites_ready
        offline_tools_require_independent_smoke = $true
        native_com_handoff_allowed_after_smoke = [bool]($nativeBasicVerified -and $comRuntimeVerified)
    }
    com_registration = $comProbe
    offline = $offlineReport
    recommended = $recommended
}

$fullNativeReady = ($route -eq 'full_native')
$report = [ordered]@{
    checked_at = [DateTime]::UtcNow.ToString('o')
    ok = $usable
    summary = [ordered]@{
        route = $route
        usable = $usable
        candidate_ready = $candidateReady
        ready = $fullNativeReady
        full_native_ready = $fullNativeReady
        source_prerequisites_ok = $sourcePrerequisitesOk
        gateway_com_tooling_installed = [bool]$installReport.gateway_com_tooling
        native_env_installed = [bool]$installReport.native_python_ok
        installation_complete = [bool]$installReport.complete
        doctor_ran = $doctorReport.ran
        doctor_ok = $doctorReport.ok
    }
    host = $hostReport
    repository = $repoReport
    multisim = $multisimReport
    python = $pythonReport
    install = $installReport
    offline = $offlineReport
    compatibility = $compatibility
    doctor = $doctorReport
}

$report | ConvertTo-Json -Depth 14
if (-not $usable) {
    exit 2
}
exit 0
