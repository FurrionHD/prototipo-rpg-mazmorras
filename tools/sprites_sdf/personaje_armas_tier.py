# ============================================================
#  personaje_armas_tier.py -- EL ARMA DEL MUÑECO CON LA FORMA DE SU TIER Y EL COLOR DE SU MEJORA (25/12)
#  (el jefe: "ponlo en unos gifs ... con las versiones de +9 de cada arma")
#  Solo con ARMA_TIER=1/2/3 (y ARMA_MEJORAS, por defecto 0); sin ellas, todo como siempre.
#  - La FORMA: personaje_tiers_armas / personaje_tiers_arcos (el T3 es el arma de siempre).
#  - El COLOR: la paleta del juego (personaje_paleta) por tier y banda de mejora, y el brillo del metal.
#    Solo se tiñe el arma: mientras se pone, sus piezas van a materiales 'arma_*' (el cuerpo no cambia).
# ============================================================
import os
import personaje_paleta as paleta

TIER = int(os.environ.get('ARMA_TIER', '0') or 0)
MEJORAS = int(os.environ.get('ARMA_MEJORAS', '0') or 0)
# (26/12) MASCARA_ARMA=1: el arma en colores planos (la hoja magenta, lo demas del arma cian) para sacar su capa
# (personaje_capa_arma.py: la imbuicion del juego, shaders/aura_imbue.gdshader, sobre el muñeco nuevo)
MASCARA = os.environ.get('MASCARA_ARMA', '') == '1'
HOJA = ('acero', 'placa', 'hierro_g', 'cristal_b')
MADERA = ('baston', 'varita', 'arco')
CRISTAL = {1: [(0.16, 0.40, 0.22), (0.30, 0.66, 0.38), (0.70, 0.95, 0.70)],
           2: None,
           3: [(0.30, 0.16, 0.48), (0.55, 0.32, 0.80), (0.88, 0.75, 1.00)]}
_ARMA = [None]
CONOCIDOS = set()   # los 'arma_*' que existen (lo demas se pone con su material de siempre)


def activo():
    return TIER in (1, 2, 3) or MASCARA


def clave(arma):
    """La pieza de personaje_tiers_* para el arma del muñeco (o None)."""
    import personaje_golpes as golpes, personaje_larga as larga, personaje_pesadas as pesadas, personaje_escudo as escudos
    if arma in ('arco', 'ballesta', 'dos'):
        return arma
    if larga.es(arma):
        return 'larga'
    if pesadas.de(arma):
        return next(k for k, v in pesadas.DE.items() if v is pesadas.de(arma))
    if golpes.familia(arma) in ('daga', 'estoque') or arma == 'dagas':
        return 'daga' if arma == 'dagas' or golpes.familia(arma) == 'daga' else 'estoque'
    if escudos.es_maza(arma):
        return 'maza'
    if escudos.base(arma) in ('una', 'dual'):
        return 'una'
    return None


def _con_su_brillo(c):
    t = paleta._tonos(c, brillo=True)
    t[3] = paleta._derivar(c, 1.4, 0.85)   # el brillo del color de su metal
    return t


def materiales(base):
    """Los 'arma_*': una copia de cada material, con los del arma en el color de su tier y mejora."""
    if not activo():
        return {}
    if MASCARA:
        plano = lambda c: [c, c, c, c]
        sal = {'arma_' + k: plano((1.0, 0.0, 1.0) if k in HOJA else (0.0, 1.0, 1.0)) for k in base}
        CONOCIDOS.update(sal)
        return sal
    arma = os.environ.get('ARMA_CLAVE', '')
    i, b = TIER - 1, paleta.banda(MEJORAS)
    brillo = MEJORAS / 15.0 * 0.85
    metal = paleta.TABLA['METAL'][i][b]
    tm = paleta._tonos(metal, brillo=True)
    tm[3] = paleta._derivar(metal, 1.3 + 0.25 * brillo, 0.85)   # (25/12, el jefe: el brillo del color de su metal, no blanco)
    leno = paleta.TABLA['LEÑO'][i][b]
    acento = tm if arma in MADERA else paleta._tonos(paleta.ACENTOS[i])
    nuevo = {'acero': tm, 'placa': tm, 'hierro_g': _con_su_brillo(paleta._derivar(metal, 0.7, 1.0)),
             'laton': acento, 'mango': paleta._tonos(leno), 'tablero': paleta._tonos(leno), 'arco': paleta._tonos(leno),
             'madera_clara': paleta._tonos(paleta._derivar(leno, 1.25, 0.9)), 'cuero': paleta._tonos(paleta.TABLA['FIBRA'][i][b])}
    if CRISTAL.get(TIER) and 'cristal_b' in base:
        nuevo['cristal_b'] = CRISTAL[TIER]
    todo = dict(base, **nuevo)
    sal = {'arma_' + k: nuevo.get(k, v) for k, v in todo.items()}
    CONOCIDOS.update(sal)
    return sal


def tenir(e):
    """Desde aqui hasta soltar(), lo que se pone va con los materiales del arma."""
    if not activo():
        return
    add = type(e).add
    e.add = lambda fn, mat, k=0.0, grupo='cuerpo', hueso='raiz': add(e, fn, 'arma_' + mat if 'arma_' + mat in CONOCIDOS else mat, k, grupo, hueso)


def soltar(e):
    if activo() and 'add' in e.__dict__:
        del e.__dict__['add']


def forma(e, p, MANO, D):
    """Las armas de mano en T1/T2 (True si ya la ha puesto). El arco, la ballesta y la varita, en parchear()."""
    if TIER not in (1, 2):
        return False
    import personaje_tiers_armas as ta, personaje_escudo as escudos
    a = clave(p['arma'])
    if a is None or a in ('arco', 'ballesta'):
        return False
    if p.get('sin_arma'):   # (el Desgarro: va volando)
        return True
    ta.dibujar(a, TIER, e, MANO(D), 'espada')
    if escudos.base(p['arma']) == 'dual' and a in ('una', 'maza', 'daga'):
        ta.dibujar(a, TIER, e, MANO(-D), 'espada_i')
    return True


def parchear():
    """El arco, la ballesta y la varita de T1/T2 en su sitio de siempre (con su tension, su flecha y su virote)."""
    if TIER not in (1, 2):
        return
    import personaje_arco as arco, personaje_ballesta as ballesta, personaje_varita as varita
    import personaje_tiers_arcos as tarc, personaje_tiers_armas as ta
    arco.poner = lambda e, p: tarc._arco(TIER, e, p)
    ballesta.poner = lambda e, p: tarc._ballesta(TIER, e, p)
    viejo = varita.poner
    varita.poner = lambda e, p, MANO: ta.dibujar('varita', TIER, e, MANO(1), 'varita') if varita.es(p['arma']) else viejo(e, p, MANO)


def modelo(mo):
    """El contorno negro y el brillo del metal tambien para los materiales 'arma_*'."""
    if not activo():
        return
    pre = lambda t: tuple(t) + tuple('arma_' + m for m in t)
    mo.contorno_siempre, mo.contorno_rodea, mo.contorno_salvo = pre(mo.contorno_siempre), pre(mo.contorno_rodea), pre(mo.contorno_salvo)
    mo.especular = pre(mo.especular)
