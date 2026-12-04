#!/usr/bin/env python3
"""YouTube Terminal: buscar, reproducir audio y descargar archivos de YouTube."""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
from functools import lru_cache
from urllib.parse import parse_qs, urlparse


# -----------------------------------------------------------------------------
# Presentación y colores
# -----------------------------------------------------------------------------

class Color:
    """Códigos ANSI; se desactivan si la salida no es una terminal o hay NO_COLOR."""

    ENABLED = sys.stdout.isatty() and "NO_COLOR" not in os.environ
    RESET = "\033[0m" if ENABLED else ""
    BOLD = "\033[1m" if ENABLED else ""
    DIM = "\033[2m" if ENABLED else ""
    RED = "\033[31m" if ENABLED else ""
    GREEN = "\033[32m" if ENABLED else ""
    YELLOW = "\033[33m" if ENABLED else ""
    BLUE = "\033[34m" if ENABLED else ""
    MAGENTA = "\033[35m" if ENABLED else ""
    CYAN = "\033[36m" if ENABLED else ""
    WHITE = "\033[97m" if ENABLED else ""


def pintar(texto: str, color: str) -> str:
    return f"{color}{texto}{Color.RESET}"


def mostrar_ok(mensaje: str) -> None:
    print(f"{pintar('OK', Color.GREEN)}  {mensaje}")


def mostrar_aviso(mensaje: str) -> None:
    print(f"{pintar('AVISO', Color.YELLOW)}  {mensaje}")


def mostrar_error(mensaje: str) -> None:
    print(f"{pintar('ERROR', Color.RED)}  {mensaje}")


def limpiar_terminal() -> None:
    """Limpia la terminal sin depender de un programa externo."""
    if sys.stdout.isatty():
        sys.stdout.write("\033[2J\033[H")
        sys.stdout.flush()
    else:
        print("\n" * 3)


def mostrar_presentacion() -> None:
    print()
    print(pintar("=" * 64, Color.CYAN))
    print(pintar("                         YouTube Terminal", Color.BOLD + Color.WHITE))
    print(pintar("=" * 64, Color.CYAN))
    print(pintar("Buscar | reproducir audio | descargar", Color.MAGENTA))
    print(pintar("=" * 64, Color.CYAN))
    print()


# -----------------------------------------------------------------------------
# yt-dlp y resolución de desafíos JavaScript de YouTube
# -----------------------------------------------------------------------------

@lru_cache(maxsize=1)
def yt_dlp_opciones_disponibles() -> str:
    """Devuelve la ayuda para comprobar qué opciones admite la versión instalada."""
    try:
        resultado = subprocess.run(
            ["yt-dlp", "--help"], capture_output=True, text=True,
            encoding="utf-8", errors="replace", check=False
        )
        return resultado.stdout + resultado.stderr
    except OSError:
        return ""


def version_programa(programa: str) -> tuple[int, int, int] | None:
    ruta = shutil.which(programa)
    if not ruta:
        return None
    try:
        resultado = subprocess.run(
            [ruta, "--version"], capture_output=True, text=True,
            encoding="utf-8", errors="replace", check=False
        )
        coincidencia = re.search(r"(\d+)\.(\d+)\.(\d+)", resultado.stdout + resultado.stderr)
        if coincidencia:
            return tuple(int(parte) for parte in coincidencia.groups())
    except OSError:
        pass
    return None


def detectar_runtime_js() -> tuple[str | None, str | None]:
    """Prefiere Deno >= 2.3; como alternativa acepta Node.js >= 22."""
    deno = version_programa("deno")
    if deno and deno >= (2, 3, 0):
        return "deno", ".".join(map(str, deno))

    node = version_programa("node")
    if node and node >= (22, 0, 0):
        return "node", ".".join(map(str, node))

    return None, None


def comando_yt_dlp() -> list[str]:
    """Construye el comando base y habilita runtime/EJS si la versión lo permite."""
    comando = ["yt-dlp"]
    ayuda = yt_dlp_opciones_disponibles()
    runtime, _ = detectar_runtime_js()

    if runtime and "--js-runtimes" in ayuda:
        # Evita que un Deno antiguo detectado en el sistema tenga prioridad sobre Node.
        if "--no-js-runtimes" in ayuda:
            comando.append("--no-js-runtimes")
        comando.extend(["--js-runtimes", runtime])

    # Permite que yt-dlp obtenga los scripts EJS oficiales si no están instalados localmente.
    if "--remote-components" in ayuda:
        comando.extend(["--remote-components", "ejs:github"])

    return comando


def informar_error_yt_dlp(exc: subprocess.CalledProcessError, contexto: str) -> None:
    detalle = (exc.stderr or exc.stdout or str(exc)).strip()
    mostrar_error(contexto)
    if detalle:
        print(pintar(detalle, Color.RED))


def verificar_dependencias() -> bool:
    if not shutil.which("yt-dlp"):
        mostrar_error("No se encuentra yt-dlp en el PATH.")
        print("Instalación habitual en Debian: sudo apt install yt-dlp")
        return False

    mostrar_ok("yt-dlp está disponible")
    # La detección de runtime JavaScript, si existe, se realiza en segundo plano.
    # No se muestra ningún aviso al usuario cuando no hay uno instalado.
    return True


# -----------------------------------------------------------------------------
# Validación y normalización de URL
# -----------------------------------------------------------------------------

def extraer_video_id(texto: str) -> str | None:
    """Reconoce enlaces youtube.com, youtu.be, /shorts/, /embed/ y /live/."""
    texto = texto.strip()
    if not texto:
        return None

    candidato = texto if "://" in texto else f"https://{texto}"
    try:
        partes = urlparse(candidato)
        host = (partes.hostname or "").lower()
        if host not in {"youtube.com", "www.youtube.com", "m.youtube.com", "music.youtube.com", "youtu.be", "www.youtu.be"}:
            return None

        if host.endswith("youtu.be"):
            video_id = partes.path.strip("/").split("/")[0]
        else:
            parametros = parse_qs(partes.query)
            video_id = parametros.get("v", [""])[0]
            if not video_id:
                segmentos = [segmento for segmento in partes.path.split("/") if segmento]
                if len(segmentos) >= 2 and segmentos[0] in {"shorts", "embed", "live", "v"}:
                    video_id = segmentos[1]

        if re.fullmatch(r"[A-Za-z0-9_-]{6,20}", video_id or ""):
            return video_id
    except ValueError:
        return None

    return None


def es_url_youtube_valida(url: str) -> bool:
    return extraer_video_id(url) is not None


def url_video(video_id: str) -> str:
    return f"https://www.youtube.com/watch?v={video_id}"


# -----------------------------------------------------------------------------
# Búsqueda y selección
# -----------------------------------------------------------------------------

def buscar_youtube(query: str, max_resultados: int = 5) -> list[tuple[str, str]]:
    comando = comando_yt_dlp() + [
        "--flat-playlist", "--get-title", "--get-id",
        f"ytsearch{max_resultados}:{query}"
    ]

    try:
        resultado = subprocess.run(
            comando, capture_output=True, text=True,
            encoding="utf-8", errors="replace", check=True
        )
        lineas = [linea for linea in resultado.stdout.splitlines() if linea.strip()]
        resultados: list[tuple[str, str]] = []
        for indice in range(0, len(lineas) - 1, 2):
            resultados.append((lineas[indice], lineas[indice + 1]))
        return resultados
    except subprocess.CalledProcessError as exc:
        informar_error_yt_dlp(exc, "No se pudo completar la búsqueda en YouTube.")
        return []
    except OSError as exc:
        mostrar_error(f"No se pudo ejecutar yt-dlp: {exc}")
        return []


def elegir_resultado(resultados: list[tuple[str, str]]) -> str | None:
    print()
    for indice, (titulo, _) in enumerate(resultados, start=1):
        print(f"{pintar(f'{indice:02d}.', Color.YELLOW)} {titulo}")

    while True:
        entrada = input(pintar("Selecciona un número (0 para cancelar): ", Color.CYAN)).strip()
        if entrada == "0":
            return None
        try:
            seleccion = int(entrada)
            if 1 <= seleccion <= len(resultados):
                return resultados[seleccion - 1][1]
        except ValueError:
            pass
        mostrar_aviso("Introduce un número válido.")


def obtener_video_id_desde_entrada(entrada: str) -> str | None:
    id_video = extraer_video_id(entrada)
    if id_video:
        return id_video

    while True:
        try:
            cantidad = int(input(pintar("Número máximo de resultados [10]: ", Color.CYAN)).strip() or "10")
            if cantidad > 0:
                break
        except ValueError:
            pass
        mostrar_aviso("Introduce un número entero positivo.")

    resultados = buscar_youtube(entrada, max_resultados=cantidad)
    if not resultados:
        mostrar_aviso("No se encontraron resultados.")
        return None
    return elegir_resultado(resultados)


# -----------------------------------------------------------------------------
# Reproducción de audio: Audacious predeterminado, VLC o Parole
# -----------------------------------------------------------------------------

REPRODUCTORES = {
    "audacious": ("Audacious", "audacious"),
    "vlc": ("VLC", "vlc"),
    "parole": ("Parole", "parole"),
}


def reproductores_disponibles() -> list[str]:
    return [clave for clave, (_, ejecutable) in REPRODUCTORES.items() if shutil.which(ejecutable)]


def elegir_reproductor() -> str | None:
    disponibles = reproductores_disponibles()
    if not disponibles:
        mostrar_error("No se encontró Audacious, VLC ni Parole.")
        print("Instala uno de ellos; por ejemplo: sudo apt install audacious")
        return None

    predeterminado = "audacious" if "audacious" in disponibles else disponibles[0]
    if predeterminado != "audacious":
        mostrar_aviso("Audacious no está instalado; se usará " + REPRODUCTORES[predeterminado][0] + " por defecto.")

    print()
    print(pintar("Reproductor de audio", Color.BOLD + Color.MAGENTA))
    for indice, clave in enumerate(disponibles, start=1):
        nombre = REPRODUCTORES[clave][0]
        marca = " (predeterminado)" if clave == predeterminado else ""
        print(f"  {pintar(str(indice), Color.YELLOW)}. {nombre}{marca}")

    while True:
        entrada = input(pintar(f"Elige reproductor [{disponibles.index(predeterminado) + 1}]: ", Color.CYAN)).strip()
        if not entrada:
            return predeterminado
        try:
            seleccion = int(entrada)
            if 1 <= seleccion <= len(disponibles):
                return disponibles[seleccion - 1]
        except ValueError:
            pass
        mostrar_aviso("Selecciona uno de los reproductores indicados.")


def obtener_url_audio(video_id: str) -> str | None:
    comando = comando_yt_dlp() + [
        "--no-warnings", "--get-url", "-f", "bestaudio/best", url_video(video_id)
    ]
    try:
        resultado = subprocess.run(
            comando, capture_output=True, text=True,
            encoding="utf-8", errors="replace", check=True
        )
        urls = [linea.strip() for linea in resultado.stdout.splitlines() if linea.strip()]
        if not urls:
            mostrar_error("yt-dlp no devolvió una URL de audio.")
            return None
        return urls[0]
    except subprocess.CalledProcessError as exc:
        informar_error_yt_dlp(exc, "No se pudo obtener la URL directa del audio.")
        return None
    except OSError as exc:
        mostrar_error(f"No se pudo ejecutar yt-dlp: {exc}")
        return None


def reproducir_audio(url_media: str, reproductor: str) -> None:
    ejecutable = REPRODUCTORES[reproductor][1]
    nombre = REPRODUCTORES[reproductor][0]

    if reproductor == "audacious":
        comando = [ejecutable, "--play", url_media]
    elif reproductor == "vlc":
        comando = [ejecutable, "--play-and-exit", url_media]
    else:  # Parole
        comando = [ejecutable, url_media]

    try:
        subprocess.Popen(
            comando,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
        mostrar_ok(f"Audio enviado a {nombre}.")
    except OSError as exc:
        mostrar_error(f"No se pudo iniciar {nombre}: {exc}")


# -----------------------------------------------------------------------------
# Descargas
# -----------------------------------------------------------------------------

def descargar_media(video_id: str, formato: str = "mp4") -> None:
    url = url_video(video_id)

    if formato == "mp3":
        opciones = ["-x", "--audio-format", "mp3"]
        extension = "mp3"
        if not shutil.which("ffmpeg"):
            mostrar_aviso("La conversión a MP3 necesita FFmpeg; comprueba que esté instalado.")
    else:
        opciones = ["-f", "bestvideo[ext=mp4]+bestaudio[ext=m4a]/best[ext=mp4]/best"]
        extension = "mp4"
        if not shutil.which("ffmpeg"):
            mostrar_aviso("Para unir video y audio de alta calidad puede ser necesario FFmpeg.")

    try:
        titulo_cmd = comando_yt_dlp() + ["--no-warnings", "--get-title", url]
        resultado = subprocess.run(
            titulo_cmd, capture_output=True, text=True,
            encoding="utf-8", errors="replace", check=True
        )
        titulo = resultado.stdout.strip().splitlines()[0]
        titulo = re.sub(r"[^\w\-\. ]", "_", titulo, flags=re.UNICODE).strip(" .")
        if not titulo:
            titulo = f"youtube_{video_id}"
        nombre_archivo = f"{titulo}.{extension}"

        print(pintar(f"Descargando {extension.upper()}: {nombre_archivo}", Color.CYAN))
        comando = comando_yt_dlp() + ["-o", nombre_archivo] + opciones + [url]
        subprocess.run(comando, check=True)
        mostrar_ok(f"Descarga completada: {nombre_archivo}")

    except subprocess.CalledProcessError as exc:
        informar_error_yt_dlp(exc, "No se pudo completar la descarga.")
    except (OSError, IndexError) as exc:
        mostrar_error(f"Error al preparar la descarga: {exc}")


# -----------------------------------------------------------------------------
# Menú
# -----------------------------------------------------------------------------

def mostrar_menu() -> int | str:
    print()
    print(pintar("=" * 64, Color.BLUE))
    print(pintar("MENÚ PRINCIPAL", Color.BOLD + Color.WHITE))
    print(pintar("-" * 64, Color.BLUE))
    print(f"{pintar('1', Color.YELLOW)}. Buscar y reproducir audio")
    print(f"{pintar('2', Color.YELLOW)}. Buscar y descargar video MP4")
    print(f"{pintar('3', Color.YELLOW)}. Buscar y descargar audio MP3")
    print(f"{pintar('L', Color.GREEN)}. Limpiar terminal")
    print(f"{pintar('4', Color.YELLOW)}. Salir")
    print(pintar("=" * 64, Color.BLUE))

    while True:
        entrada = input(pintar("Selecciona una opción: ", Color.CYAN)).strip().lower()
        if entrada in {"l", "limpiar", "clear"}:
            limpiar_terminal()
            mostrar_presentacion()
            continue
        if entrada in {"1", "2", "3", "4"}:
            return int(entrada)
        mostrar_aviso("Opción no válida. Elige 1, 2, 3, 4 o L.")


def main() -> None:
    mostrar_presentacion()
    if not verificar_dependencias():
        sys.exit(1)

    while True:
        print()
        opcion = mostrar_menu()
        if opcion == 4:
            print(pintar("¡Hasta luego!", Color.GREEN))
            return

        entrada = input(pintar("Introduce un término de búsqueda o una URL de YouTube: ", Color.CYAN)).strip()
        if not entrada:
            mostrar_aviso("No has introducido ningún término ni URL.")
            continue

        video_id = obtener_video_id_desde_entrada(entrada)
        if not video_id:
            continue

        if opcion == 1:
            reproductor = elegir_reproductor()
            if reproductor:
                url_audio = obtener_url_audio(video_id)
                if url_audio:
                    reproducir_audio(url_audio, reproductor)
        elif opcion == 2:
            descargar_media(video_id, formato="mp4")
        elif opcion == 3:
            descargar_media(video_id, formato="mp3")


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\n" + pintar("Interrumpido por el usuario.", Color.YELLOW))
        sys.exit(130)
