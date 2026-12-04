# Modificador de audio
Este proyecto es una suite interactiva en Bash basada en FFmpeg para procesar y gestionar audio. Permite aplicar efectos y transformaciones configurables (tono, velocidad, frecuencias, dinámica, fase, ruido y reverberación), e incluye utilidades adicionales, guardadas en Herramientas, como grabador de audio del sistema y descargador multimedia desde YouTube, entre otras herramientas.

A continuación, se detalla como funciona modificador.sh, el corazón del proyecto.

> **Nota sobre el propósito y el uso:** el encabezado y los mensajes del script indican que fue concebido para alterar características del audio frente a sistemas de *fingerprinting* o detección automática de derechos de autor. No existe en el código ninguna garantía de que esas modificaciones eviten una detección, y cambiar un archivo no concede derechos sobre la obra ni autorización para usarla. Utilizá la herramienta únicamente con audio propio, autorizado o cuyo procesamiento esté permitido, y respetá las condiciones de las plataformas y la legislación aplicable.

## Características

El programa solicita los archivos de entrada y salida y presenta un menú para seleccionar los tratamientos que se aplicarán:

| Opción | Parámetro | Qué hace |
|---|---|---|
| 1 | Pitch | Cambia el tono. Si FFmpeg dispone del filtro `rubberband`, realiza el cambio sin alterar la duración; de lo contrario usa `asetrate`, que también modifica la duración y la velocidad de reproducción. |
| 2 | Atempo | Cambia la velocidad de reproducción mediante el filtro `atempo`. |
| 3 | Ruido de fondo | Genera ruido con `anoisesrc` y lo mezcla con el audio original. El tipo predeterminado es `white`. |
| 4 | Reverb | Activa una reverberación/eco sutil mediante `aecho`. |
| 5 | Compresor | Aplica compresión dinámica con `acompressor`. |
| 6 | Limitador | Activa `alimiter` para limitar picos. |
| 7 | Highpass | Atenúa las frecuencias por debajo de la frecuencia de corte indicada. |
| 8 | Lowpass | Atenúa las frecuencias por encima de la frecuencia de corte indicada. |
| 9 | Phaser | Activa el efecto `aphaser`. |
| 10 | Inversión de fase | Invierte la fase del canal derecho en una salida estéreo. |
| 11 | Frecuencia de muestreo | Fuerza la frecuencia de muestreo de salida mediante `-ar`. |
| 12 | Volumen | Ajusta el volumen final mediante el filtro `volume`. |

Se puede omitir cualquier filtro pulsando **Enter** en su pregunta. Los efectos se concatenan en una cadena de filtros de FFmpeg; el ruido, cuando se selecciona, se mezcla al final del procesamiento de esa cadena.

## Requisitos

- Linux o un entorno con Bash compatible.
- `ffmpeg`.
- `ffprobe` (normalmente se instala junto con FFmpeg).
- `bc`, utilizado para validar rangos numéricos y calcular la frecuencia de muestreo alternativa del cambio de tono.
- El filtro `rubberband` de FFmpeg es opcional. Si no está disponible, el script recurre a `asetrate` para el cambio de tono.

En Debian o Ubuntu, las dependencias principales se pueden instalar con:

```bash
sudo apt update
sudo apt install ffmpeg bc
```

La disponibilidad de `rubberband` depende de cómo se haya compilado o empaquetado FFmpeg en el sistema. Se puede comprobar con:

```bash
ffmpeg -filters | grep rubberband
```

## Instalación y ejecución

1. Guardá `modificador.sh` en el equipo.
2. Abrí una terminal en el directorio donde se encuentra el archivo.
3. Concedé permiso de ejecución:

   ```bash
   chmod +x modificador.sh
   ```

4. Ejecutalo:

   ```bash
   ./modificador.sh
   ```

También se puede iniciar explícitamente con Bash:

```bash
bash modificador.sh
```

## Uso

El flujo de trabajo es interactivo:

1. Ingresá la ruta del archivo de audio de origen.
2. Indicá la ruta y el nombre del archivo resultante.
3. Respondé las preguntas de configuración. Pulsá **Enter** para omitir un parámetro opcional.
4. Revisá el resumen de filtros y valores seleccionados.
5. Confirmá con `S` o `s` para procesar. Respondé `n` o `N` para cancelar.

Ejemplo de rutas:

```text
Archivo de entrada: ./audio/original.wav
Archivo de salida : ./salida/audio-procesado.wav
```

El formato de salida se determina, en general, por la extensión y las opciones que FFmpeg pueda inferir del nombre del archivo de destino.

## Parámetros y rangos validados

Los valores numéricos se validan antes de construir el comando de FFmpeg. Los límites implementados por el script son:

| Parámetro | Rango aceptado | Referencia indicada por el menú |
|---|---:|---|
| Pitch | `0.5`–`2.0` | `0.85`–`1.15` leve; `0.75`–`1.3` moderado. |
| Atempo | `0.5`–`2.0` | `0.90`–`1.10`. |
| Amplitud del ruido | `0.0001`–`1.0` | `0.001` casi nulo; `0.05` leve; `0.2` fuerte. |
| Ratio del compresor | `1.0`–`20.0` | El menú sugiere `2`–`12`. |
| Highpass | `20`–`500` Hz | El menú sugiere `40`–`250` Hz. |
| Lowpass | `1000`–`20000` Hz | El menú sugiere `8000`–`18000` Hz. |
| Volumen | `0.1`–`5.0` | El menú sugiere `0.5`–`2.0`; `1.0` mantiene el nivel nominal. |

La frecuencia de muestreo sugerida es `44100`, `48000`, `32000` o `22050` Hz. Si se ingresa otro valor, el script muestra una advertencia, pero igualmente intenta pasarlo a FFmpeg. El tipo de ruido se solicita cuando se indicó una amplitud; `white` es el valor predeterminado. El script no valida previamente ese nombre: FFmpeg determinará si puede utilizarlo.

Las respuestas afirmativas para reverberación, limitador, phaser e inversión de fase se reconocen cuando se ingresa `s` o `S`. Cualquier otra respuesta deja la opción desactivada.

## Orden de procesamiento

Cuando se seleccionan, los filtros se agregan en este orden:

1. Highpass.
2. Lowpass.
3. Cambio de tono (`rubberband` o `asetrate`).
4. Cambio de velocidad (`atempo`).
5. Reverberación (`aecho`).
6. Phaser (`aphaser`).
7. Compresor (`acompressor`).
8. Limitador (`alimiter`).
9. Inversión del canal derecho (`pan`).
10. Ajuste de volumen (`volume`).

Si se configura ruido, FFmpeg crea una segunda fuente y la combina con el audio procesado mediante `amix`. La frecuencia de muestreo solicitada se aplica como opción de salida (`-ar`).

## Comportamiento y consideraciones

- El comando de FFmpeg se ejecuta con `-y`: si el archivo de salida ya existe, FFmpeg puede sobrescribirlo sin pedir confirmación adicional. Verificá la ruta de salida antes de aceptar el procesamiento.
- El script muestra un resumen y pide confirmación antes de ejecutar FFmpeg.
- Si no se selecciona ningún filtro ni ruido, avisa que el resultado será una copia sin modificaciones.
- Si `rubberband` no está disponible, el método alternativo `asetrate` cambia también la duración. El resultado puede tener una duración distinta a la del original.
- El script no realiza una escucha previa, comparación de calidad ni restauración automática. Conviene conservar el original y revisar el archivo generado.
- `ffprobe` se usa para consultar la frecuencia de muestreo original. Si esa consulta falla, el script utiliza `44100` como valor de respaldo para el cálculo de `asetrate`.

## Solución de problemas

**`FFmpeg no está instalado`**

Instalá FFmpeg y comprobá que `ffmpeg` y `ffprobe` estén disponibles en el `PATH`:

```bash
ffmpeg -version
ffprobe -version
```

**`bc no está instalado`**

Instalalo con el gestor de paquetes de tu distribución. En Debian/Ubuntu:

```bash
sudo apt install bc
```

**El filtro `rubberband` no está disponible**

El script puede continuar con `asetrate`. Tené en cuenta que este método altera también la duración del audio. Para usar `rubberband`, necesitás una compilación de FFmpeg que incluya ese filtro.

**FFmpeg informa un error al procesar el archivo**

Comprobá que el archivo de entrada exista, que sea legible, que el formato esté soportado y que los valores elegidos sean compatibles con los filtros disponibles en tu versión de FFmpeg. También verificá que el directorio de salida exista y tengas permisos de escritura.

## Alcance

Este README describe el comportamiento implementado en `modificador.sh`. No implica que los filtros garanticen un resultado perceptualmente transparente ni que permitan superar sistemas de reconocimiento de audio. El uso de música u otras grabaciones de terceros debe contar con los permisos correspondientes.
