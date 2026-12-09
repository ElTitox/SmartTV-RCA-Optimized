# Bitácora del televisor nuevo

## Estado inicial

Identidad, compilación, conexión ADB y funciones físicas pendientes de confirmación. Esta sesión de Codex Cloud no tiene acceso a la PC ni a la red local del televisor. La primera captura se ejecuta desde una computadora con ADB autorizado y se comparte para el análisis. Cada entrada posterior registrará la fecha, la compilación, la evidencia de la prueba y su resultado.

## Pruebas iniciales

1. **Identidad e inventario.** Confirmar marca, modelo, versión de Android, ABI, firmware y usuario activo. Guardar el componente que resuelve `HOME`, los candidatos y el inventario, incluidos los paquetes deshabilitados.
2. **Control y entradas.** Comprobar con el control físico los botones Home y Source/Input, y el sonido y la imagen de una entrada HDMI. Usar Scrcpy para observar y controlar la interfaz Android si funciona con el dispositivo. Registrar por separado lo que muestra Scrcpy y lo que se ve en la pantalla del televisor al cambiar de fuente.
3. **Launcher.** Abrir un launcher alternativo como app y comprobar D-pad, apertura de apps y Ajustes. Si el firmware ofrece selector de inicio, guardar el HOME actual y probar el selector con el launcher original habilitado. Verificar el botón Home desde otra app y desde HDMI, tras suspender y tras reiniciar. Restaurar el launcher original mediante el mismo selector y volver a verificar la resolución de `HOME`. Si el botón físico sigue abriendo el launcher original, conservar el nuevo como app mientras se investiga ese comportamiento.

La primera versión del launcher se plantea como una app nativa e independiente con D-pad, favoritos locales y las apps que exponen `LAUNCHER` o `LEANBACK_LAUNCHER`. La integración HDMI depende de encontrar y probar una API o actividad que permita abrir las entradas desde una app común. Que una actividad abra desde ADB por sí sola no demuestra que una app pueda abrirla.

## Prueba de debloat

Elegir un paquete opcional tras identificar su función, estado, dependencias visibles y actividad de CPU o memoria. Preservar el launcher original y los componentes de entradas, TV, audio, red, ajustes, actualizaciones y del sistema durante las primeras pruebas.

Medir antes y después de un solo cambio. Repetir el mismo recorrido con el control, a un intervalo fijo desde el arranque, con la misma entrada y red. Registrar `MemAvailable`, PSS y, cuando haya datos comparables, el percentil 95 y la proporción de frames lentos de `gfxinfo`. El volcado de la auditoría es acumulativo y sirve como referencia inicial.

Para una prueba aprobada de un paquete del sistema habilitado, registrar antes el estado de `dumpsys package PAQUETE` para el usuario correspondiente. `pm disable-user --user ID PAQUETE` permite ensayar el cambio. Restaurar con `pm default-state --user ID PAQUETE` si el estado original era `enabled=0` o con `pm enable --user ID PAQUETE` si era `enabled=1`. Ejecutar cualquier operación con `adb -s SERIAL shell`, verificar el estado resultante y comprobar Home, el control, HDMI, sonido, red y la función ligada al paquete. Si falla una comprobación, restaurar y repetirla.
