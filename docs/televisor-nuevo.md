# Bitácora del televisor nuevo

## Estado inicial

El 9 de diciembre de 2026 se verificaron ADB, scrcpy y las herramientas del SDK en la laptop Windows. Se detectó el endpoint por mDNS, se estableció la conexión y se ejecutó la auditoría desde CMD con permisos `shell`. Se abrió scrcpy en modo de visualización. La marca comercial y la validación con el mando y el panel físico quedan pendientes. [Evidencia del entorno](evidencia/2026-12-09/entorno.txt).

En la investigación anterior del Hotline se verificaron Whale como HOME, una GPU Mali-G31 y EAirPlay deshabilitado para el usuario 0. [Referencias históricas](evidencia/2026-12-09/referencia-hotline.txt).

## Primera captura

- El fabricante reportado es `Q010` y el modelo es `SmartTV`. Android 11 (API 30), plataforma Realtek `rtd2851a`, Mali-G31, ARMv7 y 1 GiB de RAM reportada. `wm` informa 1280 × 720 y 213 dpi. La compilación es `RTK2843R`. El Hotline anterior usaba `RTK2853R` y reportaba cerca de 1,5 GiB. [Lecturas ADB](evidencia/2026-12-09/televisor-adb.txt).
- HOME resuelve a Whale 1.0.22. Su APK instalado coincide con el APK archivado del Hotline por SHA-256. Whale comparte `android.uid.system` y Android presenta TV Settings como segundo candidato HOME. Este punto de partida permite reutilizar el análisis estático de Whale. [HOME y verificación del APK](evidencia/2026-12-09/televisor-adb.txt).
- ADB enumeró 80 paquetes de sistema y 7 de terceros. El framework de TV registra tres entradas HDMI, una AV, una ATV y dos DTV. Queda por mapear los conectores físicos y comprobar qué entradas puede abrir una app común. [Inventario y entradas](evidencia/2026-12-09/televisor-adb.txt).
- EAirPlay 8.4.15 aparecía habilitado por defecto y con un proceso activo. Su muestra registró 8 701 KiB de PSS y 5 062 KiB de swap proporcional. Si se confirma que AirPlay es prescindible, se puede medir como primer candidato de debloat y recuperar su estado con `pm default-state --user 0 com.ecloud.eairplay`. El ahorro real se determinará mediante varias mediciones y comprobaciones de recepción y del resto de funciones del TV. [Estado y medición](evidencia/2026-12-09/televisor-adb.txt).

## Pruebas iniciales

1. **Identidad e inventario.** Confirmar marca, modelo, versión de Android, ABI, firmware y usuario activo. Guardar el componente que resuelve `HOME`, los candidatos y el inventario, incluidos los paquetes deshabilitados.
2. **Control y entradas.** Comprobar con el control físico los botones Home y Source/Input, y el sonido y la imagen de una entrada HDMI. Usar Scrcpy para observar y controlar la interfaz Android si funciona con el dispositivo. Registrar por separado lo que muestra Scrcpy y lo que se ve en la pantalla del televisor al cambiar de fuente.
3. **Launcher.** Abrir un launcher alternativo como app y comprobar D-pad, apertura de apps y Ajustes. Si el firmware ofrece selector de inicio, guardar el HOME actual y probar el selector con el launcher original habilitado. Verificar el botón Home desde otra app y desde HDMI, tras suspender y tras reiniciar. Restaurar el launcher original mediante el mismo selector y volver a verificar la resolución de `HOME`. Si el botón físico sigue abriendo el launcher original, conservar el nuevo como app mientras se investiga ese comportamiento.

La primera versión del launcher se plantea como una app nativa e independiente con D-pad, favoritos locales y las apps que exponen `LAUNCHER` o `LEANBACK_LAUNCHER`. La integración HDMI depende de encontrar y probar una API o actividad que permita abrir las entradas desde una app común. Que una actividad abra desde ADB por sí sola no demuestra que una app pueda abrirla.

El primer experimento del launcher será abrirlo como app con el HOME de fábrica seleccionado. Se parte de la pantalla de fábrica, se abre el launcher, se recorre con el D-pad, se abre una app y se vuelve con Home. El resultado esperado es recuperar la pantalla de fábrica con el botón físico y conservar acceso a Ajustes y a una fuente HDMI conocida. Registrar la actividad que aparece tras pulsar Home y cualquier diferencia entre el mando y el botón emulado.

## Prueba de debloat

El 9 de diciembre se ensayó únicamente EAirPlay, con autorización y cinco muestras por estado. Deshabilitarlo detuvo su proceso. La mediana de memoria disponible pasó de 313 540 a 313 000 KiB, una diferencia de 540 KiB dentro de la variabilidad de esta captura. La prueba no mostró una mejora de memoria disponible y no midió fluidez. Se restauró `enabled=0` y se inició `AirPlayService` porque el proceso no volvió automáticamente. ADB confirmó el proceso y el servicio, Home y las siete entradas registradas. La recepción desde un cliente AirPlay y las pruebas físicas siguen pendientes. [Muestras y reversión](evidencia/2026-12-09/eairplay.txt).

ADB pasó a `offline` antes del ensayo. CMD recuperó el enlace y verificó la huella tres veces antes de medir. El tiempo de actividad durante la comprobación final fue coherente con la primera captura, por lo que la interrupción no coincidió con un reinicio del televisor. La causa de la pérdida del enlace sigue sin confirmar. [Registro del enlace](evidencia/2026-12-09/eairplay.txt).

Se repitió el ensayo con reinicios verificados y muestras a partir de unos 90 segundos de actividad. En el segundo intento, EAirPlay pasó de `enabled=3` antes del reinicio a `enabled=0` con proceso activo al arrancar. Sin un estado deshabilitado estable después de arrancar, la comparación de rendimiento de ese estado quedó invalidada. [Ensayo con reinicios](evidencia/2026-12-09/eairplay-reinicios.txt).

Elegir un paquete opcional tras identificar su función, estado, dependencias visibles y actividad de CPU o memoria. Preservar el launcher original y los componentes de entradas, TV, audio, red, ajustes, actualizaciones y del sistema durante las primeras pruebas.

Medir antes y después de un solo cambio. Reiniciar en cada estado que se compara, incluida la restauración, y verificar por ADB que el arranque cambió. Repetir el mismo recorrido con el control, a un intervalo fijo desde el arranque, con la misma entrada y red. Registrar `MemAvailable`, PSS y, cuando haya datos comparables, el percentil 95 y la proporción de frames lentos de `gfxinfo`. El volcado de la auditoría es acumulativo y sirve como referencia inicial.

Para una prueba aprobada de un paquete del sistema habilitado, registrar antes el estado de `dumpsys package PAQUETE` para el usuario correspondiente. `pm disable-user --user ID PAQUETE` permite ensayar el cambio. Restaurar con `pm default-state --user ID PAQUETE` si el estado original era `enabled=0` o con `pm enable --user ID PAQUETE` si era `enabled=1`. Ejecutar cualquier operación con `adb -s SERIAL shell`, verificar el estado resultante y comprobar Home, el control, HDMI, sonido, red y la función ligada al paquete. Si falla una comprobación, restaurar y repetirla.
