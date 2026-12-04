#!/bin/bash

# Verificar si ffmpeg está instalado
if ! command -v ffmpeg &> /dev/null; then
    echo "Error: ffmpeg no está instalado en este sistema."
    echo "Por favor, instálalo antes de correr el script."
    exit 1
fi

echo "================================================="
# Bolding the main entity
echo "  **PROCESADOR DE AUDIO VINTAGE 1970s**"
echo "================================================="

# 1. Ingreso de archivo de entrada
read -p "Ingresa el nombre del archivo MP3 de origen (ej: cancion.mp3): " ENTRADA
if [ ! -f "$ENTRADA" ]; then
    echo "Error: El archivo '$ENTRADA' no existe en esta carpeta."
    exit 1
fi

# 2. Ingreso de archivo de salida
read -p "Ingresa el nombre del archivo de salida (ej: salida.mp3): " SALIDA
if [ -z "$SALIDA" ]; then
    SALIDA="resultado_lento.mp3"
    echo "Aviso: No ingresaste nombre. Se usará por defecto: $SALIDA"
fi

# 3. Ingreso de la velocidad
read -p "Ingresa la velocidad (Por defecto: 0.9. Menor número = más lento): " VELOCIDAD
if [ -z "$VELOCIDAD" ]; then
    VELOCIDAD=0.9
fi

# 4. Menú de opciones de estilo
echo ""
echo "--- Elige el tipo de procesamiento ---"
echo "1) Normal (Mantiene el tono de voz original de forma limpia)"
echo "2) Nicola Di Bari / Vinilo 70s (Ralentiza como cinta analógica, la voz baja de tono y se hace más grave/robusta)"
read -p "Selecciona una opción (1 o 2): " OPCON

echo ""
echo "Procesando tu audio con ffmpeg a ${VELOCIDAD}x..."

# 5. Ejecución de ffmpeg según la opción elegida
if [ "$OPCON" == "2" ]; then
    # Efecto Nicola Di Bari (asetrate altera la velocidad de muestreo original)
    FREC_ORIGINAL=44100
    # Calcular la nueva frecuencia usando bc para soportar decimales
    NUEVA_FREC=$(echo "$FREC_ORIGINAL * $VELOCIDAD" | bc -l | cut -d'.' -f1)
    
    ffmpeg -y -i "$ENTRADA" -filter:a "asetrate=$NUEVA_FREC,aresample=44100" "$SALIDA" &> /dev/null
else
    # Opción normal (atempo mantiene el tono intacto)
    ffmpeg -y -i "$ENTRADA" -filter:a "atempo=$VELOCIDAD" "$SALIDA" &> /dev/null
fi

# 6. Resultado
if [ $? -eq 0 ]; then
    echo "Proceso completado con éxito."
    echo "Archivo guardado como: $SALIDA"
else
    echo "Ocurrió un error al procesar el audio con ffmpeg."
fi

