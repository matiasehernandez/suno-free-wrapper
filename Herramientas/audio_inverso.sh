#!/bin/bash

: <<'DOC'
audio_inverso.sh

Descripción:
    Este script genera un archivo MP3 cuyo audio está invertido, es decir,
    se reproduce desde el final hasta el principio del archivo original.

Requisitos:
    - Tener FFmpeg instalado.
    - Dar permisos de ejecución al script:

        chmod +x audio_inverso.sh

Uso:
    Ejecutar:

        ./audio_inverso.sh

    Luego ingresar:
        - El nombre o ruta del archivo MP3 de entrada.
        - El nombre o ruta del archivo MP3 de salida.

Ejemplo:
    Archivo de entrada: cancion.mp3
    Archivo de salida:  cancion_inversa.mp3
DOC

# Verificar que FFmpeg esté instalado
if ! command -v ffmpeg >/dev/null 2>&1; then
    echo "Error: FFmpeg no está instalado o no se encuentra en el PATH."
    exit 1
fi

# Solicitar archivo de entrada
read -rp "Ingrese el nombre del archivo MP3 de entrada: " archivo_entrada

# Verificar que exista
if [ ! -f "$archivo_entrada" ]; then
    echo "Error: El archivo '$archivo_entrada' no existe."
    exit 1
fi

# Solicitar archivo de salida
read -rp "Ingrese el nombre del archivo MP3 de salida: " archivo_salida

# Invertir el audio
ffmpeg -y -i "$archivo_entrada" -af areverse -codec:a libmp3lame -q:a 2 "$archivo_salida"

# Verificar resultado
if [ $? -eq 0 ]; then
    echo "Proceso completado correctamente."
    echo "Archivo generado: $archivo_salida"
else
    echo "Ocurrió un error durante el procesamiento."
    exit 1
fi
