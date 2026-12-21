# ============================================================
#  personaje_armaduras.py -- LAS ARMADURAS del personaje 3D de prueba (18/12/2026). Solo reparte: cada tipo y cada
#  version vive en su archivo.
#    personaje_armaduras_tela.py    TELA y CUERO (A, B, C)
#    personaje_armaduras_hierro.py  HIERRO y HIERRO COMPLETO (A, B, C)
#    personaje_armaduras_placas.py  PLACAS (A gotica, B de torneo, C pesada)
#    personaje_armaduras_base.py    las piezas comunes
#  Los cinco tipos del juego (ArmorData.Tipo). La A de cada uno sale de su ICONO (tools/equipo_armaduras.py); el COLOR sale
#  del MATERIAL (personaje_paleta.py: el jefe, "las armaduras van con color por material"; "no inventes cosas raras").
# ============================================================
import personaje_paleta as paleta
import personaje_armaduras_tela as tela_cuero
import personaje_armaduras_hierro as hierro
import personaje_armaduras_placas as placas

TIPOS = ('tela', 'cuero', 'hierro', 'hierro_completo', 'placas')
ESTILOS = ('A', 'B', 'C')
PIEZAS = ('casco', 'pecho', 'manos', 'pantalones', 'botas')   # las cinco del juego (iconos <tipo>_<pieza>.png)

MAT = dict(paleta.MAT)
MAT['rendija'] = [(0.04, 0.03, 0.05)] * 3

_CASCO = {}
for _m in (tela_cuero, hierro, placas):
    _CASCO.update(_m.CASCO)


def casco(tipo, estilo='A', piezas=PIEZAS):
    """'' sin casco, 'abierto' (se ve la cara: el pelo deja el flequillo y lo que cuelga) o 'cerrado' (sin cara)."""
    if tipo == 'tela' and estilo == 'C' and 'casco' in piezas:
        return tela_cuero.tela_cabezas.CASCO[tela_cuero.tela_cabezas.elegida()]
    return _CASCO.get((tipo, estilo), '') if tipo and 'casco' in piezas else ''


def vestir(e, H, tipo, estilo='A', piezas=PIEZAS):
    # SIN CASCO (21/12): se quita todo lo que esta armadura pone en la cabeza, y la cofia que cae a los hombros. Las otras
    # piezas sueltas (solo guantes, solo botas...) estan pendientes: ver docs/ANIMACIONES_PERSONAJES_NUEVOS.md
    antes = len(e.L)
    _vestir(e, H, tipo, estilo, piezas)
    if 'casco' not in piezas and tipo != 'tela':
        e.L[antes:] = [x for x in e.L[antes:] if x[5] != 'cabeza' and x[2] != 'cofia2']


def _vestir(e, H, tipo, estilo, piezas):
    # (de momento solo la TELA C se viste por piezas: su casco es capucha con el pecho puesto y gorro sin el)
    if tipo == 'tela':
        tela_cuero.tela(e, H, estilo, piezas)
    elif tipo == 'cuero':
        tela_cuero.cuero(e, H, estilo)
    elif tipo == 'hierro':
        hierro.hierro(e, H, estilo)
    elif tipo == 'hierro_completo':
        hierro.completo(e, H, estilo)
    elif tipo == 'placas':
        placas.placas(e, H, estilo)
