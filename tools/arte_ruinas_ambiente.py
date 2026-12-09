# AMBIENTE DE LAS RUINAS (09/12, fase 3b de las zonas secretas; el jefe: "hay que meter los objetos de ambiente cerca de
# las entradas y dentro para que no este muerto el sitio"). Ideas a pixel gordo (1 celda = 16 px de arte), en los tres
# estilos de tools/arte_ruinas_ideas.py (A ladrillo gris azulado, B arenisca, C viejo con musgo):
#   DENTRO, GRANDES (chocarian): columna entera, columna rota, pedestal con la estatua rota, brasero apagado
#   DENTRO, SUELTOS (se pisan): tambor de columna caido, vasija rota, escombros
#   DE PARED: estandarte rasgado, grilletes con su calavera
#   EN LA ENTRADA (por fuera, en la cueva): ladrillos sueltos (la pista de que detras hay algo)
# Sale la lamina material/mazmorra/ruinas/ambiente_ruinas.png (x3): por estilo, una tira de muro y suelo con todo puesto.
#   py -3.14 tools/arte_ruinas_ambiente.py
import math
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_recolectables_ideas as B  # noqa: E402
import arte_ruinas_ideas as R  # noqa: E402

CERAMICA = B.rampa("#2a160f", "#4a2618", "#6e3a22", "#94532f", "#b87242", "#d69663")
HIERRO = B.rampa("#121216", "#1f1f26", "#2f2f39", "#45454f", "#62626c")
HUESO = B.rampa("#4a4438", "#6e6655", "#958b74", "#bdb296", "#e0d6bb")
CENIZA = B.rampa("#1a1716", "#2b2725", "#3f3a37", "#57514c")
TELA = {"A": B.rampa("#10162a", "#1a2544", "#263763", "#344b85", "#4863a6"),
        "B": B.rampa("#2a0e0c", "#4a1714", "#6e221c", "#922f25", "#b24333"),
        "C": B.rampa("#0f1a12", "#18291c", "#223a27", "#2f4f34", "#3f6644")}


# ---- EN 3/4 (09/12, el jefe: "parecen planos, no tienen la perspectiva 3/4, cortan recto"): todo lo redondo enseña su
# TAPA (una elipse de alto la mitad de su ancho) y su base se curva hacia abajo; lo cuadrado, su cara de arriba.
ELIPSE = 0.5


def _cilindro(L, cx, ytop, ybot, r, ramp, rnd, claro=0.75, tambores=0, acanalado=False):
    """El cuerpo de un cilindro de pie: de la tapa (centrada en ytop) a la base (centrada en ybot), con la curva de abajo
    y la luz a la izquierda. Sin la tapa (la pone quien llama). acanalado: las ACANALADURAS de la columna de la cueva
    (tools/arte_ambiente_ideas.py, columna_rota): una raya de luz cada 4 px y mas contraste de luz a sombra."""
    ry = r * ELIPSE
    for x in range(int(cx - r), int(cx + r) + 1):
        u = (x + 0.5 - cx) / r
        if abs(u) > 1.0:
            continue
        curva = ry * math.sqrt(max(0.0, 1 - u * u))
        for y in range(int(ytop), int(ybot + curva) + 1):
            tt = claro - (0.75 if acanalado else 0.55) * (u + 1) / 2 + (rnd.random() - 0.5) * 0.06
            if acanalado and (x - int(cx - r)) % 4 == 1:
                tt += 0.15
            if tambores and int(y - curva - ytop) % tambores == 0 and ytop + 4 < y - curva < ybot - 4:
                tt -= 0.22
            L.px(x, y, B.tono(ramp, tt))


def _tapa(L, cx, cy, r, ramp, t, rnd=None, rota=False):
    """La tapa en elipse; rota = la cara rota de una columna: dentada y con grano."""
    ry = r * ELIPSE
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - r), int(cx + r) + 1):
            d = ((x + 0.5 - cx) / r) ** 2 + ((y + 0.5 - cy) / ry) ** 2
            if d > 1.0:
                continue
            tt = t - 0.15 * d
            if rota:
                tt += (rnd.random() - 0.5) * 0.25 - (0.2 if math.sin(x * 2.3 + y * 1.7) > 0.6 else 0)
            L.px(x, y, B.tono(ramp, tt))


def _caja(L, x, y, w, frente, arriba, ramp, rnd, borde=False):
    """Un bloque en 3/4 (un ladrillo, un sillar): su cara de arriba ('arriba' px, clara) y la de delante ('frente', mas
    oscura), con la arista de en medio marcada. (x, y) = la esquina de arriba a la izquierda."""
    for yy in range(y, y + arriba + frente):
        for xx in range(x, x + w):
            if yy < y + arriba:
                tt = 0.85 - (yy - y) * 0.03
            else:
                tt = 0.5 - (yy - y - arriba) / max(1, frente) * 0.15 - (0.1 if xx == x + w - 1 else 0.0)
                if yy == y + arriba:
                    tt += 0.12                      # la arista
            filo = borde and (xx in (x, x + w - 1) or yy in (y, y + arriba + frente - 1))
            L.px(xx, yy, R.CONTORNO if filo else B.tono(ramp, tt + (rnd.random() - 0.5) * 0.05))


def columna(clave, rota):
    v = R.VERSIONES[clave]
    rnd = random.Random(5 + ord(clave) + (100 if rota else 0))
    ramp = v["piedra"]
    w, h = 24, 60
    L = B.Lienzo(w, h)
    cx = w / 2
    base = h - 6
    # la basa: un cilindro bajo y ancho
    _cilindro(L, cx, base - 4, base, 9, ramp, rnd, 0.7)
    _tapa(L, cx, base - 4, 9, ramp, 0.72)
    alto = 22 if rota else 40
    arriba = base - 4 - alto
    _cilindro(L, cx, arriba, base - 4, 5.5, ramp, rnd, 0.95, tambores=9, acanalado=True)
    if rota:
        # la rotura como la de la cueva: partida en diagonal y dentada, con su filo de luz; por delante se ve la cara rota
        # (en elipse, 3/4)
        r = 5.5
        for x in range(int(cx - r), int(cx + r) + 1):
            u = (x + 0.5 - cx) / r
            if abs(u) > 1.0:
                continue
            pico = int((cx + r - x) * 0.8 + abs(math.sin(x * 1.7)) * 2)   # partida en DIAGONAL, mas alta a la izquierda
            atras = arriba - r * ELIPSE * math.sqrt(max(0.0, 1 - u * u))
            for y in range(int(atras) - pico, int(arriba) + 1):
                tt = 0.95 - 0.75 * (u + 1) / 2 + (0.15 if (x - int(cx - r)) % 4 == 1 else 0.0)
                L.px(x, y, B.tono(ramp, tt))
            L.px(x, int(atras) - pico, ramp[-1])          # el filo
        _tapa(L, cx, arriba, r, ramp, 0.85, rnd, rota=True)
    else:
        # el capitel: un dado cuadrado con su cara de arriba
        for y in range(arriba - 6, arriba + 1):
            for x in range(int(cx - 8), int(cx + 8)):
                cara_arriba = y < arriba - 2
                tt = 0.9 if cara_arriba else 0.6 - (x - cx + 8) / 16 * 0.25
                L.px(x, y, B.tono(ramp, tt + (rnd.random() - 0.5) * 0.05))
    if v["musgo"]:
        for _ in range(int(14 * v["musgo"])):
            L.px(int(cx - 8 + rnd.randrange(0, 17)), base - 2 + rnd.randrange(0, 6), B.tono(R.MUSGO, 0.6))
    L.contorno()
    return L


def tambor(clave):
    """Un tambor de columna caido de lado: un cilindro tumbado, con su cara redonda a la derecha."""
    v = R.VERSIONES[clave]
    rnd = random.Random(41 + ord(clave))
    L = B.Lienzo(30, 16)
    for y in range(3, 15):
        u = (y - 3) / 11.0
        for x in range(2, 22):
            t = (0.9 if u < 0.35 else 0.62 - 0.35 * u) + (rnd.random() - 0.5) * 0.08   # 3/4: su lomo de arriba, al sol
            if (y - 3) % 3 == 0:
                t += 0.12                                   # las acanaladuras a lo largo (como el de la cueva)
            L.px(x, y, B.tono(v["piedra"], t))
    for y in range(3, 15):                                  # la cara: una elipse mas clara
        for x in range(19, 26):
            if ((x - 22.0) / 2.6) ** 2 + ((y - 8.5) / 6.0) ** 2 <= 1.0:
                L.px(x, y, B.tono(v["piedra"], 0.62 + (rnd.random() - 0.5) * 0.1))
    if v["musgo"]:
        for _ in range(8):
            L.px(rnd.randrange(3, 20), rnd.randrange(3, 6), B.tono(R.MUSGO, 0.6))
    L.contorno()
    return L


def vasija(clave):
    """Un anfora de pie con la boca rota (en elipse, vista desde arriba: oscura por dentro) y sus tiestos al lado."""
    rnd = random.Random(52 + ord(clave))
    L = B.Lienzo(24, 26)
    cx = 10
    for y in range(6, 24):   # el perfil: cuello estrecho, panza, pie
        rel = (y - 6) / 18
        r = 3.0 if rel < 0.15 else 3 + 4.5 * math.sin(min(1.0, (rel - 0.15) / 0.8) * math.pi) ** 0.8
        r = max(r, 2.5)
        for x in range(int(cx - r), int(cx + r) + 1):
            u = (x + 0.5 - cx) / r
            if abs(u) <= 1.0:
                L.px(x, y, B.tono(CERAMICA, 0.78 - 0.5 * (u + 1) / 2 - rel * 0.1))
    _tapa(L, cx, 6, 3.5, CERAMICA, 0.7)          # el labio
    _tapa(L, cx, 6, 2.2, CERAMICA, 0.05)         # la boca, oscura
    for x, y in ((cx + 2, 5), (cx + 3, 6)):      # el labio desportillado
        L.px(x, y, (0, 0, 0, 0))
    for y in range(10, 14):                      # las asas
        L.px(cx - 5, y, B.tono(CERAMICA, 0.55))
        L.px(cx + 5, y, B.tono(CERAMICA, 0.4))
    for _ in range(4):                           # tiestos en el suelo, con su cara de arriba clara
        x, y = rnd.randrange(16, 22), rnd.randrange(19, 25)
        L.px(x, y, B.tono(CERAMICA, 0.75))
        L.px(x + 1, y, B.tono(CERAMICA, 0.6))
        L.px(x, y + 1, B.tono(CERAMICA, 0.35))
    L.contorno()
    return L


def brasero(clave):
    """Un brasero de hierro apagado de tres patas: el cuenco visto desde arriba (su borde en elipse y la ceniza dentro)."""
    rnd = random.Random(63 + ord(clave))
    L = B.Lienzo(24, 28)
    cx = 12
    for px_, dx in ((6, -1), (12, 0), (18, 1)):   # las patas (la de en medio, delante: mas larga)
        largo = 26 if dx == 0 else 23
        for y in range(10, largo):
            L.px(px_ + (dx if y > largo - 4 else 0), y, B.tono(HIERRO, 0.5 if dx <= 0 else 0.35))
    for y in range(6, 14):                         # la panza del cuenco, por fuera
        r = 9.5 - (y - 6) * 0.8
        for x in range(int(cx - r), int(cx + r) + 1):
            u = (x + 0.5 - cx) / r
            L.px(x, y, B.tono(HIERRO, 0.65 - 0.45 * (u + 1) / 2))
    _tapa(L, cx, 6, 9.5, HIERRO, 0.85)             # el borde
    _tapa(L, cx, 6.3, 8, CENIZA, 0.5, rnd, rota=True)   # la ceniza
    for _ in range(3):                             # algun tizon
        L.px(cx - 4 + rnd.randrange(0, 9), 5 + rnd.randrange(0, 3), B.tono(HIERRO, 0.15))
    L.contorno()
    return L


def estandarte(clave):
    """Un estandarte rasgado colgando del muro, del color del estilo, con su barra."""
    rnd = random.Random(74 + ord(clave))
    tela = TELA[clave]
    L = B.Lienzo(18, 34)
    for x in range(1, 17):
        L.px(x, 2, B.tono(HIERRO, 0.7))
        L.px(x, 3, B.tono(HIERRO, 0.4))
    cortes = [26 + int(4 * math.sin(x * 1.7)) - rnd.randrange(0, 6) for x in range(18)]
    for x in range(3, 15):
        for y in range(4, cortes[x]):
            t = 0.7 - (y - 4) / 30 * 0.4 + (0.12 if x % 4 == 1 else 0.0)   # pliegues
            if rnd.random() < 0.04 + R.VERSIONES[clave]["viejo"] * 0.2:
                continue                                    # agujeros
            L.px(x, y, B.tono(tela, t))
    for y in range(9, 17):                                  # el emblema, un rombo desvaido
        w = 4 - abs(y - 13)
        for x in range(9 - w, 9 + w):
            L.px(x, y, B.tono(HUESO, 0.35))
    L.contorno()
    return L


def grilletes(clave):
    """Dos grilletes colgando del muro con su cadena; debajo, en el suelo, la calavera."""
    rnd = random.Random(85 + ord(clave))
    L = B.Lienzo(24, 30)
    for cx in (6, 17):
        L.px(cx, 2, B.tono(HIERRO, 0.8))                    # la argolla en el muro
        for y in range(3, 14):                              # la cadena: eslabones alternos
            L.px(cx + (y % 2), y, B.tono(HIERRO, 0.55 if y % 2 else 0.75))
        for y in range(14, 18):                             # el grillete abierto
            L.px(cx - 2, y, B.tono(HIERRO, 0.6))
            L.px(cx + 2, y, B.tono(HIERRO, 0.5))
        for x in range(cx - 2, cx + 3):
            L.px(x, 18, B.tono(HIERRO, 0.45))
    for y in range(21, 28):                                 # la calavera
        for x in range(8, 16):
            if ((x - 11.5) / 4.0) ** 2 + ((y - 24) / 3.6) ** 2 <= 1.0:
                L.px(x, y, B.tono(HUESO, 0.8 - (y - 21) / 7 * 0.4))
    for x, y in ((10, 24), (13, 24), (11, 26), (12, 26)):   # ojos y dientes
        L.px(x, y, B.tono(HUESO, 0.05))
    for _ in range(3):                                      # algun hueso suelto
        x, y = rnd.randrange(2, 20), rnd.randrange(26, 29)
        L.px(x, y, B.tono(HUESO, 0.7))
        L.px(x + 1, y, B.tono(HUESO, 0.6))
    L.contorno()
    return L


def pedestal(clave):
    """Un pedestal (con su cara de arriba, en 3/4) con lo que queda de la estatua: los pies y el arranque de las piernas."""
    v = R.VERSIONES[clave]
    rnd = random.Random(96 + ord(clave))
    L = B.Lienzo(26, 44)
    x0, x1 = 3, 23
    arriba, cara, abajo = 22, 30, 42      # la cara de arriba de 'arriba' a 'cara'; la de delante hasta 'abajo'
    for y in range(arriba, abajo):
        for x in range(x0, x1):
            if y < cara:
                tt = 0.88 - (y - arriba) / 8 * 0.1
            else:
                tt = 0.6 - (x - x0) / (x1 - x0) * 0.2 - (0.12 if y == cara else 0.0) - (0.1 if y > abajo - 3 else 0.0)
            L.px(x, y, B.tono(v["piedra"], tt + (rnd.random() - 0.5) * 0.05))
    for cx in (9.0, 17.0):                 # los pies (sobre la cara de arriba) y las piernas rotas
        pie = 27
        for y in range(pie - 1, pie + 2):
            for x in range(int(cx - 2), int(cx + 4)):
                L.px(x, y, B.tono(v["piedra"], 0.7))
        top = pie - 10 - rnd.randrange(0, 6)
        _cilindro(L, cx, top, pie - 1, 3.2, v["piedra"], rnd, 0.82)
        _tapa(L, cx, top, 3.2, v["piedra"], 0.92, rnd, rota=True)
    if v["musgo"]:
        for _ in range(10):
            L.px(rnd.randrange(x0, x1), rnd.randrange(cara + 4, abajo), B.tono(R.MUSGO, 0.6))
    L.contorno()
    return L


def _trozo(L, x, y, w, frente, arriba, ramp, rnd, roto=True):
    """Un TROZO de ladrillo en 3/4 (09/12, el jefe: "son literalmente cuadrados y ya, feos"): su cara de arriba clara y
    la de delante mas oscura, pero roto: las esquinas mordidas, un extremo partido a dientes, a veces algo torcido (las
    filas corridas un pixel), una raja en la cara y poros. Sus cantos en oscuro de su piedra (el negro, por fuera y una
    sola vez: L.contorno de la pieza)."""
    alto = arriba + frente
    # la forma: por fila, donde empieza y acaba (en pixeles del trozo)
    ini = [0] * alto
    fin = [w] * alto
    if roto:
        for esq in range(4):                      # esquinas mordidas
            if rnd.random() < 0.7:
                n = rnd.randint(1, 3)
                filas = range(0, n) if esq < 2 else range(alto - n, alto)
                for k, f in enumerate(filas):
                    m = n - k if esq < 2 else k + 1
                    if esq % 2 == 0:
                        ini[f] = max(ini[f], m)
                    else:
                        fin[f] = min(fin[f], w - m)
        if rnd.random() < 0.6:                    # un extremo partido a dientes
            lado = rnd.random() < 0.5
            for f in range(alto):
                d = rnd.randint(0, 2)
                if lado:
                    ini[f] = max(ini[f], d)
                else:
                    fin[f] = min(fin[f], w - d)
    corre = rnd.choice((0, 0, 1, -1))             # torcido: cada 3 filas, un pixel
    raja = rnd.randint(2, max(2, w - 3)) if roto and rnd.random() < 0.6 else -1
    for f in range(alto):
        dx = (f // 3) * corre
        for c in range(ini[f], fin[f]):
            xx, yy = x + c + dx, y + f
            if f < arriba:
                tt = 0.86 - f * 0.04
            else:
                tt = 0.52 - (f - arriba) / max(1, frente) * 0.16 - (0.08 if c >= fin[f] - 1 else 0.0)
                if f == arriba:
                    tt += 0.1                     # la arista
                if c == raja + (f - arriba) // 2:
                    tt -= 0.3                     # la raja, bajando en diagonal
            tt += (rnd.random() - 0.5) * 0.07
            if rnd.random() < 0.05:
                tt -= 0.15                        # poros
            # (09/12, el jefe: "les estas poniendo doble el borde negro") SIN negro propio: el contorno negro lo pone una
            # vez, por fuera, la pieza entera (L.contorno). Los cantos del trozo, en oscuro de su piedra: asi se separa
            # del que tiene detras sin engordar la raya.
            canto = c == ini[f] or c == fin[f] - 1 or f == alto - 1
            L.px(xx, yy, B.tono(ramp, 0.12) if canto else B.tono(ramp, tt))


# (09/12, el jefe: "mira los que hicimos ayer nuevos para la mazmorra y basate en ellos") los ladrillos y escombros como
# los escombros de sillar de tools/arte_ambiente_ideas.py: bloques con su cara de arriba clara (2 filas), el lado en
# degradado de luz y una mella; mezclados con cascotes de piedra (B.roca_grumo); el contorno UNA vez, al final.
def _sillar(L, x0, y0, w, h, ramp, rnd):
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            cara_arriba = y < y0 + 2
            ilum = 0.9 if cara_arriba else 0.55 - (x - x0) / w * 0.3
            L.px(x, y, B.tono(ramp, ilum + (rnd.random() - 0.5) * 0.08))
    L.px(x0 + rnd.randint(1, max(1, w - 2)), y0 + rnd.randint(2, max(2, h - 1)), ramp[0])   # una mella


def ladrillos_sueltos(clave):
    """Dos o tres ladrillos del estilo tirados delante del tapon, y unas migas de piedra."""
    v = R.VERSIONES[clave]
    rnd = random.Random(107 + ord(clave))
    bh, bw = v["ladrillo"]
    L = B.Lienzo(40, 18)
    p = v["piedra"]
    _sillar(L, 3, 8, bw, bh + 1, p, rnd)
    _sillar(L, 5 + bw + rnd.randint(1, 3), 9, max(5, bw * 2 // 3), bh, p, rnd)
    if bw < 14:
        _sillar(L, 8 + bw * 2, 6, max(4, bw // 2), bh, p, rnd)
    for _ in range(3):
        B.roca_grumo(L, rnd.uniform(4, 36), rnd.uniform(13, 15), 1.6, 1.2, rnd, 0.3, p)
    L.contorno()
    return L


def escombros(clave):
    """Un monton: sillares del estilo (los grandes abajo, uno encima) y cascotes de piedra entre ellos."""
    v = R.VERSIONES[clave]
    rnd = random.Random(9 + ord(clave))
    bh, bw = v["ladrillo"]
    p = v["piedra"]
    L = B.Lienzo(40, 24)
    B.roca_grumo(L, 30, 16, 4.5, 3.2, rnd, 0.25, p)                  # cascote de detras
    _sillar(L, 4, 13, bw, bh + 2, p, rnd)
    _sillar(L, 5 + bw, 14, max(6, bw - 2), bh + 1, p, rnd)
    _sillar(L, 8, 8, max(6, bw - 3), bh, p, rnd)                       # el de encima
    B.roca_grumo(L, 7 + bw * 2 - 2, 19, 3, 2.2, rnd, 0.3, p)
    B.roca_grumo(L, 3, 20, 1.8, 1.4, rnd, 0.3, p)
    L.contorno()
    return L


def _pegar(fondo, L, x, y):
    im = Image.fromarray(L.p, "RGBA")
    fondo.alpha_composite(im, (x, y - im.height))   # (x, y) = la esquina de abajo a la izquierda


def tira(clave):
    """Un trozo de ruina: arriba el muro con su cara de ladrillo, abajo el suelo de losas, y todo puesto encima. A la
    derecha, la cueva con los ladrillos sueltos delante de la pared."""
    v = R.VERSIONES[clave]
    rnd = random.Random(7)
    W, H = 26 * R.CEL, 7 * R.CEL
    L = B.Lienzo(W, H)
    cueva = 20 * R.CEL
    R._ladrillos(L, 0, 0, cueva, 2 * R.CEL, v, rnd)
    R._losas(L, 0, 2 * R.CEL, cueva, H - 2 * R.CEL, v, rnd)
    for y in range(H):                                       # la cueva: roca arriba, suelo abajo
        for x in range(cueva, W):
            n = math.sin(x * 0.37 + y * 0.21) + math.sin(x * 0.11 - y * 0.43)
            if y < 2 * R.CEL + int(3 * math.sin(x * 0.2)):
                L.px(x, y, B.tono(B.ROCA, 0.45 + n * 0.1))
            else:
                L.px(x, y, B.tono(B.ROCA, 0.18 + n * 0.04))
    fondo = Image.fromarray(L.p, "RGBA")
    pared = 2 * R.CEL
    _pegar(fondo, estandarte(clave), 2 * R.CEL, pared + 4)
    _pegar(fondo, grilletes(clave), 13 * R.CEL, pared + 10)
    _pegar(fondo, columna(clave, False), 1 * R.CEL, 5 * R.CEL)
    _pegar(fondo, pedestal(clave), 4 * R.CEL, 5 * R.CEL + 4)
    _pegar(fondo, brasero(clave), 7 * R.CEL, 4 * R.CEL + 8)
    _pegar(fondo, columna(clave, True), 9 * R.CEL + 8, 5 * R.CEL)
    _pegar(fondo, tambor(clave), 11 * R.CEL, 6 * R.CEL + 4)
    _pegar(fondo, vasija(clave), 15 * R.CEL, 4 * R.CEL + 8)
    _pegar(fondo, escombros(clave), 16 * R.CEL, 6 * R.CEL + 10)
    _pegar(fondo, ladrillos_sueltos(clave), 21 * R.CEL, 4 * R.CEL)
    return fondo


def main():
    os.makedirs(R.SALIDA, exist_ok=True)
    tiras = [tira(k) for k in R.VERSIONES]
    sep = 6
    out = Image.new("RGBA", (tiras[0].width, sum(t.height for t in tiras) + sep * 2), (12, 12, 14, 255))
    y = 0
    for t in tiras:
        out.alpha_composite(t, (0, y))
        y += t.height + sep
    out = out.resize((out.width * 3, out.height * 3), Image.NEAREST)
    ruta = os.path.join(R.SALIDA, "ambiente_ruinas.png")
    out.save(ruta)
    print("hecho:", ruta)


if __name__ == "__main__":
    main()
