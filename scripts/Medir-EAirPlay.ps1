# Compatible con Windows PowerShell 5.1 y PowerShell 7.
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Serial
)

$ErrorActionPreference = 'Stop'
$adb = (Get-Command adb -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
$package = 'com.ecloud.eairplay'
$report = 'auditoria-tv-eairplay-{0:yyyyMMdd-HHmmss}.txt' -f (Get-Date)

function Invoke-TvShell {
    param([string[]]$Arguments, [switch]$AllowFailure)

    $ErrorActionPreference = 'Continue'
    $PSNativeCommandUseErrorActionPreference = $false
    $lines = @(& $adb -s $Serial shell @Arguments 2>&1 | ForEach-Object { $_.ToString().TrimEnd() })
    if (-not $AllowFailure -and $LASTEXITCODE -ne 0) {
        throw "ADB fallo al ejecutar $($Arguments -join ' '): $($lines -join ' ')"
    }
    $lines
}

function Write-Result {
    param([string[]]$Lines)

    $Lines | Add-Content -LiteralPath $report -Encoding UTF8
    $Lines | ForEach-Object { Write-Host $_ }
}

function Get-PackageState {
    $state = Invoke-TvShell @('dumpsys', '-t', '10', 'package', $package) |
        Select-String '^\s*User 0:.*\binstalled=true\b.*\benabled=(\d+)\b' |
        Select-Object -First 1
    if (-not $state) {
        throw "No se pudo verificar el estado de $package para el usuario 0."
    }
    [int]$state.Matches[0].Groups[1].Value
}

function Measure-Window {
    param([string]$Label)

    Write-Result @('', "=== $Label ===")
    foreach ($sample in 1..5) {
        Write-Result ("Muestra {0} | {1}" -f $sample, (Get-Date -Format o))
        $memory = Invoke-TvShell @('cat', '/proc/meminfo') |
            Where-Object { $_ -match '^(MemAvailable|SwapTotal|SwapFree):' }
        if (@($memory).Count -ne 3) {
            throw 'La lectura de memoria del sistema esta incompleta.'
        }
        Write-Result $memory
        $processMemory = Invoke-TvShell @('dumpsys', '-t', '10', 'meminfo', $package) |
            Where-Object { $_ -match '^\s*(TOTAL PSS:|No process found)' }
        if (-not $processMemory) {
            $processMemory = 'El volcado no devolvio una cifra TOTAL PSS.'
        }
        Write-Result $processMemory
        if ($sample -lt 5) { Start-Sleep -Seconds 5 }
    }
}

$userId = (Invoke-TvShell @('am', 'get-current-user')) -join ''
if ($userId.Trim() -ne '0' -or (Get-PackageState) -ne 0) {
    throw "Este ensayo requiere el usuario 0 y el estado original enabled=0."
}
$restoreCommand = Invoke-TvShell @('pm', 'help') -AllowFailure | Select-String '^\s*default-state\b'
if (-not $restoreCommand) {
    throw 'Package Manager no anuncia el comando de restauracion default-state.'
}
if (-not (Invoke-TvShell @('pidof', $package) -AllowFailure)) {
    throw "El proceso $package no esta activo para obtener una muestra inicial."
}

'Ensayo temporal de EAirPlay. Estado inicial: enabled=0.' |
    Out-File -LiteralPath $report -Encoding UTF8 -NoClobber
Write-Result "Informe local: $report"
Measure-Window 'A. Estado inicial'

try {
    Write-Result (Invoke-TvShell @('pm', 'disable-user', '--user', '0', $package))
    if ((Get-PackageState) -ne 3 -or (Invoke-TvShell @('pidof', $package) -AllowFailure)) {
        throw 'No se pudo verificar el estado deshabilitado.'
    }
    Start-Sleep -Seconds 8
    Measure-Window 'B. EAirPlay deshabilitado'
} finally {
    Write-Host 'Restaurando el estado por defecto de EAirPlay...'
    try {
        $restoreResult = Invoke-TvShell @('pm', 'default-state', '--user', '0', $package)
    } catch {
        Start-Sleep -Seconds 2
        if ($Serial -match '^[^\s]+:\d+$') {
            & $adb disconnect $Serial | Write-Host
            & $adb connect $Serial | Write-Host
        }
        $restoreResult = Invoke-TvShell @('pm', 'default-state', '--user', '0', $package)
    }
    if ((Get-PackageState) -ne 0) {
        throw 'No se pudo confirmar la restauracion a enabled=0.'
    }
    Write-Result (@('', 'Estado restaurado: enabled=0.') + $restoreResult)
}

Start-Sleep -Seconds 8
Measure-Window 'A2. Estado restaurado'
