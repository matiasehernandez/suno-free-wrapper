#!/bin/bash

: <<'DOC'
mp4_to_mp3.sh

Descripción:
    Este script extrae el audio de un archivo MP4 y lo guarda como un archivo MP3
    utilizando FFmpeg.

Requisitos:
    - Tener FFmpeg instalado en el sistema.
    - Dar permisos de ejecución al script antes de usarlo:

        chmod +x mp4_to_mp3.sh

Uso:
    Ejecutar el script:

        ./mp4_to_mp3.sh

    Luego ingresar:
        - El nombre o ruta del archivo MP4 de entrada.
        - El nombre o ruta del archivo MP3 de salida.

Ejemplo:
    Archivo de entrada: entrada.mp4
    Archivo de salida:  salida.mp3
DOC

# Verificar que FFmpeg esté instalado
if ! command -v ffmpeg >/dev/null 2>&1; then
    echo "Error: FFmpeg no está instalado o no se encuentra en el PATH."
    exit 1
fi

# Solicitar archivo de entrada
read -rp "Ingrese el nombre del archivo MP4 de entrada: " archivo_entrada

# Verificar que exista
if [ ! -f "$archivo_entrada" ]; then
    echo "Error: El archivo '$archivo_entrada' no existe."
    exit 1
fi

# Solicitar archivo de salida
read -rp "Ingrese el nombre del archivo MP3 de salida: " archivo_salida

# Extraer el audio
ffmpeg -i "$archivo_entrada" -vn -codec:a libmp3lame -q:a 2 "$archivo_salida"

# Verificar resultado
if [ $? -eq 0 ]; then
    echo "Conversión completada correctamente."
    echo "Archivo generado: $archivo_salida"
else
    echo "Ocurrió un error durante la conversión."
    exit 1
fi
