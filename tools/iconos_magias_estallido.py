# ============================================================
#  iconos_magias_estallido.py -- LOS ICONOS DE LOS NODOS DEL ESTALLIDO SOLAR (11/12). Lo junta tools/iconos_magias_pixel.py.
#  La pieza de la magia: EL SOL con su corona (la luz dorada de la Luz restauradora: 5 brillo, 6 claro, 7 oro, 8 sombra)
#  y, para la rama de la luna, la LUNA LLENA (M claro, L medio, J sombra) y el ECLIPSE (Z noche, X morado).
# ============================================================
import iconos_magias_brasa as B   # noqa: F401  (los fuegos 9 0 # $)
import iconos_magias_andanada as AN
import iconos_magias_luz as LZ   # noqa: F401  (la luz dorada 5 6 7 8)
import iconos_habilidades_pixel as base

base.PAL.update({
    'M': (232, 240, 255), 'L': (160, 182, 236), 'J': (92, 104, 172),   # la LUNA
    'Z': (30, 22, 54), 'X': (86, 58, 138),                              # el ECLIPSE
})
ENEMIGO_P = B.ENEMIGO_P
ENEMIGO_C = B.ENEMIGO_C
MAS = B.MAS


def sol(L, cx, cy, r=2.4, rayos=True):
    """El sol: disco de oro con su luz arriba a la izquierda y la corona de rayos cortos."""
    if rayos:
        import math
        for a in range(0, 360, 45):   # un pixel por rayo, separado del disco
            L.px(cx + (r + 1.5) * math.cos(math.radians(a)), cy + (r + 1.5) * math.sin(math.radians(a)), '6')
    L.disco(cx, cy, r, '7', luz='6', sombra='8')
    L.px(cx - r * 0.45, cy - r * 0.45, '5')


def rayo(L, x0, y0, x1, y1):
    L.linea(x0, y0, x1, y1, ['6', '7'])


# ------------------------------------------------------------------ A  ESTALLIDO
def _sol_concentrado(L):   # radio mas pequeño, pega mas: el sol pequeño y cuatro esquinas que aprietan hacia dentro
    sol(L, 6, 6, 1.8, rayos=False)
    for x, y, dx, dy in ((1, 1, 1, 1), (10, 1, -1, 1), (1, 10, 1, -1), (10, 10, -1, -1)):
        L.px(x, y, '7')
        L.px(x + dx, y, '6')
        L.px(x, y + dy, '6')


def _corazon_del_sol(L):   # el del centro se lleva otro golpe: el sol y dos rayos sobre el mismo bicho
    sol(L, 6, 2.6, 2.0)
    rayo(L, 4, 5, 4, 7)
    rayo(L, 8, 5, 8, 7)
    L.filas(4, 8, ENEMIGO_P)


def _sol_abrasador(L):   # el Vulnerable entra mas: el bicho con grietas rojas bajo el sol
    sol(L, 6, 2.6, 2.0)
    L.filas(3, 7, ["...r...", ".rrrrr.", "rr#rrrr", "rrr#rrR", ".rrrr#."])


def _amanecer_lleno(L):   # si pilla a 3 o mas: el sol sobre tres bichos y el "+"
    sol(L, 6, 2.6, 2.0)
    L.filas(0, 9, ENEMIGO_C)
    L.filas(4, 8, ENEMIGO_C)
    L.filas(8, 9, ENEMIGO_C)
    L.filas(9, 4, MAS)


def _contra_la_oscuridad(L):   # +30 % a los de oscuridad: el sol que le da a una sombra morada
    sol(L, 3, 3, 2.2)
    rayo(L, 5, 5, 7, 7)
    L.filas(6, 7, ["..XX..", ".XZZX.", "XZZZZX", "XZXZXZ", ".Z.Z.Z"])


def _mas_alcance(L):   # el sol nace mas lejos: el sol a lo lejos y la regla
    sol(L, 8, 4, 2.0)
    AN.regla(L, 10)


def _sol_mas_grande(L):   # radio x1,25: el sol grande con flechitas hacia fuera
    sol(L, 6, 6, 3.0, rayos=False)
    for x, y in ((0, 0), (11, 0), (0, 11), (11, 11)):
        L.px(x, y, '6')
    L.px(1, 1, '7')
    L.px(10, 1, '7')
    L.px(1, 10, '7')
    L.px(10, 10, '7')


# ------------------------------------------------------------------ B  SEGUNDO AMANECER
def _segundo_amanecer(L):   # el sol se queda en el cielo sobre su circulo: el sol arriba y el aro del suelo
    sol(L, 6, 3, 2.2)
    LZ.elipse(L, 6, 9.5, 5, 1.6, ['7', '6'])


def _quemadura_solar(L):   # cargas que queman: el bicho con llamitas bajo el sol
    sol(L, 3, 2.6, 2.0)
    L.filas(5, 8, ENEMIGO_P)
    L.filas(9, 3, B.LLAMA_C)
    L.filas(5, 4, B.LLAMA_C)


def _sol_que_crece(L):   # x1 -> x1,3 -> x1,6: tres soles cada vez mayores
    sol(L, 1.6, 9, 1.2, rayos=False)
    sol(L, 5, 7.4, 1.7, rayos=False)
    sol(L, 9, 4.6, 2.4, rayos=False)


def _luna_de_mediodia(L):   # la luna tapa el sol: el eclipse con su anillo de fuego y la luna que entra
    L.arco(5, 6, 4.0, 0, 360, ['6', '7'])
    L.disco(5, 6, 3.2, 'Z', sombra='X')
    L.disco(9.4, 3.0, 2.0, 'L', luz='M', sombra='J')


def _sol_que_cura(L):   # cura mas y quita un mal: el sol y el corazon
    sol(L, 3.2, 3.2, 2.0)
    L.filas(5, 5, ["rr.rr", "rRrrr", "rrrrr", ".rrr.", "..r.."])


SOL = ("estallido_solar", "Estallido solar", [
    ("A  Estallido", [
        ("sol_concentrado", "Sol concentrado", _sol_concentrado),
        ("corazon_del_sol", "Corazón del sol", _corazon_del_sol),
        ("sol_abrasador", "Sol abrasador", _sol_abrasador),
        ("amanecer_lleno", "Amanecer lleno", _amanecer_lleno),
        ("contra_la_oscuridad", "Contra la oscuridad", _contra_la_oscuridad),
        ("mas_alcance_a", "Más alcance", _mas_alcance),
        ("sol_mas_grande_a", "Sol más grande", _sol_mas_grande),
    ]),
    ("B  Segundo amanecer", [
        ("segundo_amanecer", "Segundo amanecer", _segundo_amanecer),
        ("quemadura_solar", "Quemadura solar", _quemadura_solar),
        ("sol_que_crece", "Sol que crece", _sol_que_crece),
        ("luna_de_mediodia", "Luna de mediodía", _luna_de_mediodia),
        ("sol_que_cura", "Sol que cura", _sol_que_cura),
    ]),
])
REPES_SOL = {"mas_alcance_b": "mas_alcance_a", "sol_mas_grande_b": "sol_mas_grande_a"}
