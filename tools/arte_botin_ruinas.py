# ============================================================
# EL PAQUETE SELLADO DE LAS RUINAS (fase 6d, 09/12): el icono del "Botin de las ruinas" en la bolsa.
# Un fardo de tela atado con dos correas en cruz y un sello de cera roja en el nudo. 32x32, contorno negro UNA vez y por fuera.
#   python tools/arte_botin_ruinas.py            -> la lamina en material/mazmorra/ruinas/botin_ruinas.png (x8, para mirar)
#   python tools/arte_botin_ruinas.py --hornear  -> ademas assets/sprites/equipo/herramienta/botin_ruinas.png (el icono)
# Lo lee scripts/ui/sprites_objeto/encargos_dibujo.gd (como el farol: PNG fijo, no se tiñe).
# ============================================================
import os
import sys

from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N = 32
NEGRO = (20, 14, 12, 255)
TELA = [(92, 60, 36, 255), (128, 88, 52, 255), (160, 116, 70, 255), (190, 148, 96, 255)]   # sombra .. brillo
CORREA = [(54, 34, 22, 255), (82, 54, 34, 255), (108, 74, 46, 255)]
CERA = [(110, 20, 24, 255), (168, 36, 36, 255), (214, 74, 64, 255)]


def dentro_fardo(x, y):
    # el cuerpo del saco: redondo y caido, mas ancho abajo
    cx, cy = 15.5, 20.0
    dx, dy = (x - cx) / 11.5, (y - cy) / 8.5
    if dx * dx + dy * dy <= 1.0 and y <= 28:
        return True
    # el cuello, estrecho, donde va atado
    if 10 <= y <= 13 and 13 <= x <= 18:
        return True
    # la boca del saco por encima del nudo: se abre en abanico, con el borde mellado
    if 4 <= y <= 9:
        ancho = 2 + (9 - y)   # mas ancha arriba
        if 15.5 - ancho <= x + 0.5 <= 15.5 + ancho + 1:
            return not (y == 4 and x % 3 == 0)
    return False


def dibujar():
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = img.load()
    for y in range(N):
        for x in range(N):
            if not dentro_fardo(x, y):
                continue
            # luz de arriba a la izquierda
            luz = 1.0 - ((x - 10) ** 2 + (y - 14) ** 2) ** 0.5 / 15.0
            i = 3 if luz > 0.72 else 2 if luz > 0.40 else 1 if luz > 0.10 else 0
            px[x, y] = TELA[i]
    # pliegues que bajan del cuello
    for y in range(14, 26):
        for x0, paso in ((12, -1), (19, 1)):
            x = x0 + (y - 14) // 4 * paso
            if px[x, y][3]:
                px[x, y] = TELA[0]
    # la boca: el hueco oscuro de dentro
    for x in range(13, 19):
        px[x, 5] = TELA[0]
    # la cuerda del cuello, dando la vuelta
    for x in range(12, 20):
        px[x, 11] = CORREA[2]
        px[x, 12] = CORREA[0]
    # la correa del cuerpo
    for x in range(N):
        for y in (21, 22):
            if px[x, y][3]:
                px[x, y] = CORREA[2] if y == 21 else CORREA[0]
    # el sello de cera, colgando del nudo
    for y in range(11, 19):
        for x in range(17, 25):
            d = ((x - 20.5) ** 2 + (y - 15.0) ** 2) ** 0.5
            if d <= 2.9:
                px[x, y] = CERA[2] if (x < 20 and y < 15) else CERA[1] if d < 1.9 else CERA[0]
    px[19, 13] = CORREA[1]
    # contorno negro UNA vez y por fuera
    lleno = [[px[x, y][3] > 0 for x in range(N)] for y in range(N)]
    for y in range(N):
        for x in range(N):
            if lleno[y][x]:
                continue
            for ddx, ddy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + ddx, y + ddy
                if 0 <= xx < N and 0 <= yy < N and lleno[yy][xx]:
                    px[x, y] = NEGRO
                    break
    return img


def main():
    img = dibujar()
    salida = os.path.join(RAIZ, "material", "mazmorra", "ruinas")
    os.makedirs(salida, exist_ok=True)
    img.resize((N * 8, N * 8), Image.NEAREST).save(os.path.join(salida, "botin_ruinas.png"))
    if "--hornear" in sys.argv:
        img.save(os.path.join(RAIZ, "assets", "sprites", "equipo", "herramienta", "botin_ruinas.png"))
    print("botin_ruinas listo")


if __name__ == "__main__":
    main()
