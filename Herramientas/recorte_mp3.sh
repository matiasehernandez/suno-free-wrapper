#!/bin/bash

: <<'DOC'
recorte_mp3.sh

Descripción:
    Este script recorta un segmento de un archivo MP3 utilizando FFmpeg.

Requisitos:
    - Tener FFmpeg instalado.
    - Dar permisos de ejecución al script:

        chmod +x recorte_mp3.sh

Uso:
    Ejecutar:

        ./recorte_mp3.sh

    Luego ingresar:
        - Nombre o ruta del archivo MP3 de entrada.
        - Nombre o ruta del archivo MP3 de salida.
        - Tiempo inicial (formato HH:MM:SS, por ejemplo 00:12:34).
        - Tiempo final (formato HH:MM:SS, por ejemplo 00:15:20).

Ejemplo:
    Archivo de entrada: musica.mp3
    Archivo de salida:  recorte.mp3
    Tiempo inicial:     00:12:34
    Tiempo final:       00:15:20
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

# Solicitar tiempos
read -rp "Ingrese el tiempo inicial (HH:MM:SS, por ejemplo 00:12:34): " tiempo_inicio
read -rp "Ingrese el tiempo final   (HH:MM:SS, por ejemplo 00:15:20): " tiempo_fin

# Convertir HH:MM:SS a segundos
inicio_seg=$(echo "$tiempo_inicio" | awk -F: '{print $1*3600+$2*60+$3}')
fin_seg=$(echo "$tiempo_fin" | awk -F: '{print $1*3600+$2*60+$3}')

# Validar tiempos
if [ "$fin_seg" -le "$inicio_seg" ]; then
    echo "Error: El tiempo final debe ser mayor que el tiempo inicial."
    exit 1
fi

duracion=$((fin_seg - inicio_seg))

# Recortar el MP3
ffmpeg -y -ss "$tiempo_inicio" -i "$archivo_entrada" -t "$duracion" -c:a libmp3lame -q:a 2 "$archivo_salida"

# Verificar resultado
if [ $? -eq 0 ]; then
    echo "Recorte completado correctamente."
    echo "Archivo generado: $archivo_salida"
else
    echo "Ocurrió un error durante el recorte."
    exit 1
fi
