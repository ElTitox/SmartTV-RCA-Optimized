# Launcher y debloat para Smart TV

Investigación del televisor nuevo para desarrollar un launcher ligero y medir qué aplicaciones opcionales se pueden deshabilitar conservando las funciones del equipo. El inventario, las pruebas y las decisiones se documentan en la [bitácora](docs/televisor-nuevo.md).

## Primera captura

Desde la PC en la misma red, confirma la dirección IP en la pantalla del televisor nuevo y activa la opción de depuración que ofrezca el firmware. Si hay emparejamiento, usa `adb pair IP:PUERTO_DE_EMPAREJAMIENTO` y luego `adb connect IP:PUERTO_DE_CONEXION` con el puerto de conexión mostrado. Si el televisor ofrece ADB por red sin emparejamiento, usa `adb connect IP:PUERTO` con los datos de ese equipo. Acepta el aviso de depuración en la pantalla cuando aparezca.

En PowerShell, desde el repositorio, sustituye `SERIAL` por el identificador exacto del televisor nuevo en estado `device`.

```powershell
adb devices -l
.\scripts\Auditar-Tv.ps1 -Serial 'SERIAL'
```

El script crea `auditoria-tv-AAAAMMDD-HHMMSS.txt` en la carpeta actual. Recoge la identidad del firmware, el usuario activo, el launcher HOME, el inventario y una muestra inicial de rendimiento. Cada consulta usa `adb -s` con el identificador explícito. La auditoría usa los permisos actuales de ADB y deja intactos los paquetes, el HOME y los ajustes.

El informe queda fuera de Git por defecto. Revisar sus nombres de paquetes y procesos antes de compartirlo. La bitácora recoge los hallazgos comprobados y sus resultados.
