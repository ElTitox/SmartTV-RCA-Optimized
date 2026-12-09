# Compatible con Windows PowerShell 5.1 y PowerShell 7.
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Serial,

    [switch]$Reiniciar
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

function Wait-TvConnection {
    param([string]$PreviousBoot)

    $ErrorActionPreference = 'Continue'
    $PSNativeCommandUseErrorActionPreference = $false
    $deadline = (Get-Date).AddMinutes(5)
    do {
        $state = (& $adb -s $Serial get-state 2>&1 | ForEach-Object { $_.ToString() } | Out-String).Trim()
        if ($state -eq 'device') {
            $fingerprint = Invoke-TvShell @('getprop', 'ro.build.fingerprint') -AllowFailure
            if ($fingerprint -eq $expectedFingerprint) {
                if (-not $PreviousBoot) { return }
                $boot = Invoke-TvShell @('cat', '/proc/sys/kernel/random/boot_id') -AllowFailure
                $ready = Invoke-TvShell @('getprop', 'sys.boot_completed') -AllowFailure
                if ($boot -match '^[a-f0-9-]{36}$' -and $boot -ne $PreviousBoot -and $ready -eq '1') {
                    return
                }
            } elseif ($fingerprint -match '^[^\s/]+/[^\s/]+/') {
                throw 'El endpoint respondio con una compilacion distinta.'
            }
        } elseif ($Serial -match '^[^\s]+:\d+$') {
            if ($state -match '\boffline\b') { & $adb disconnect $Serial | Write-Host }
            & $adb connect $Serial | Write-Host
        }
        Write-Host 'Esperando que ADB y Android vuelvan a responder...'
        Start-Sleep -Seconds 5
    } while ((Get-Date) -lt $deadline)
    throw 'No se pudo verificar la conexion dentro de esta ventana de espera.'
}

function Restart-TvForMeasurement {
    param([string]$Label)

    $boot = Invoke-TvShell @('cat', '/proc/sys/kernel/random/boot_id')
    if ($boot -notmatch '^[a-f0-9-]{36}$') { throw 'No se pudo identificar el arranque anterior.' }
    Write-Result @('', "Reinicio para $Label")
    & $adb -s $Serial reboot
    if ($LASTEXITCODE -ne 0) { throw 'ADB no acepto el reinicio.' }
    Start-Sleep -Seconds 6
    Wait-TvConnection -PreviousBoot $boot
    $null = Invoke-TvShell @('input', 'keyevent', 'KEYCODE_HOME')
    $uptime = Invoke-TvShell @('cat', '/proc/uptime')
    $seconds = [double]::Parse(($uptime -split ' ')[0], [cultureinfo]::InvariantCulture)
    if ($seconds -lt 90) {
        Write-Host 'Arranque confirmado. Esperando hasta 90 s de uptime para medir...'
        Start-Sleep -Seconds ([int][Math]::Ceiling(90 - $seconds))
    }
    Write-Result ('Uptime al empezar la ventana: ' + (Invoke-TvShell @('cat', '/proc/uptime')))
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
$expectedFingerprint = Invoke-TvShell @('getprop', 'ro.build.fingerprint')

'Ensayo temporal de EAirPlay. Estado inicial: enabled=0.' |
    Out-File -LiteralPath $report -Encoding UTF8 -NoClobber
Write-Result "Informe local: $report"
if ($Reiniciar) {
    Restart-TvForMeasurement 'A'
    if ((Get-PackageState) -ne 0 -or -not (Invoke-TvShell @('pidof', $package) -AllowFailure)) {
        throw 'El estado inicial esperado no se reprodujo despues del reinicio.'
    }
}
Measure-Window 'A. Estado inicial'

$experimentError = $null
try {
    Write-Result (Invoke-TvShell @('pm', 'disable-user', '--user', '0', $package))
    if ($Reiniciar) {
        $preBootState = Get-PackageState
        Write-Result "EAirPlay antes del reinicio de B: enabled=$preBootState."
        if ($preBootState -ne 3) { throw 'Package Manager no confirmo la deshabilitacion antes de reiniciar.' }
        Restart-TvForMeasurement 'B'
    } else {
        Start-Sleep -Seconds 8
    }
    $disabledState = Get-PackageState
    $activeProcess = [bool](Invoke-TvShell @('pidof', $package) -AllowFailure)
    Write-Result "EAirPlay en B: enabled=$disabledState, proceso activo=$activeProcess."
    if ($disabledState -ne 3 -or $activeProcess) {
        throw 'No se pudo verificar el estado deshabilitado.'
    }
    Measure-Window 'B. EAirPlay deshabilitado'
} catch {
    $experimentError = $_
} finally {
    Write-Host 'Restaurando el estado por defecto de EAirPlay...'
    try {
        $restoreResult = Invoke-TvShell @('pm', 'default-state', '--user', '0', $package)
    } catch {
        Wait-TvConnection
        $restoreResult = Invoke-TvShell @('pm', 'default-state', '--user', '0', $package)
    }
    if ((Get-PackageState) -ne 0) {
        throw 'No se pudo confirmar la restauracion a enabled=0.'
    }
    Write-Result (@('', 'Estado restaurado: enabled=0.') + $restoreResult)
    if ($Reiniciar) {
        Restart-TvForMeasurement 'A2'
        if ((Get-PackageState) -ne 0 -or -not (Invoke-TvShell @('pidof', $package) -AllowFailure)) {
            throw 'AirPlay quedo habilitado. Se debe verificar si el servicio se inicio.'
        }
    }
}

if (-not $Reiniciar) { Start-Sleep -Seconds 8 }
Measure-Window 'A2. Estado restaurado'
if ($experimentError) { throw $experimentError }
