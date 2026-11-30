# -*- coding: utf-8 -*-
"""
tools/capturar_web.py (30/11): saca una pagina web ENTERA para mirar referencias (p. ej. la wiki de los estados de HSR, memoria
referencias-estados-hsr) sin que el jefe tenga que ir haciendo capturas a mano.

  python tools/capturar_web.py URL [carpeta_salida] [--ancho 1400] [--alto-trozo 2000] [--selector "table"]

Guarda en la carpeta (por defecto Escritorio/capturas_web/<nombre>):
  - pagina_01.png, pagina_02.png, ...: la pagina entera troceada en tiras de --alto-trozo pixeles (legibles al abrirlas)
  - texto.txt: todo el texto de la pagina (lo mas comodo para leer y apuntar)
  - con --selector, ademas elemento_01.png, ...: una captura por cada elemento que case (p. ej. cada tabla)
Usa Chromium SIN VENTANA (unos 200-400 MB mientras esta abierto; se cierra al acabar). Necesita:
  python -m pip install --user playwright && python -m playwright install chromium
"""
import argparse
import os
import re
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("url")
    ap.add_argument("salida", nargs="?", default="")
    ap.add_argument("--ancho", type=int, default=1400)
    ap.add_argument("--alto-trozo", dest="alto_trozo", type=int, default=2000)
    ap.add_argument("--selector", default="")
    ap.add_argument("--espera", type=int, default=2500, help="ms a esperar tras cargar (imagenes y tablas que llegan tarde)")
    a = ap.parse_args()

    nombre = re.sub(r"[^A-Za-z0-9_-]+", "_", a.url.split("://", 1)[-1]).strip("_")[:60]
    salida = Path(a.salida) if a.salida else Path(os.path.expanduser("~")) / "Desktop" / "capturas_web" / nombre
    salida.mkdir(parents=True, exist_ok=True)

    with sync_playwright() as p:
        nav = p.chromium.launch()
        pag = nav.new_page(viewport={"width": a.ancho, "height": 1000})
        pag.goto(a.url, wait_until="domcontentloaded", timeout=60000)
        # bajar poco a poco para que carguen las imagenes perezosas
        alto = pag.evaluate("document.body.scrollHeight")
        y = 0
        while y < alto:
            pag.evaluate("y => window.scrollTo(0, y)", y)
            pag.wait_for_timeout(150)
            y += 900
            alto = pag.evaluate("document.body.scrollHeight")
        pag.evaluate("window.scrollTo(0, 0)")
        pag.wait_for_timeout(a.espera)

        (salida / "texto.txt").write_text(pag.inner_text("body"), encoding="utf-8")

        alto = pag.evaluate("document.body.scrollHeight")
        n = 0
        for y in range(0, alto, a.alto_trozo):
            n += 1
            h = min(a.alto_trozo, alto - y)
            pag.screenshot(path=str(salida / ("pagina_%02d.png" % n)), full_page=True,
                           clip={"x": 0, "y": y, "width": a.ancho, "height": h})
        m = 0
        if a.selector:
            for el in pag.query_selector_all(a.selector):
                if not el.is_visible():
                    continue
                m += 1
                el.screenshot(path=str(salida / ("elemento_%02d.png" % m)))
        nav.close()
    print("%s: %d trozos de pagina, %d elementos, texto.txt" % (salida, n, m))


if __name__ == "__main__":
    sys.exit(main())
