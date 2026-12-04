#!/bin/bash
# =============================================================================
# DOCSTRING
# -----------------------------------------------------------------------------
# Archivo    : grabar_audio.sh
# Proposito  : Grabar el audio interno del sistema (lo que se reproduce por
#              los parlantes o auriculares) y guardarlo en un archivo MP3
#              liviano usando FFmpeg sobre PipeWire/PulseAudio en Debian.
#
# Como funciona
# -------------
#   1) Detecta dinamicamente el dispositivo "monitor" de la salida de audio
#      por defecto, usando 'pactl get-default-sink' + el sufijo '.monitor'.
#   2) Solicita al usuario el nombre del archivo (formato nombre.mp3). Si el
#      usuario omite la extension, se agrega automaticamente.
#   3) Espera que el usuario presione [Enter] para iniciar la grabacion.
#   4) Lanza FFmpeg en segundo plano codificando a MP3 con el codec
#      libmp3lame en modo VBR (-aq 4, ~165 kbps).
#   5) Espera que el usuario presione la tecla [T] para detener la captura.
#      Al hacerlo envia SIGINT a FFmpeg, que cierra el contenedor MP3 de
#      forma segura sin corromper el archivo. El envio de SIGINT tambien
#      queda atado a Ctrl+C mediante un trap, por comodidad.
#
# Como darle permisos de ejecucion
# --------------------------------
#   chmod +x grabar_audio.sh
#
# Como usarlo
# -----------
#   ./grabar_audio.sh
#
#   - Ingresar el nombre del archivo (por ejemplo: mi_cancion.mp3).
#   - Presionar [Enter] para comenzar a grabar.
#   - Presionar la tecla [T] para finalizar la grabacion.
#
# Dependencias : ffmpeg, pulseaudio-utils (pactl)
# =============================================================================

# -----------------------------------------------------------------------------
# Definicion de colores ANSI para la salida por terminal.
# -----------------------------------------------------------------------------
CYAN="\033[1;36m"
GREEN="\033[1;32m"
YELLOW="\033[1;33m"
RED="\033[1;31m"
RESET="\033[0m"

# -----------------------------------------------------------------------------
# mostrar_encabezado
# Imprime un recuadro con la informacion del proyecto.
# -----------------------------------------------------------------------------
mostrar_encabezado() {
    local sep
    sep="$(printf -- '-%.0s' {1..65})"

    clear
    echo -e "${CYAN}"
    printf '%s\n' "$sep"
    printf "Proyecto : Grabación de audio interno\n"
    printf '%s\n' "$sep"
    echo -e "${RESET}"
}

# -----------------------------------------------------------------------------
# mostrar_descripcion
# Breve descripcion del proposito del script.
# -----------------------------------------------------------------------------
mostrar_descripcion() {
    echo -e "${YELLOW}Descripción:${RESET}"
    echo "  Captura el audio interno del sistema (salida hacia parlantes o"
    echo "  auriculares) y lo guarda en un archivo MP3 liviano mediante"
    echo "  FFmpeg. No graba micrófono ni video."
    echo
}

# -----------------------------------------------------------------------------
# verificar_dependencias
# Comprueba que ffmpeg y pactl esten disponibles en el sistema.
# -----------------------------------------------------------------------------
verificar_dependencias() {
    if ! command -v ffmpeg >/dev/null 2>&1; then
        echo -e "${RED}Error: ffmpeg no está instalado.${RESET}"
        echo "       Instalarlo con: sudo apt install ffmpeg"
        exit 1
    fi

    if ! command -v pactl >/dev/null 2>&1; then
        echo -e "${RED}Error: pactl no está disponible.${RESET}"
        echo "       Instalarlo con: sudo apt install pulseaudio-utils"
        exit 1
    fi
}

# -----------------------------------------------------------------------------
# main
# Flujo principal del programa.
# -----------------------------------------------------------------------------
main() {
    mostrar_encabezado
    mostrar_descripcion
    verificar_dependencias

    # -------------------------------------------------------------------------
    # Paso 1: detectar dinamicamente el dispositivo monitor por defecto.
    # -------------------------------------------------------------------------
    local dispositivo
    dispositivo="$(pactl get-default-sink).monitor"

    if ! pactl list sources short | grep -q "$dispositivo"; then
        echo -e "${RED}Error: no se encontró el dispositivo monitor:${RESET}"
        echo "       $dispositivo"
        exit 1
    fi

    # -------------------------------------------------------------------------
    # Paso 2: solicitar al usuario el nombre del archivo de salida.
    # -------------------------------------------------------------------------
    local archivo
    read -rp "Ingrese el nombre del archivo (formato nombre.mp3): " archivo

    # Si el usuario no incluye la extension .mp3, se agrega automaticamente.
    if [[ "$archivo" != *.mp3 ]]; then
        archivo="${archivo}.mp3"
    fi

    # -------------------------------------------------------------------------
    # Paso 3: esperar confirmacion para iniciar la grabacion.
    # -------------------------------------------------------------------------
    echo
    echo -e "${GREEN}Presione [Enter] para empezar a grabar...${RESET}"
    read -r

    echo -e "${YELLOW}Grabando en '${archivo}'.${RESET}"
    echo -e "${YELLOW}Presione la tecla [T] para terminar (equivalente a Ctrl + C).${RESET}"
    echo

    # -------------------------------------------------------------------------
    # Paso 4: lanzar FFmpeg en segundo plano.
    #   -f pulse       : fuerza el driver de entrada a PulseAudio/PipeWire.
    #   -i             : dispositivo de entrada (monitor de la salida).
    #   -acodec        : codificador LAME para exportar nativamente a MP3.
    #   -aq 4          : calidad variable (VBR) ~165 kbps.
    #   -nostdin       : evita que FFmpeg consuma la entrada estandar.
    # -------------------------------------------------------------------------
    ffmpeg -hide_banner -loglevel error -nostdin \
           -f pulse -i "$dispositivo" \
           -acodec libmp3lame -aq 4 "$archivo" &
    local ffmpeg_pid=$!

    # Asegura que Ctrl+C tambien cierre FFmpeg de forma limpia.
    trap 'kill -INT "$ffmpeg_pid" 2>/dev/null; exit 0' INT TERM

    # -------------------------------------------------------------------------
    # Paso 5: esperar la tecla [T] para detener la grabacion.
    # -------------------------------------------------------------------------
    local tecla
    while true; do
        read -r -n 1 -s tecla
        if [[ "$tecla" == "t" || "$tecla" == "T" ]]; then
            kill -INT "$ffmpeg_pid" 2>/dev/null
            break
        fi
    done

    # Esperar a que FFmpeg cierre el contenedor MP3 de forma segura.
    wait "$ffmpeg_pid" 2>/dev/null

    echo
    echo -e "${GREEN}Grabación finalizada. Archivo guardado: ${archivo}${RESET}"
}

# Punto de entrada del script.
main "$@"
