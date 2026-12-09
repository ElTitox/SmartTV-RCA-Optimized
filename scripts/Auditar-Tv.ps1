# Compatible con Windows PowerShell 5.1 y PowerShell 7.
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Serial,

    [ValidateNotNullOrEmpty()]
    [string]$OutputPath = ('auditoria-tv-{0:yyyyMMdd-HHmmss}.txt' -f (Get-Date))
)

$ErrorActionPreference = 'Stop'
$adb = Get-Command adb -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $adb) {
    throw 'No se encontro adb en PATH. Abre la terminal donde ya usas Android Platform Tools.'
}

function Invoke-Adb {
    param([string[]]$AdbArguments)

    $ErrorActionPreference = 'Continue'
    $PSNativeCommandUseErrorActionPreference = $false
    $lines = @(& $adb.Source @AdbArguments 2>&1 | ForEach-Object { $_.ToString() })
    [pscustomobject]@{
        ExitCode = $LASTEXITCODE
        Lines = $lines
    }
}

function Add-ToReport {
    param([string[]]$Lines)

    $Lines | ForEach-Object { $_.Replace($Serial, '[dispositivo]') } |
        Add-Content -LiteralPath $OutputPath -Encoding UTF8
}

function Write-AdbSection {
    param([string]$Title, [string[]]$Arguments)

    $result = Invoke-Adb -AdbArguments (@('-s', $Serial, 'shell') + $Arguments)
    Add-ToReport -Lines (@('', "=== $Title ===", ('> adb shell ' + ($Arguments -join ' '))) + $result.Lines + "[salida $($result.ExitCode)]")
    $result
}

$devices = Invoke-Adb -AdbArguments @('devices', '-l')
$expectedDevice = '^' + [regex]::Escape($Serial) + '\s+device(?:\s|$)'
if ($devices.ExitCode -ne 0 -or -not ($devices.Lines -cmatch $expectedDevice)) {
    Write-Host ($devices.Lines -join [Environment]::NewLine)
    throw 'El identificador indicado debe aparecer en adb devices -l con estado device.'
}

@('Auditoria Android de solo lectura', ('Captura: ' + (Get-Date -Format o))) |
    Out-File -LiteralPath $OutputPath -Encoding UTF8 -NoClobber

$null = Write-AdbSection 'Permisos de la sesion' @('id')
$userResult = Write-AdbSection 'Usuario Android activo' @('am', 'get-current-user')

Write-Host 'Leyendo identidad del firmware...'
$properties = @(
    'ro.product.manufacturer', 'ro.product.brand', 'ro.product.model', 'ro.product.device',
    'ro.product.board', 'ro.board.platform', 'ro.hardware', 'ro.build.fingerprint',
    'ro.build.version.release', 'ro.build.version.sdk', 'ro.build.version.security_patch',
    'ro.product.cpu.abilist', 'ro.build.type', 'ro.debuggable', 'ro.boot.verifiedbootstate'
)
Add-ToReport -Lines @('', '=== Propiedades del firmware ===')
foreach ($property in $properties) {
    $result = Invoke-Adb -AdbArguments @('-s', $Serial, 'shell', 'getprop', $property)
    Add-ToReport -Lines ('{0} = {1} [salida {2}]' -f $property, ($result.Lines -join ' ').Trim(), $result.ExitCode)
}

$userId = $userResult.Lines | Where-Object { $_.Trim() -match '^\d+$' } | Select-Object -First 1
if ($userResult.ExitCode -ne 0 -or $null -eq $userId) {
    throw "No se pudo identificar el usuario Android activo. Informe parcial: $OutputPath"
}
$userArguments = @('--user', $userId.Trim())

Write-Host 'Consultando HOME e inventario de aplicaciones...'
$homeIntent = @('-a', 'android.intent.action.MAIN', '-c', 'android.intent.category.HOME')
$homeResult = Write-AdbSection 'HOME resuelto' (@('cmd', 'package', 'resolve-activity', '--brief') + $userArguments + $homeIntent)
$null = Write-AdbSection 'Candidatos HOME' (@('cmd', 'package', 'query-activities', '--brief') + $userArguments + $homeIntent)
foreach ($category in @('LEANBACK_LAUNCHER', 'LAUNCHER')) {
    $intent = @('-a', 'android.intent.action.MAIN', '-c', "android.intent.category.$category")
    $null = Write-AdbSection "Actividades $category" (@('cmd', 'package', 'query-activities', '--brief') + $userArguments + $intent)
}
$null = Write-AdbSection 'Paquetes del sistema' (@('pm', 'list', 'packages', '-s', '-f') + $userArguments)
$null = Write-AdbSection 'Paquetes de terceros' (@('pm', 'list', 'packages', '-3', '-f') + $userArguments)
$null = Write-AdbSection 'Paquetes deshabilitados' (@('pm', 'list', 'packages', '-d') + $userArguments)

Write-Host 'Tomando una muestra de rendimiento...'
$null = Write-AdbSection 'Resolucion logica' @('wm', 'size')
$null = Write-AdbSection 'Tiempo desde el arranque' @('cat', '/proc/uptime')
$null = Write-AdbSection 'Memoria del sistema' @('cat', '/proc/meminfo')
$null = Write-AdbSection 'Espacio en /data' @('df', '-h', '/data')
$null = Write-AdbSection 'Actividad reciente de CPU' @('dumpsys', '-t', '10', 'cpuinfo')

$homeComponent = $homeResult.Lines | Where-Object { $_.Trim() -match '^[a-zA-Z][a-zA-Z0-9_.]*/[a-zA-Z0-9_.$]+$' } | Select-Object -First 1
if ($homeResult.ExitCode -eq 0 -and $homeComponent -and $homeComponent.Trim() -notmatch '\.ResolverActivity$') {
    $homePackage = $homeComponent.Trim().Split('/')[0]
    $null = Write-AdbSection 'Memoria del paquete HOME' @('dumpsys', '-t', '10', 'meminfo', $homePackage)
    $null = Write-AdbSection 'Graficos acumulados del paquete HOME' @('dumpsys', '-t', '10', 'gfxinfo', $homePackage)
}

Write-Host "Informe guardado en $OutputPath. Revisa las secciones con salidas distintas de 0."
