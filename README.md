# Launcher y debloat para Smart TV

Investigación del televisor nuevo para desarrollar un launcher ligero y medir qué aplicaciones opcionales se pueden deshabilitar conservando las funciones del equipo. El inventario, las pruebas y las decisiones se documentan en la [bitácora](docs/televisor-nuevo.md).

## Primera captura

Desde la PC en la misma red, confirma la dirección IP en la pantalla del televisor nuevo y activa la opción de depuración que ofrezca el firmware. Si hay emparejamiento, usa `adb pair IP:PUERTO_DE_EMPAREJAMIENTO` y luego `adb connect IP:PUERTO_DE_CONEXION` con el puerto de conexión mostrado. Si el televisor ofrece ADB por red sin emparejamiento, usa `adb connect IP:PUERTO` con los datos de ese equipo. Acepta el aviso de depuración en la pantalla cuando aparezca.

En CMD, desde el repositorio, sustituye `SERIAL` por el identificador exacto del televisor nuevo en estado `device`.

```bat
adb devices -l
powershell.exe -NoProfile -File ".\scripts\Auditar-Tv.ps1" -Serial "SERIAL"
```

El script crea `auditoria-tv-AAAAMMDD-HHMMSS.txt` en la carpeta actual. Recoge la identidad del firmware, el usuario activo, el launcher HOME, el inventario y una muestra inicial de rendimiento. Cada consulta usa `adb -s` con el identificador explícito. La auditoría usa los permisos actuales de ADB y deja intactos los paquetes, el HOME y los ajustes.

Los informes completos quedan en la laptop. La bitácora enlaza la evidencia en TXT que se publica en `docs/evidencia/`, con los datos necesarios para reproducir cada hallazgo y sin direcciones, identificadores de depuración ni registros personales.

## Ensayo de memoria de EAirPlay

Con autorización para pausar AirPlay y el televisor conectado, ejecuta desde CMD:

```bat
powershell.exe -NoProfile -File ".\scripts\Medir-EAirPlay.ps1" -Serial "SERIAL" -Reiniciar
```

El ensayo reinicia el TV en cada estado, confirma el nuevo arranque por ADB y toma cinco muestras a partir de unos 90 segundos de actividad. Mantén la pantalla de inicio durante la medición. Si se interrumpe la restauración, recupera el enlace ADB y ejecuta `adb -s SERIAL shell pm default-state --user 0 com.ecloud.eairplay`. Comprueba `enabled=0` en `adb -s SERIAL shell dumpsys package com.ecloud.eairplay`.

En la compilación probada, el proceso siguió ausente tras restaurar el ajuste. Si `adb -s SERIAL shell pidof com.ecloud.eairplay` devuelve vacío al terminar, inicia el servicio y verifica el proceso y el servicio activo.

```bat
adb -s SERIAL shell am startservice -a com.ecloud.intent.AirPlayService -n com.ecloud.eairplay/.AirPlayService
adb -s SERIAL shell pidof com.ecloud.eairplay
adb -s SERIAL shell dumpsys activity services com.ecloud.eairplay
```
