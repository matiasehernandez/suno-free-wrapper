#!/usr/bin/env bash
#
# ==============================================================================
# modificador.sh  --  Version Evasion de Fingerprinting
# ------------------------------------------------------------------------------
# Modifica audio para evitar deteccion de derechos de autor en plataformas
# como SUNO AI. Aplica cambios de pitch, tempo, fase, espectro y dinamica
# de forma combinada para romper el fingerprinting sin destruir la calidad.
# ==============================================================================

set -euo pipefail

# -----------------------------------------------------------------------------
# Colores
# -----------------------------------------------------------------------------
BOLD='\033[1m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
RED='\033[0;31m'
NC='\033[0m'

# -----------------------------------------------------------------------------
# Funciones de utilidad
# -----------------------------------------------------------------------------
header() {
echo
echo -e "${CYAN}==============================================================${NC}"
echo -e "${BOLD}$1${NC}"
echo -e "${CYAN}==============================================================${NC}"
}

info() { echo -e "${GREEN}  ->${NC} $1"; }
warn() { echo -e "${YELLOW}  !${NC} $1"; }
error() { echo -e "${RED}  x${NC} $1"; }

validate_number() {
local val="$1"
local min="$2"
local max="$3"
local name="$4"

if [[ -z "$val" ]]; then
return 0
fi

if ! [[ "$val" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
error "'$val' no es un numero valido para $name."
return 1
fi

local too_low too_high
too_low=$(echo "$val < $min" | bc -l)
too_high=$(echo "$val > $max" | bc -l)

if [[ "$too_low" -eq 1 ]]; then
error "$name debe ser mayor o igual a $min."
return 1
fi
if [[ "$too_high" -eq 1 ]]; then
error "$name debe ser menor o igual a $max."
return 1
fi

return 0
}

validate_integer() {
local val="$1"
local min="$2"
local max="$3"
local name="$4"

if [[ -z "$val" ]]; then
return 0
fi

if ! [[ "$val" =~ ^[0-9]+$ ]]; then
error "'$val' no es un entero valido para $name."
return 1
fi

if [[ "$val" -lt "$min" ]]; then
error "$name debe ser mayor o igual a $min."
return 1
fi
if [[ "$val" -gt "$max" ]]; then
error "$name debe ser menor o igual a $max."
return 1
fi

return 0
}

# -----------------------------------------------------------------------------
# Verificacion de dependencias
# -----------------------------------------------------------------------------
if ! command -v ffmpeg >/dev/null 2>&1; then
error "FFmpeg no esta instalado."
echo "   Instalalo con: sudo apt install ffmpeg"
exit 1
fi

if ! command -v bc >/dev/null 2>&1; then
error "bc no esta instalado (se necesita para validar rangos)."
echo "   Instalalo con: sudo apt install bc"
exit 1
fi

RUBBERBAND_AVAILABLE=0
if ffmpeg -filters 2>/dev/null | grep -q "rubberband"; then
RUBBERBAND_AVAILABLE=1
fi

# -----------------------------------------------------------------------------
# Entrada / Salida
# -----------------------------------------------------------------------------
header "  MODIFICADOR DE AUDIO  "
echo
echo "  Este script aplica modificaciones disenadas para evitar"
echo "  la deteccion automatica de derechos de autor (fingerprinting)"
echo "  en plataformas como SUNO AI."
echo
read -rp "Archivo de entrada: " INPUT
read -rp "Archivo de salida : " OUTPUT
echo

if [[ -z "$INPUT" ]]; then
error "Debes especificar un archivo de entrada."
exit 1
fi

if [[ ! -f "$INPUT" ]]; then
error "El archivo '$INPUT' no existe."
exit 1
fi

if [[ -z "$OUTPUT" ]]; then
error "Debes especificar un archivo de salida."
exit 1
fi

ORIG_SR=$(ffprobe -v error -select_streams a:0 -show_entries stream=sample_rate -of default=noprint_wrappers=1:nokey=1 "$INPUT" 2>/dev/null || echo "44100")

# -----------------------------------------------------------------------------
# Menu interactivo de filtros
# -----------------------------------------------------------------------------
header "CONFIGURACION DE FILTROS"
echo -e "${YELLOW}Presiona Enter para omitir cualquier filtro.${NC}"
echo -e "${YELLOW}Se recomienda aplicar al menos 3 modificaciones combinadas.${NC}"
echo

# --- PITCH (tono) ---
echo -e "${BOLD}[1] Cambio de tono (pitch)${NC}"
if [[ "$RUBBERBAND_AVAILABLE" -eq 1 ]]; then
info "Rubberband disponible. Pitch shift de calidad sin cambiar duracion."
else
warn "Rubberband NO disponible. Se usara asetrate (cambia la duracion)."
fi
echo "    Rango sugerido: 0.85  a  1.15  (leve)  |  0.75 a 1.3 (moderado)"
echo "    Ejemplo:  0.90 = un tono mas grave  |  1.08 = un tono mas agudo"
while true; do
read -rp "    Valor de pitch [Enter = omitir]: " PITCH
if validate_number "$PITCH" 0.5 2.0 "pitch"; then break; fi
done

# --- ATEMPO (velocidad) ---
echo
echo -e "${BOLD}[2] Cambio de velocidad (atempo)${NC}"
echo "    Rango sugerido: 0.90  a  1.10"
echo "    Ejemplo:  0.95 = levemente mas lento  |  1.05 = levemente mas rapido"
while true; do
read -rp "    Valor de atempo [Enter = omitir]: " ATEMPO
if validate_number "$ATEMPO" 0.5 2.0 "atempo"; then break; fi
done

# --- RUIDO BLANCO ---
echo
echo -e "${BOLD}[3] Ruido de fondo (amplitude)${NC}"
echo "    Rango permitido: 0.0001  a  1.0"
echo "    Ejemplos:  0.001 = casi nulo  |  0.05 = leve  |  0.2 = fuerte"
while true; do
read -rp "    Amplitud del ruido [Enter = omitir]: " NOISE_AMP
if validate_number "$NOISE_AMP" 0.0001 1.0 "amplitud"; then break; fi
done

NOISE_TYPE="white"
if [[ -n "$NOISE_AMP" ]]; then
echo "    Tipos disponibles: white | pink | brown | violet | blue"
read -rp "    Tipo de ruido [Enter = white]: " NOISE_TYPE_INPUT
if [[ -n "$NOISE_TYPE_INPUT" ]]; then
NOISE_TYPE="$NOISE_TYPE_INPUT"
fi
fi

# --- REVERB / ECO ---
echo
echo -e "${BOLD}[4] Reverberacion sutil (aecho)${NC}"
echo "    Anade eco para alterar la respuesta de impulso temporal."
read -rp "    Activar reverb sutil? [s/N]: " REVERB

# --- COMPRESOR ---
echo
echo -e "${BOLD}[5] Compresor (cambia la envolvente dinamica)${NC}"
echo "    Rango: 2 a 12  |  Ejemplo: 4 = moderada  |  8 = fuerte"
while true; do
read -rp "    Ratio [Enter = omitir]: " COMPRESS
if validate_number "$COMPRESS" 1.0 20.0 "compresor"; then break; fi
done

# --- LIMITADOR ---
echo
echo -e "${BOLD}[6] Limitador (evita picos tras la compresion)${NC}"
echo "    Se recomienda si activaste compresor."
read -rp "    Activar limitador? [s/N]: " LIMITER

# --- HIGHPASS (cortar graves) ---
echo
echo -e "${BOLD}[7] Filtro paso-alto (highpass)${NC}"
echo "    Corta frecuencias graves. Altera el espectro para el fingerprint."
echo "    Rango: 40 a 250 Hz  |  Ejemplo: 80 = quitar subgrave  |  120 = delgado"
while true; do
read -rp "    Frecuencia de corte en Hz [Enter = omitir]: " HIGHPASS
if validate_number "$HIGHPASS" 20 500 "highpass"; then break; fi
done

# --- LOWPASS (cortar agudos) ---
echo
echo -e "${BOLD}[8] Filtro paso-bajo (lowpass)${NC}"
echo "    Corta frecuencias agudas. Altera el espectro para el fingerprint."
echo "    Rango: 8000 a 18000 Hz  |  Ejemplo: 15000 = quitar aire  |  12000 = radio"
while true; do
read -rp "    Frecuencia de corte en Hz [Enter = omitir]: " LOWPASS
if validate_number "$LOWPASS" 1000 20000 "lowpass"; then break; fi
done

# --- APHASER ---
echo
echo -e "${BOLD}[9] Phaser sutil (cambio de fase)${NC}"
echo "    Modifica la fase del audio. Confunde algoritmos que analizan fase."
read -rp "    Activar phaser sutil? [s/N]: " PHASER

# --- INVERSOR DE FASE CANAL DERECHO ---
echo
echo -e "${BOLD}[10] Invertir fase del canal derecho${NC}"
echo "    Muy efectivo contra algoritmos que suman estereo a mono."
read -rp "    Invertir fase canal derecho? [s/N]: " INVERT_PHASE

# --- CAMBIO DE SAMPLE RATE ---
echo
echo -e "${BOLD}[11] Cambiar frecuencia de muestreo de salida${NC}"
echo "    Fuerza resampleo. Puede introducir artefactos que rompen el fingerprint."
echo "    Opciones: 44100  |  48000  |  32000  |  22050"
read -rp "    Nueva sample rate [Enter = omitir]: " NEW_SAMPLERATE
if [[ -n "$NEW_SAMPLERATE" ]]; then
if ! [[ "$NEW_SAMPLERATE" =~ ^(44100|48000|32000|22050)$ ]]; then
warn "Sample rate no estandar. FFmpeg lo intentara igual."
fi
fi

# --- VOLUMEN FINAL ---
echo
echo -e "${BOLD}[12] Volumen de salida${NC}"
echo "    Rango: 0.5 a 2.0  |  1.0 = original  |  1.2 = un poco mas alto"
while true; do
read -rp "    Factor de volumen [Enter = omitir]: " VOLUME
if validate_number "$VOLUME" 0.1 5.0 "volumen"; then break; fi
done

# -----------------------------------------------------------------------------
# Construccion del filtro complejo
# -----------------------------------------------------------------------------
header "  CONSTRUYENDO COMANDO"

AUDIO_CHAIN="[0:a]"

# Highpass primero (si aplica)
if [[ -n "$HIGHPASS" ]]; then
AUDIO_CHAIN+="highpass=f=${HIGHPASS}"
info "Aplicando highpass=${HIGHPASS}Hz"
fi

# Lowpass (si aplica)
if [[ -n "$LOWPASS" ]]; then
if [[ "$AUDIO_CHAIN" != "[0:a]" ]]; then
AUDIO_CHAIN+=","
fi
AUDIO_CHAIN+="lowpass=f=${LOWPASS}"
info "Aplicando lowpass=${LOWPASS}Hz"
fi

# Pitch
if [[ -n "$PITCH" ]]; then
if [[ "$AUDIO_CHAIN" != "[0:a]" ]]; then
AUDIO_CHAIN+=","
fi
if [[ "$RUBBERBAND_AVAILABLE" -eq 1 ]]; then
AUDIO_CHAIN+="rubberband=pitch=${PITCH}"
info "Aplicando rubberband pitch=${PITCH}"
else
NEW_SR=$(echo "scale=0; $ORIG_SR * $PITCH / 1" | bc)
AUDIO_CHAIN+="asetrate=r=${NEW_SR}"
info "Aplicando asetrate=${NEW_SR}Hz (pitch=${PITCH}, duracion cambiada)"
fi
fi

# Atempo
if [[ -n "$ATEMPO" ]]; then
if [[ "$AUDIO_CHAIN" != "[0:a]" ]]; then
AUDIO_CHAIN+=","
fi
AUDIO_CHAIN+="atempo=${ATEMPO}"
info "Aplicando atempo=${ATEMPO}"
fi

# Reverb sutil
if [[ "$REVERB" =~ ^[sS]$ ]]; then
if [[ "$AUDIO_CHAIN" != "[0:a]" ]]; then
AUDIO_CHAIN+=","
fi
AUDIO_CHAIN+="aecho=0.6:0.3:40|63:0.3|0.25"
info "Aplicando reverb sutil"
fi

# Phaser
if [[ "$PHASER" =~ ^[sS]$ ]]; then
if [[ "$AUDIO_CHAIN" != "[0:a]" ]]; then
AUDIO_CHAIN+=","
fi
AUDIO_CHAIN+="aphaser=in_gain=0.7:out_gain=0.7:delay=2.5:decay=0.3:speed=0.4:type=t"
info "Aplicando phaser sutil"
fi

# Compresor
if [[ -n "$COMPRESS" ]]; then
if [[ "$AUDIO_CHAIN" != "[0:a]" ]]; then
AUDIO_CHAIN+=","
fi
AUDIO_CHAIN+="acompressor=threshold=0.08:ratio=${COMPRESS}:attack=20:release=250"
info "Aplicando compresor ratio=${COMPRESS}"
fi

# Limiter
if [[ "$LIMITER" =~ ^[sS]$ ]]; then
if [[ "$AUDIO_CHAIN" != "[0:a]" ]]; then
AUDIO_CHAIN+=","
fi
AUDIO_CHAIN+="alimiter=level_in=1:level_out=1:limit=0.95:attack=5:release=50"
info "Aplicando limitador"
fi

# Invertir fase canal derecho
if [[ "$INVERT_PHASE" =~ ^[sS]$ ]]; then
if [[ "$AUDIO_CHAIN" != "[0:a]" ]]; then
AUDIO_CHAIN+=","
fi
AUDIO_CHAIN+="pan=stereo|c0=c0|c1=-1*c1"
info "Invirtiendo fase del canal derecho"
fi

# Volumen
if [[ -n "$VOLUME" ]]; then
if [[ "$AUDIO_CHAIN" != "[0:a]" ]]; then
AUDIO_CHAIN+=","
fi
AUDIO_CHAIN+="volume=${VOLUME}"
info "Aplicando volumen=${VOLUME}"
fi

# Advertencia si no hay filtros ni ruido
if [[ "$AUDIO_CHAIN" == "[0:a]" && -z "$NOISE_AMP" ]]; then
warn "No elegiste ningun filtro ni ruido. El archivo sera una copia identica."
warn "Esto NO evitara la deteccion de copyright."
fi

# -----------------------------------------------------------------------------
# Construccion del comando FFmpeg
# -----------------------------------------------------------------------------
FFMPEG_CMD=(ffmpeg -y -i "$INPUT")

if [[ -n "$NOISE_AMP" ]]; then
FFMPEG_CMD+=(-f lavfi -i "anoisesrc=c=${NOISE_TYPE}:amplitude=${NOISE_AMP}")
info "Agregando ruido ${NOISE_TYPE} con amplitude=${NOISE_AMP}"
fi

if [[ -n "$NOISE_AMP" ]]; then
if [[ "$AUDIO_CHAIN" != "[0:a]" ]]; then
FILTER_COMPLEX="${AUDIO_CHAIN}[modificado];[modificado][1:a]amix=inputs=2:duration=first"
else
FILTER_COMPLEX="[0:a][1:a]amix=inputs=2:duration=first"
fi
FFMPEG_CMD+=(-filter_complex "$FILTER_COMPLEX")
else
if [[ "$AUDIO_CHAIN" != "[0:a]" ]]; then
AFILTERS="${AUDIO_CHAIN#\[0:a\]}"
FFMPEG_CMD+=(-af "$AFILTERS")
fi
fi

if [[ -n "$NEW_SAMPLERATE" ]]; then
FFMPEG_CMD+=(-ar "$NEW_SAMPLERATE")
info "Forzando sample rate de salida a ${NEW_SAMPLERATE}Hz"
fi

FFMPEG_CMD+=("$OUTPUT")

# -----------------------------------------------------------------------------
# Resumen y ejecucion
# -----------------------------------------------------------------------------
echo
echo -e "${CYAN}-------------------------------------------------------------${NC}"
echo -e "${BOLD}Resumen:${NC}"
echo "  Entrada : $INPUT"
echo "  Salida  : $OUTPUT"
[[ -n "$PITCH" ]] && echo "  Pitch   : $PITCH"
[[ -n "$ATEMPO" ]] && echo "  Atempo  : $ATEMPO"
[[ -n "$NOISE_AMP" ]] && echo "  Ruido   : ${NOISE_TYPE} (amp=${NOISE_AMP})"
[[ "$REVERB" =~ ^[sS]$ ]] && echo "  Reverb  : activo"
[[ -n "$COMPRESS" ]] && echo "  Compresor: ratio=${COMPRESS}"
[[ "$LIMITER" =~ ^[sS]$ ]] && echo "  Limitador: activo"
[[ -n "$HIGHPASS" ]] && echo "  Highpass: ${HIGHPASS}Hz"
[[ -n "$LOWPASS" ]] && echo "  Lowpass : ${LOWPASS}Hz"
[[ "$PHASER" =~ ^[sS]$ ]] && echo "  Phaser  : activo"
[[ "$INVERT_PHASE" =~ ^[sS]$ ]] && echo "  Fase R  : invertida"
[[ -n "$NEW_SAMPLERATE" ]] && echo "  SRate   : ${NEW_SAMPLERATE}Hz"
[[ -n "$VOLUME" ]] && echo "  Volumen : $VOLUME"
echo -e "${CYAN}-------------------------------------------------------------${NC}"
echo

read -rp "Ejecutar? [S/n]: " CONFIRM
if [[ "$CONFIRM" =~ ^[nN]$ ]]; then
info "Operacion cancelada por el usuario."
exit 0
fi

echo
info "Procesando..."
echo

"${FFMPEG_CMD[@]}"

echo
echo -e "${GREEN} Proceso finalizado.${NC}"
echo -e "${BOLD}Archivo generado:${NC} $OUTPUT"
echo

