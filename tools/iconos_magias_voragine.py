# ============================================================
#  iconos_magias_voragine.py -- LOS ICONOS DE LOS NODOS DE LA VORAGINE DE SOMBRA (11/12). Lo junta
#  tools/iconos_magias_pixel.py. La pieza de la magia: EL POZO, un remolino de noche (Z fondo, X morado, y el brillo
#  violeta del ojo) que se enrosca hacia el centro.
# ============================================================
import iconos_magias_brasa as B
import iconos_magias_estallido as SOL   # noqa: F401  (la noche Z y el morado X)

ENEMIGO_P = B.ENEMIGO_P
ENEMIGO_C = B.ENEMIGO_C
MAS = B.MAS


def pozo(L, cx, cy, r=3.2):
    """El pozo: disco de sombra con dos brazos en ESPIRAL (claros por fuera, morados al hundirse) y el centro de noche."""
    import math
    L.disco(cx, cy, r, 'k')
    for a0 in (0.0, 180.0):
        pasos = 40
        for k in range(pasos + 1):
            t = k / pasos
            a = math.radians(a0 + t * 300.0)
            rr = r * (0.95 - 0.8 * t)
            L.px(cx - 0.5 + rr * math.cos(a), cy - 0.5 + rr * math.sin(a), 'y' if t < 0.45 else 'X')
    L.px(cx - 0.5, cy - 0.5, 'Z')


def flecha(L, x0, y0, x1, y1):
    L.linea(x0, y0, x1, y1, ['y', 'X'])


# ------------------------------------------------------------------ A  POZO ESTRECHO
def _pozo_estrecho(L):   # mas pequeño y aprieta: el pozo chico y cuatro esquinas que aprietan hacia dentro
    pozo(L, 6, 6, 2.4)
    for x, y, dx, dy in ((1, 1, 1, 1), (10, 1, -1, 1), (1, 10, 1, -1), (10, 10, -1, -1)):
        L.px(x, y, 'X')
        L.px(x + dx, y, 'y')
        L.px(x, y + dy, 'y')


def _sin_fuerza(L):   # el Debil pega mas: el bicho saliendo del pozo con la flecha hacia abajo
    pozo(L, 4, 8, 2.8)
    L.filas(2, 1, ENEMIGO_P)
    flecha(L, 9.5, 1, 9.5, 6)
    L.px(8.5, 5, 'y')
    L.px(10.5, 5, 'y')


def _silencio(L):   # sin magias: el bicho y la boca tachada
    pozo(L, 3.6, 8.4, 2.6)
    L.filas(5, 1, ENEMIGO_P)
    L.linea(7, 6, 11, 10, ['y'])
    L.linea(11, 6, 7, 10, ['y'])


def _mas_vueltas(L):   # una vuelta mas: el pozo y la flecha que le da la vuelta
    pozo(L, 6, 6, 2.6)
    L.arco(6, 6, 4.6, 200, 480, ['X', 'y'], 2.0)
    L.px(2, 4, 'y')
    L.px(3, 3, 'y')


def _ni_el_nombre(L):   # se traga a uno y crece: el bicho que se deshace dentro del pozo, y el "+"
    pozo(L, 5, 7, 4.0)
    L.filas(3, 1, ["..r..", ".rrr.", "rRrRr"])
    L.filas(9, 0, MAS)


def _escupe(L):   # al cerrarse los escupe: el pozo y tres que salen despedidos
    pozo(L, 6, 7, 2.4)
    flecha(L, 6, 4, 6, 1)
    flecha(L, 3, 6, 1, 4)
    flecha(L, 9, 6, 11, 4)


def _se_traga_los_escudos(L):   # gasta los escudos al doble: el escudo roto cayendo dentro del pozo
    pozo(L, 6, 8.4, 3.0)
    L.filas(3, 0, [".lllll.", "lmlmlml", "lml.lm.", ".lm.m..", "..l.l.."])


# ------------------------------------------------------------------ B  DOS POZOS
def _dos_pozos(L):   # lo que entra por uno sale por el otro: dos pozos y el salto entre ellos
    pozo(L, 3, 8.4, 2.4)
    pozo(L, 9, 8.4, 2.4)
    L.arco(6, 6, 3.2, 200, 340, ['y', 'X'], 15.0)
    L.px(9, 4, 'y')


def _remolino_ancho(L):   # mas grande y tira mas fuerte: el pozo gordo y las esquinas hacia fuera
    pozo(L, 6, 6, 4.4)
    for x, y in ((0, 0), (11, 0), (0, 11), (11, 11)):
        L.px(x, y, 'y')


def _pozo_que_se_queda(L):   # sigue abierto: el pozo y las rayitas de los turnos que le quedan
    pozo(L, 5, 7, 3.2)
    for k in range(2):
        L.linea(10, 2 + k * 3, 10, 3 + k * 3, ['y'])
        L.px(11, 2 + k * 3, 'X')


VORAGINE = ("voragine_sombra", "Vorágine de sombra", [
    ("A  Pozo estrecho", [
        ("pozo_estrecho", "Pozo estrecho", _pozo_estrecho),
        ("sin_fuerza_a", "Sin fuerza", _sin_fuerza),
        ("silencio_a", "Silencio", _silencio),
        ("mas_vueltas", "Más vueltas", _mas_vueltas),
        ("ni_el_nombre", "Ni el nombre", _ni_el_nombre),
        ("escupe_a", "Escupe", _escupe),
        ("se_traga_los_escudos_a", "Se traga los escudos", _se_traga_los_escudos),
    ]),
    ("B  Dos pozos", [
        ("dos_pozos", "Dos pozos", _dos_pozos),
        ("remolino_ancho", "Remolino ancho", _remolino_ancho),
        ("pozo_que_se_queda", "Pozo que se queda", _pozo_que_se_queda),
    ]),
])
REPES_VORAGINE = {"sin_fuerza_b": "sin_fuerza_a", "silencio_b": "silencio_a", "escupe_b": "escupe_a",
                  "se_traga_los_escudos_b": "se_traga_los_escudos_a"}
