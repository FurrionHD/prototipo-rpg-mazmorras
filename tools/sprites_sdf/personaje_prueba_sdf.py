# ============================================================
#  personaje_prueba_sdf.py -- PRUEBA de un PERSONAJE con el motor de los enemigos (18/12/2026, el jefe: "un random quieto
#  mirando hacia el sur", y despues "una lamina andando en 8 direcciones y una atacando con lo primero que se te ocurra").
#  Medidas del jugador de hoy (cuerpo-jugador-proporciones): ~52 px de alto, cabeza ~43 % del alto, piernas largas.
#  HUESOS: raiz (sube y baja al andar) -> muslo -> pierna; raiz -> torso (gira e inclina) -> cabeza, brazo -> antebrazo
#  -> espada (en la mano DERECHA: a la izquierda de la pantalla mirando al sur, como el hacha del minotauro).
#  Uso: python tools/sprites_sdf/personaje_prueba_sdf.py           -> tools/salida/sdf/personaje_prueba.png (quieto, sur)
#       python tools/sprites_sdf/personaje_laminas.py              -> las laminas de andar y atacar
# ============================================================
import sys, os, math
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdf_comun import *
import personaje_armaduras as armaduras
import personaje_ropa as ropa
import personaje_pelo as peinados
import personaje_brazo_ik as brazo_ik
import personaje_mandoble as mandoble
import personaje_armas as armas
import personaje_tajos as tajos
import personaje_defender as defender
import personaje_piernas as piernas
import personaje_andar as andar
import personaje_escudo as escudos
import personaje_cabeza as cabezas
import personaje_vida as vida
import personaje_envainar as envainar
import personaje_fundas as fundas
import personaje_habilidades as habilidades
import personaje_muerte_arma as muerte_arma
import personaje_maza as mazas
import personaje_hacha as hacha
import personaje_pesadas as pesadas
import personaje_arco as arco
import personaje_golpes as golpes
import personaje_cortes as cortes
import personaje_escenas as escenas
import personaje_daga_hab as daga_hab
import personaje_espada_hab as espada_hab
import personaje_estoque_hab as estoque_hab   # (22/12) las habilidades del estoque
import personaje_maza_hab as maza_hab   # (23/12) las habilidades de la maza
import personaje_larga as larga
import personaje_larga_escudo_hab as larga_escudo
import personaje_arco_hab as arco_hab   # (24/12) las habilidades del arco
import personaje_ballesta as ballesta   # (25/12) la ballesta
import personaje_ballesta_hab as ballesta_hab
import personaje_cargar_untar as cargar_untar   # (25/12) Cargar y Untar del arco y la ballesta
import personaje_punos as punos   # (24/12) sin arma: guardia de boxeo, uno-dos, defender y crujir los nudillos

V = np.array
SALIDA = 'tools/salida/sdf/personajes/'

MAT = {
    'piel': [(0.80, 0.55, 0.42), (0.96, 0.74, 0.58), (1.0, 0.86, 0.72)],
    'pelo': [(0.33, 0.17, 0.10), (0.52, 0.29, 0.15), (0.70, 0.43, 0.22)],
    'pelo_o': [(0.33, 0.17, 0.10)] * 3,
    'ropa': ropa.tonos((0.24, 0.45, 0.60)),
    'ropa_b': ropa.tonos((0.24, 0.45, 0.60), 0.62),
    'calzado': [(0.20, 0.13, 0.09), (0.32, 0.21, 0.14), (0.44, 0.30, 0.20)],
    'cuero': [(0.30, 0.17, 0.09), (0.45, 0.27, 0.14), (0.60, 0.38, 0.21)],
    'ropa_cuero': [(0.34, 0.20, 0.11), (0.50, 0.31, 0.17), (0.66, 0.44, 0.26)],   # (30/12) los detalles de cuero de la ropa
    'laton': [(0.62, 0.46, 0.16), (0.85, 0.68, 0.28), (1.0, 0.88, 0.50)],
    'acero': [(0.48, 0.52, 0.60), (0.72, 0.76, 0.84), (0.93, 0.95, 1.0), (1.0, 1.0, 1.0)],
    'ojo': [(0.10, 0.07, 0.10)] * 3,
    'boca': [(0.45, 0.16, 0.16)] * 3,
    'brillo': [(1.0, 1.0, 1.0)] * 3,
}
MAT.update(armaduras.MAT)
MAT.update(escudos.MAT)
MAT.update(fundas.MAT)
MAT.update(arco.MAT)
MAT.update(ballesta.MAT)
MAT.update(escenas.MAT)
MAT.update(daga_hab.MAT)
import personaje_baston as _baston
MAT.update(_baston.MAT)   # (25/12) el cristal del baston
import personaje_varita as varita   # (25/12) la varita, en la izquierda
import personaje_varita_hab as varita_hab
import personaje_escudo_hab as escudo_hab   # (25/12) las habilidades de los escudos
import personaje_imbuir as imbuir   # (25/12) el gesto de activar las imbuiciones
import personaje_imbuir_tiro as imbuir_tiro   # (25/12) y con el arco y la ballesta
MAT.update(varita.MAT)
import personaje_espada_tiers as espada_tiers   # (25/12) los diseños de la espada corta por tier (ESPADA_TIER)
MAT.update(espada_tiers.MAT)
import personaje_armas_tier as armas_tier   # (25/12) ARMA_TIER/ARMA_MEJORAS: el arma con la forma de su tier y el color de su mejora
MAT.update(armas_tier.materiales(MAT)); armas_tier.parchear()
import personaje_municion as municion
   # (25/12) MUNICION: las flechas y los virotes de la municion cargada
MAT.update(municion.materiales())
MAT['mango'] = [(0.33, 0.20, 0.11), (0.50, 0.33, 0.19), (0.66, 0.46, 0.28)]
# El lienzo, mas grande que el del quieto: la espada en alto se sale por arriba.
MODELO = Modelo(3.45, (128, 128), (64, 86), MAT, (0.09, 0.06, 0.07), suaves=('cuerpo',), brillan=('ojo', 'brillo', 'boca', 'rendija'),
                 especular=('acero',), umbral_especular=0.8, salto_grupos=0.5)
# (21/12, el jefe: "ponle las lineas negras a la espada, se fusiona con el brazo") la hoja, siempre con su contorno
MODELO.contorno_siempre = ('acero', 'esc_metal', 'esc_madera', 'funda', 'brocal') + ballesta.CONTORNO
MODELO.contorno_rodea = ('funda', 'brocal') + ballesta.CONTORNO
MODELO.contorno_salvo = ('laton', 'cuero', 'hilo', 'asta', 'pluma')
armas_tier.modelo(MODELO); municion.modelo(MODELO)

# LA CARA HACIA LA CAMARA: la camara del juego mira desde arriba a 45 grados y, con la cabeza derecha, solo se veia la
# coronilla. Echarla MUCHO atras (-0,5) arreglaba el sur pero de perfil miraba al cielo: ahora poco (-0,2) y los OJOS,
# la boca y el flequillo MAS ARRIBA en la cabeza, que es lo que hacen los sprites de este tipo.
CUELLO = V((0.0, 0.0, 14.0))
ATRAS = float(os.environ.get('CABEZA_ATRAS', '-0.2'))
OJOS_M = os.environ.get('OJOS', 'chibi')
BOCA_M = os.environ.get('BOCA', 'recta')   # '' = sin boca
ADELANTE = 0.9
ARMA = os.environ.get('ARMA', 'una').replace('nada', '')   # una | dos | dual | una_pequeno | una_normal | una_grande (con escudo)
ARMADURA = os.environ.get('ARMADURA', '')   # '' | tela | cuero | hierro | hierro_completo | placas
TORSO = V((0.0, 0.0, 8.0))
def CADERA(s): return V((1.25 * s, 0.0, 7.6))
def RODILLA(s): return V((1.28 * s, 0.05, 4.6))
# (el jefe: "el brazo de delante va duro, se ve mas fino, parece metido dentro del cuerpo") el brazo MAS GORDO y el
# hombro MAS AFUERA, fuera del pecho: antes nacia dentro del tronco y al echarlo hacia delante se lo comia el pecho.
def HOMBRO(s): return V((3.05 * s, 0.0, 12.5))
def CODO(s): return V((3.3 * s, 0.15, 10.1))
def MANO(s): return V((3.55 * s, 0.45, 7.05))
def MUNECA(s): return V((3.5 * s, 0.38, 7.9))
R_BRAZO, R_CODO, R_ANTEBRAZO = 1.25, 1.12, 1.05
TORSO_R = (2.75, 1.95, 3.0)
DERECHA = -1             # la mano de la espada


def POSE(**k):
    # Angulos en radianes. muslo/brazo: rx en su articulacion (negativo = hacia DELANTE lo que cuelga); rodilla y codo
    # positivo/negativo igual; giro = rz del torso; inclina = rx del torso; muneca = la espada sobre la mano.
    p = dict(sube=0.0, giro=0.0, inclina=0.0, muslo_i=0.0, muslo_d=0.0, rodilla_i=0.0, rodilla_d=0.0,
             brazo_i=0.0, brazo_d=0.0, piernas=0.0, codo_i=0.0, codo_d=0.0, abre_i=0.0, abre_d=0.0, muneca=0.0, muneca_i=0.0,
             arma=ARMA, armadura=ARMADURA, estilo=os.environ.get('ESTILO', 'A'),
             ropa_torso=os.environ.get('ROPA_TORSO', 'camisa'), ropa_piernas=os.environ.get('ROPA_PIERNAS', 'pantalon'),
             pelo=os.environ.get('PELO', 'corto'))
    p.update(k)
    return p


# lo que el brazo izquierdo no puede pisar al ir al puño: el tronco y la cabeza, agrandados por el grueso del brazo
_NO_PISAR = [('torso', V((0.0, 0.0, 10.6)), V(TORSO_R) + 0.9), ('cabeza', V((0.0, 0.2, 17.6)), V((3.75, 3.45, 3.55)) + 1.0)]


def _puntos_brazo(X, s):
    n = 'i' if s == 1 else 'd'
    pts = [aplica(X['brazo_' + n], CODO(s))]
    pts += [aplica(X['antebrazo_' + n], CODO(s) * (1 - k) + MUNECA(s) * k) for k in (0.35, 0.7, 1.0)]
    return pts


def huesos(p):
    # A DOS MANOS la izquierda va al puño, pero CON SUS HUESOS (personaje_brazo_ik.py): antes se dibujaba suelta en el
    # mundo y la manga o la armadura del brazo se quedaban colgando del hueso quieto (salia un brazo de mas).
    # (18/12 noche) Y AHORA MANDA EL ARMA: las dos manos van al puño (personaje_mandoble.py)
    if p.get('guardada'):
        return _huesos_base(p)   # el arma en la cadera o a la espalda: las manos, libres
    if p.get('defensa') and not p.get('_ik'):
        defender.agarrar(p, _huesos_base, MANO, _puntos_brazo, _NO_PISAR, brazo_ik.resolver, aplica)   # defender
    elif escudos.base(p['arma']) == 'dos' and not p.get('_ik'):
        if 'espada_T' not in p:
            p.update((pesadas.de(p['arma']) or mandoble).guardia(MANO(DERECHA)))
        mandoble.agarrar(p, _huesos_base, MANO, _puntos_brazo, _NO_PISAR, brazo_ik.resolver, aplica)
    if escudos.tam(p['arma']) and p.get('escudo_T') is not None and not p.get('_ik_escudo'):
        p['_ik_escudo'] = True
        escudos.agarrar(p, _huesos_base, MANO, _puntos_brazo, _NO_PISAR, brazo_ik.resolver)
    return _huesos_base(p)


def _huesos_base(p):
    # caida: el cuerpo entero gira sobre los pies (morir); avance: hacia delante
    X = {'raiz': (rx(p.get('caida', 0.0)), V((p.get('lado', 0.0), p.get('avance', 0.0), p['sube'])))}   # (22/12) lado: el Paso ligero del estoque
    X['torso'] = comp(X['raiz'], sobre(TORSO, rz(p['giro']) @ rx(p['inclina'])))
    # respira: sube o baja SOLO del pecho para arriba (con 'sube' se movian tambien los pies y el muñeco botaba)
    X['torso'] = (X['torso'][0], X['torso'][1] + V((0.0, 0.0, p.get('respira', 0.0))))
    # (de perfil se le iba el cuello para atras, el jefe): la cabeza, un poco ADELANTADA sobre el cuello
    X['cabeza'] = comp(X['torso'], comp(sobre(CUELLO, rz(-p.get('mira', 0.0)) @ rx(ATRAS - p['inclina'] * 0.5 + p.get('cabeceo', 0.0))), (np.eye(3), V((0.0, ADELANTE, 0.0)))))
    for s, n in ((1, 'i'), (-1, 'd')):
        X['muslo_' + n] = comp(X['raiz'], sobre(CADERA(s), rx(p['muslo_' + n]) @ ry(-p['piernas'] * s)))
        X['pierna_' + n] = comp(X['muslo_' + n], sobre(RODILLA(s), rx(p['rodilla_' + n])))
        # gira_*: el brazo rota SOBRE SU EJE en el hombro (asi el codo dobla hacia dentro; en el antebrazo no movia la mano)
        # el HOMBRO ADELANTADO (adelanta_*, 0 a 1): a dos manos el hombro sale hacia delante y hacia dentro
        ad = p.get('adelanta_' + n, 0.0)
        X['brazo_' + n] = comp(X['torso'], comp((np.eye(3), V((-0.45 * s * ad, 0.9 * ad, -0.2 * ad))),
                                                sobre(HOMBRO(s), rx(p['brazo_' + n]) @ ry(-p['abre_' + n] * s) @ rz(p.get('gira_' + n, 0.0)))))
        X['antebrazo_' + n] = comp(X['brazo_' + n], sobre(CODO(s), rx(p['codo_' + n])))
    if p.get('espada_T') is not None:
        X['espada'] = comp(X['torso'], p['espada_T'])   # el mandoble: el arma va suelta en el tronco y las manos a ella
    else:
        X['espada'] = comp(X['antebrazo_d'], sobre(MANO(DERECHA), rx(p['muneca'] - (0.3 if pesadas.de(p['arma']) else 0.0)) @ ry(2.1 if pesadas.de(p['arma']) else 0.0)))   # andando, el filo del hacha hacia el suelo
    if p.get('arma_mundo') is not None:
        X['espada'] = p['arma_mundo']   # se le ha caido (personaje_muerte_arma.py): suelta en el mundo
    if p.get('espada_i_T') is not None:
        X['espada_i'] = comp(X['torso'], p['espada_i_T'])   # defender con dos espadas: tambien la izquierda va suelta
    else:
        X['espada_i'] = comp(X['antebrazo_i'], sobre(MANO(-DERECHA), rx(p['muneca_i'])))
    X['mundo'] = IDENT
    envainar.colgar(X, p)
    if escudos.tam(p['arma']):
        X['escudo'] = escudos.hueso(X, p, MANO)
    if p.get('papel_T') is not None:
        escenas.hueso(X, p)
    if p['arma'] == 'arco':
        arco.huesos(X, p, MANO)
    elif p['arma'] == 'ballesta':
        ballesta.huesos(X, p, MANO)
    elif p.get('guardada'):
        envainar.guardar(X, p, MANO)
    daga_hab.huesos(X, p, MANO)   # la mano izquierda libre o con el frasco, y la daga izquierda envainada
    cargar_untar.huesos(X, p)   # (25/12) el frasco de Untar en la derecha
    varita.huesos(X, p, MANO)   # (25/12) la varita en la izquierda
    X.update(p.get('sueltas') or {})   # (29/12) lo que se le ha caido de la otra mano (personaje_muerte_arma.py)
    return X


def _e(e, c, r, mat, grupo, hueso, k=0.0):
    e.add(lambda P, c=V(c, dtype=float), r=V(r, dtype=float): sd_elipsoide(P, c, r), mat, k, grupo, hueso)


def _c(e, a, b, ra, rb, mat, grupo, hueso, k=0.0):
    e.add(lambda P, a=V(a, dtype=float), b=V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, k, grupo, hueso)


def escena(p=None):
    p = p or POSE()
    X = huesos(p)
    e = Escena(X)
    # EL CUERPO DESNUDO, como la capa de abajo del juego (cuerpo_sprites.gd): piel, y los pies calzados. Lo demas (ropa,
    # pelo, armadura) se elige y va encima.
    for s, n in ((1, 'i'), (-1, 'd')):
        _c(e, (1.25 * s, 0, 7.6), (1.28 * s, 0.05, 4.6), 1.3, 1.18, 'piel', 'muslo' + n, 'muslo_' + n)
        _c(e, (1.28 * s, 0.05, 4.6), (1.3 * s, 0.1, 2.0), 1.18, 1.02, 'piel', 'pierna' + n, 'pierna_' + n)
        _e(e, (1.3 * s, 0.45, 1.25), (1.35, 1.75, 1.3), 'calzado', 'bota' + n, 'pierna_' + n)
        _e(e, (1.3 * s, 0.1, 2.3), (1.32, 1.28, 0.45), 'calzado', 'bota' + n, 'pierna_' + n)
    _e(e, (0, 0, 7.9), (2.55, 1.75, 1.5), 'piel', 'cuerpo', 'raiz', 0.6)
    _e(e, (0, 0, 10.6), TORSO_R, 'piel', 'cuerpo', 'torso', 0.9)
    _c(e, (0, 0.0, 12.8), (0, 0.15, 14.6), 1.25, 1.15, 'piel', 'cuerpo', 'torso', 0.5)   # el cuello
    # LOS BRAZOS, con el HOMBRO redondo (el deltoides) para que el brazo salga del tronco y no de dentro
    for s, n in ((1, 'i'), (-1, 'd')):
        _e(e, HOMBRO(s) + V((0.05 * s, 0, 0.1)), (1.4, 1.35, 1.35), 'piel', 'brazo' + n, 'brazo_' + n)
        _c(e, HOMBRO(s), CODO(s), R_BRAZO, R_CODO, 'piel', 'brazo' + n, 'brazo_' + n)
        _c(e, CODO(s), MUNECA(s), R_CODO, R_ANTEBRAZO * 0.92, 'piel', 'antebrazo' + n, 'antebrazo_' + n)
        _e(e, MANO(s), (1.05, 1.0, 1.1), 'piel', 'mano' + n, 'antebrazo_' + n)
    # LAS ARMAS: una mano (espada), dos manos (mandoble, la izquierda en el puño) o dual (una espada en cada mano).
    if p.get('papel_T') is not None:
        escenas.poner(e)
    armas_tier.tenir(e)
    daga_hab.poner(e, p, MANO)   # el frasco y el veneno de la hoja
    if armas_tier.forma(e, p, MANO, DERECHA):
        pass
    elif p['arma'] == 'dos':
        armas.espada(e, MANO(DERECHA), 'espada', largo=12.0, ancho=0.72, puno=3.2, dos=True)
    elif larga.es(p['arma']):
        larga.poner(e, MANO(DERECHA), 'espada')
    elif pesadas.de(p['arma']):
        if not p.get('sin_arma'):   # el Desgarro: va volando
            pesadas.de(p['arma']).poner(e, MANO(DERECHA), 'espada')
    elif p['arma'] == 'ballesta':
        ballesta.poner(e, p)
        cargar_untar.poner(e, p)   # (25/12) la bolsa y el frasco de Cargar/Untar
    elif p['arma'] == 'arco':
        arco.poner(e, p)
        arco_hab.manojo(e, p)   # (las flechas de mas del puñado)
        cargar_untar.poner(e, p)
    elif golpes.familia(p['arma']) in ('daga', 'estoque'):
        getattr(armas, golpes.familia(p['arma']))(e, MANO(DERECHA), 'espada')
    elif escudos.es_maza(p['arma']):
        mazas.maza(e, MANO(DERECHA), 'espada')
        if escudos.base(p['arma']) == 'dual':   # (23/12) las dos mazas
            mazas.maza(e, MANO(-DERECHA), 'espada_i')
    elif escudos.base(p['arma']) in ('una', 'dual'):
        una = armas.daga if p['arma'] == 'dagas' else (espada_tiers.espada if espada_tiers.activo() else armas.espada)
        una(e, MANO(DERECHA), 'espada')
        if escudos.base(p['arma']) == 'dual':
            una(e, MANO(-DERECHA), 'espada_i')
    varita.poner(e, p, MANO)   # (25/12) la varita, con cualquier arma de una mano
    armas_tier.soltar(e)
    if escudos.tam(p['arma']):
        escudos.pintar(MODELO, p.get('tier', 2), p.get('mejoras', 0))
        escudos.poner(e, escudos.tam(p['arma']))
    # CABEZA grande, con la cara hacia el sur (+Y). Los ojos y la boca se estampan despues en pixel (personaje_cara.py).
    # con YELMO CERRADO la cabeza va en lo oscuro de debajo: si el yelmo deja un hueco (el cuello, la nuca) no asoma piel
    piezas = p.get('piezas', armaduras.PIEZAS)
    cerrado = armaduras.casco(p['armadura'], p['estilo'], piezas) == 'cerrado'
    _e(e, (0, 0.2, 17.6), (3.75, 3.45, 3.55), 'arm_oscuro' if cerrado else 'piel', 'cabeza', 'cabeza')
    H = {'HOMBRO': HOMBRO, 'CODO': CODO, 'MANO': MANO, 'MUNECA': MUNECA, 'R_BRAZO': R_BRAZO, 'R_ANTEBRAZO': R_ANTEBRAZO}
    MODELO.mat['ropa'] = ropa.tonos(p.get('color_ropa', (0.24, 0.45, 0.60)))
    MODELO.mat['ropa_b'] = ropa.tonos(p.get('color_ropa', (0.24, 0.45, 0.60)), 0.62)
    MODELO.mat['pelo'] = ropa.tonos(p.get('color_pelo', (0.52, 0.29, 0.15)))
    MODELO.mat['pelo_o'] = [MODELO.mat['pelo'][0]] * 3   # las rayas entre mechones: el tono de sombra del pelo
    if not p['armadura'] or 'pecho' not in piezas:
        ropa.vestir(e, H, p['ropa_torso'], p['ropa_piernas'])   # lo elegido; con armadura la tapa el juego de cinco piezas
    peinados.poner(e, p['pelo'], armaduras.casco(p['armadura'], p['estilo'], piezas))
    # LA ARMADURA, por encima de todo lo de antes (personaje_armaduras.py), con el color de su material.
    armaduras.paleta.pintar(MODELO, p['armadura'], p.get('tier', 2), p.get('mejoras', 0))
    armaduras.vestir(e, H, p['armadura'], p['estilo'], piezas)
    fundas.poner(e, p['arma'])   # la vaina, el gancho o el soporte (personaje_fundas.py): se ciñen a lo que lleve puesto
    cabezas.abombar(e.L, repr((p['pelo'], p['armadura'], p['estilo'], tuple(piezas))))   # el frente de la cabeza redondo (personaje_cabeza.py), con su pelo o su casco
    __import__('personaje_cuerpo_mujer').adaptar(e.L, p)   # (30/12) el cuerpo de mujer: la forma de todas las capas
    return e.L


# ---------- ANIMACIONES (t de 0 a 1) ----------
# La GUARDIA de cada arma: el cuerpo sin girar (girado, desde arriba se lee como mirar de lado), un pie delante y otro
# detras (personaje_piernas.py) y el arma por delante, hacia el centro. La muneca se pone para que la hoja quede hacia
# delante y arriba sumando brazo + codo + muneca (~ -1,0).
GUARDIA = {
    'una': dict(brazo_d=-0.75, codo_d=-0.9, abre_d=-0.3, muneca=0.6, brazo_i=-0.3, codo_i=-0.5, abre_i=0.15),
    'dos': mandoble.guardia(MANO(DERECHA)),   # el arma manda; los brazos los pone la IK
    'dual': dict(brazo_d=-0.6, codo_d=-0.8, muneca=0.3, brazo_i=-0.6, codo_i=-0.8, muneca_i=0.3, abre_i=0.2, abre_d=0.2),
}


def _escudo(como, t):
    e = escudos.tam(ARMA)
    return como(e, t) if e else {}


def _ik_arco():
    return (POSE, _huesos_base, MANO, _puntos_brazo, _NO_PISAR, brazo_ik.resolver)


def anim_guardia(t):
    if punos.es(ARMA):
        return piernas.apoyar(punos.guardia(ARMA, t, POSE, _ik_arco()[1:]), _huesos_base)
    if ARMA == 'arco':
        return piernas.apoyar(arco.guardia(t, *_ik_arco()), _huesos_base)
    if ARMA == 'ballesta':
        return piernas.apoyar(ballesta.guardia(t, *_ik_arco()), _huesos_base)
    if golpes.familia(ARMA) in ('daga', 'estoque'):
        return piernas.apoyar(golpes.guardia(ARMA, t, POSE, _ik_arco()[1:]), _huesos_base)
    # (21/12, el jefe: a 8 lentos, como defender) los pies y la cadera QUIETOS: solo respira el pecho (y el arma con el)
    p = POSE(respira=-0.36 * (0.5 - 0.5 * math.cos(2 * math.pi * t)), **piernas.GUARDIA, **(pesadas.de(ARMA).guardia(MANO(DERECHA)) if pesadas.de(ARMA) else GUARDIA[escudos.base(ARMA)]))
    p.update(_escudo(lambda e, _t: escudos.en_guardia(e), t))
    return piernas.apoyar(p, _huesos_base)


def anim_andar(t):
    if ARMA in ('arco', 'ballesta'):
        return POSE(**andar.pose('una', t))
    # con cualquier arma, el mismo paso normal (personaje_andar.py)
    return POSE(**andar.pose(escudos.base(ARMA), t, escudos.tam(ARMA)))


def anim_atacar(t):
    if punos.es(ARMA):
        return piernas.apoyar(punos.atacar(ARMA, t, POSE, _ik_arco()[1:]), _huesos_base)
    if ARMA == 'arco':
        return piernas.apoyar(arco.disparo(t, *_ik_arco()), _huesos_base)
    if golpes.familia(ARMA) == 'estoque':
        return _de_golpe('estocada')(t)   # el estoque casi no corta: pincha
    # una: UN TAJO en diagonal; dual: dos seguidos (personaje_tajos.py); dos: el mandoble, cargado sobre el hombro derecho
    # y en diagonal (personaje_mandoble.py). El paso, de la guardia al golpe y vuelta (personaje_piernas.py)
    if ARMA == 'dos' or (larga.es(ARMA) and not escudos.tam(ARMA)):
        p = POSE(**dict(mandoble.tajo(t, MANO(DERECHA)), **piernas.paso(t, mandoble.CLAVES_PASO)))
    elif escudos.base(ARMA) == 'dual':
        p = POSE(**dict(tajos.dual(t), **piernas.GUARDIA))
    else:
        p = POSE(**dict(tajos.una(t), **piernas.paso(t, tajos.UNA_PASO)))
        p.update(_escudo(escudos.en_ataque, t))
    return piernas.apoyar(p, _huesos_base)


def anim_defender(t):
    if punos.es(ARMA) and not escudos.tam(ARMA):
        return piernas.apoyar(punos.defender(ARMA, t, POSE, _ik_arco()[1:]), _huesos_base)
    if ARMA == 'arco':
        return piernas.apoyar(arco.defender(t, *_ik_arco()), _huesos_base)
    if ARMA == 'ballesta':
        return piernas.apoyar(ballesta.defender(t, *_ik_arco()), _huesos_base)
    # DEFENDER con el arma cruzada (personaje_defender.py): el arma para el golpe y las manos van a ella
    if escudos.tam(ARMA):   # con escudo, el escudo delante y la espada al costado
        p = POSE(**dict(defender.PIERNAS, sube=defender.SUBE, **escudos.ESPADA_DEFENSA))
        p.update(escudos.en_defensa(escudos.tam(ARMA), t), respira=-0.36 * (0.5 - 0.5 * math.cos(2 * math.pi * t)))
        return p
    return POSE(**defender.pose(escudos.base(ARMA), t, MANO, ARMA))


# ---- las de todos los dias (personaje_vida.py), con el arma GUARDADA como en el juego ----
def anim_quieto(t):
    return vida.posar(POSE(guardada=True, **vida.quieto(t)), _huesos_base)


def anim_pasear(t):
    d = andar.pose('una', t)
    return POSE(**dict(d, guardada=True, abre_i=0.2, abre_d=0.32 if escudos.tam(ARMA) else 0.2))


def anim_correr(t):
    d = vida.correr(t)
    if escudos.tam(ARMA):
        d['abre_d'] = 0.42   # que el brazo no roce el escudo de la espalda
    return vida.posar(POSE(guardada=True, **d), _huesos_base, vida.vuelo_correr(t))


def anim_correr_arma(t):
    # corriendo con el arma en la mano: el mismo correr, la hoja baja y hacia delante (el escudo cuelga del brazo)
    d = vida.correr(t)
    for n, m in (('d', 'muneca'), ('i', 'muneca_i')):
        d[m] = 0.1 - 0.7 * d['brazo_' + n] - d['codo_' + n]
    return vida.posar(POSE(**dict(d, _ik=True)), _huesos_base, vida.vuelo_correr(t))


def anim_sigilo(t):
    return vida.posar(POSE(guardada=True, **vida.sigilo(t)), _huesos_base)


def anim_encaje(t):
    # con el arma en la mano parte de su guardia; sin ella, de estar quieto
    p = anim_guardia(0.0) if ARMA else POSE(**vida.quieto(0.0))
    for d in (vida.encaje(t),) + (() if ARMA else (vida.encaje_brazos(t),)):
        for c, v in d.items():
            p[c] = p.get(c, 0.0) + v
    return vida.posar(p, _huesos_base)


def anim_muerte(t):
    return muerte_arma.sin_hundir(vida.posar(POSE(guardada=True, **vida.muerte(t)), _huesos_base), _huesos_base)


def anim_desenvainar(t):
    if punos.es(ARMA):
        return vida.posar(punos.desenvainar(ARMA, t, POSE, _ik_arco()[1:], _huesos_base), _huesos_base)
    if ARMA == 'arco':
        return vida.posar(arco.desenvainar(t, *_ik_arco()), _huesos_base)
    if ARMA == 'ballesta':
        return vida.posar(ballesta.desenvainar(t, *_ik_arco()), _huesos_base)
    g = anim_guardia(0.0)
    huesos(g)   # con sus angulos ya resueltos
    p = envainar.desenvainar(ARMA, t, g, _huesos_base, MANO, _puntos_brazo, _NO_PISAR, brazo_ik.resolver)
    return vida.posar(p, _huesos_base)


def direccion(pose, dir_i):
    if pose.get('perfil'):
        dir_i = vida.de_perfil(dir_i, pose['perfil'])
    if pose.get('vuelta'):
        dir_i = int(dir_i + round(pose['vuelta'])) % 8
    return dir_i


def fotograma(pose, dir_i):
    # El cuerpo en 3D y encima la cara en pixel. (21/12: en la grafica, personaje_gpu.py, con la misma cara.)
    pose = muerte_arma.por_direccion(pose, dir_i)   # lo que se le ha caido no gira con el al caer
    dir_i = direccion(pose, dir_i)
    return cara(render(MODELO, escena(pose), dir_i), pose, dir_i)


def cara(img, pose, dir_i):
    import personaje_sombra   # (22/12) fundirse en sombra: el Oportunista
    return personaje_sombra.en_sombra(_cara(img, pose, dir_i), pose, MODELO)


def _cara(img, pose, dir_i):
    import personaje_cara_torcida
    if armaduras.casco(pose['armadura'], pose['estilo'], pose.get('piezas', armaduras.PIEZAS)) == 'cerrado':
        return img   # yelmo cerrado: no hay cara que pintar
    if abs(pose.get('caida', 0.0)) > 0.6:
        import personaje_cara_caida
        return personaje_cara_caida.estampar(img, MODELO, huesos(pose), dir_i)
    pon = lambda boca: personaje_cara_torcida.estampar(img, MODELO, huesos(pose), dir_i, OJOS_M, boca)
    return __import__('personaje_cuerpo_mujer').cara(img, pose, pon, pose.get('boca', BOCA_M))   # (30/12) pestaña y labios


ANIMS = {'guardia': (8, anim_guardia), 'andar': (8, anim_andar), 'atacar': (12, anim_atacar),   # 12: con 8 el golpe saltaba
         'defender': (8, anim_defender),
         'quieto': (8, anim_quieto), 'pasear': (8, anim_pasear), 'correr': (8, anim_correr), 'correr_arma': (8, anim_correr_arma),
         'sigilo': (8, anim_sigilo), 'encaje': (6, anim_encaje), 'muerte': (12, anim_muerte), 'desenvainar': (8, anim_desenvainar)}


def anim_envainar(t):
    # guardarla es el camino de sacarla, al reves: sale de la guardia, busca la boca de la vaina y acaba quieto (el arco, antes,
    # devuelve la flecha al carcaj)
    return anim_desenvainar(1.0 - t)


def _de_escena(nombre):
    return lambda t: escenas.pose(nombre, t, POSE, _ik_arco()[1:])


ANIMS.update({n: (v[0], _de_escena(n)) for n, v in escenas.ANIMS.items()})


def _de_golpe(nombre):
    return lambda t: piernas.apoyar(golpes.golpe(nombre, ARMA, t, POSE, _ik_arco()[1:], huesos(anim_guardia(0.0))), _huesos_base)


def _de_cadena(nombre, cad):
    def f(t):
        p = piernas.apoyar(cortes.cadena(cad, ARMA, t, POSE, _ik_arco()[1:], huesos(anim_guardia(0.0)), cortes.por(ARMA, nombre)), _huesos_base)
        if nombre == 'enemigos':   # cada golpe, a uno distinto
            p['vuelta'] = cortes.ENEMIGOS[p['_golpe']]
        return p
    return f


def elegir(arma):
    """El arma con la que se animan todas. El arco necesita mas fotogramas: dispara Y coge la flecha siguiente."""
    global ARMA
    ARMA = arma
    ANIMS['atacar'] = (16 if arma == 'arco' else 12, anim_atacar)
    for n, f in golpes.FOTOGRAMAS.items():   # los golpes de las habilidades (personaje_golpes.py), los que tenga esa arma
        ANIMS.pop(n, None)
        if arma and golpes.tiene(n, arma):
            ANIMS[n] = (f, _de_golpe(n))
    for n in [n for n in ANIMS if n.startswith('corte_') or n in ('cadena', 'rafaga', 'enemigos') or n in habilidades.TODAS]:
        ANIMS.pop(n)
    ANIMS.update({n: (f, _de_cadena(n, c)) for n, (f, c) in cortes.anims(arma).items()})   # personaje_cortes.py
    muerte_arma.registrar(arma, ANIMS)   # morir en combate, con el arma en la mano
    __import__('personaje_hacha_lanza').registrar(arma, ANIMS)   # (29/12) el hacha suelta del Desgarro, para el juego
    habilidades.reales(arma, ANIMS, tuple(golpes.FOTOGRAMAS) + ('cadena', 'rafaga', 'enemigos'))
    # (23/12) cada registro quita sus nombres y pone los suyos: lo que pone uno no lo puede quitar el siguiente (el estoque se
    # llevaba la estocada de la larga con escudo)
    puestos = {}
    antes = dict(ANIMS)
    daga_hab.registrar(arma, ANIMS, lambda n: lambda t: piernas.apoyar(daga_hab.pose(n, ARMA, t, POSE, _ik_arco()[1:], huesos(anim_guardia(0.0))), _huesos_base))
    puestos.update({n: v for n, v in ANIMS.items() if antes.get(n) is not v})
    antes = dict(ANIMS)
    larga_escudo.registrar(arma, ANIMS, lambda n: lambda t: piernas.apoyar(larga_escudo.pose(n, ARMA, t, POSE, _ik_arco()[1:], huesos(anim_guardia(0.0))), _huesos_base))
    puestos.update({n: v for n, v in ANIMS.items() if antes.get(n) is not v})
    antes = dict(ANIMS)
    espada_hab.registrar(arma, ANIMS, lambda n: lambda t: espada_hab.apoyar(espada_hab.pose(n, ARMA, t, POSE, _ik_arco()[1:], huesos(anim_guardia(0.0))), _huesos_base))
    puestos.update({n: v for n, v in ANIMS.items() if antes.get(n) is not v})
    antes = dict(ANIMS)
    estoque_hab.registrar(arma, ANIMS, lambda n: lambda t: piernas.apoyar(estoque_hab.pose(n, ARMA, t, POSE, _ik_arco()[1:], huesos(anim_guardia(0.0))), _huesos_base))
    puestos.update({n: v for n, v in ANIMS.items() if antes.get(n) is not v})
    antes = dict(ANIMS)
    arco_hab.registrar(arma, ANIMS, lambda n: lambda t: arco_hab.apoyar(arco_hab.pose(n, t, *_ik_arco()), _huesos_base, vida, piernas))
    ballesta_hab.registrar(arma, ANIMS, lambda n: lambda t: piernas.apoyar(ballesta_hab.pose(n, t, *_ik_arco()), _huesos_base))   # (25/12)
    cargar_untar.registrar(arma, ANIMS, lambda n: lambda t: arco_hab.apoyar(cargar_untar.pose('arco', n, t, *_ik_arco()), _huesos_base, vida, piernas),
                           lambda n: lambda t: piernas.apoyar(cargar_untar.pose('ballesta', n, t, *_ik_arco()), _huesos_base))
    imbuir_tiro.registrar(arma, ANIMS, lambda n: lambda t: arco_hab.apoyar(imbuir_tiro.pose('arco', n, t, *_ik_arco()), _huesos_base, vida, piernas),   # (25/12) imbuir con arco y ballesta
                          lambda n: lambda t: piernas.apoyar(imbuir_tiro.pose('ballesta', n, t, *_ik_arco()), _huesos_base))
    maza_hab.registrar(arma, ANIMS, lambda n: lambda t: espada_hab.apoyar(maza_hab.pose(n, ARMA, t, POSE, _ik_arco()[1:], huesos(anim_guardia(0.0))), _huesos_base))
    varita_hab.registrar(arma, ANIMS, lambda n: lambda t: espada_hab.apoyar(varita_hab.pose(n, ARMA, t, POSE, _ik_arco()[1:], huesos(anim_guardia(0.0))), _huesos_base))   # (25/12)
    escudo_hab.registrar(arma, ANIMS, lambda n: lambda t: espada_hab.apoyar(escudo_hab.pose(n, ARMA, t, POSE, _ik_arco()[1:], huesos(anim_guardia(0.0))), _huesos_base))   # (25/12)
    imbuir.registrar(arma, ANIMS, lambda n: lambda t: espada_hab.apoyar(imbuir.pose(n, ARMA, t, POSE, _ik_arco()[1:], huesos(anim_guardia(0.0))), _huesos_base))   # (25/12)
    puestos.update({n: v for n, v in ANIMS.items() if antes.get(n) is not v})
    ANIMS.update(puestos)
    # (23/12) lo propio de las de dos manos DESPUES: los registros de arriba quitan sus nombres (tajo_pesado, estocada...)
    # y se llevaban los de la larga a dos manos, que se llaman igual
    ANIMS.update(habilidades.anims(arma, POSE, MANO, _huesos_base))   # lo propio de cada arma (personaje_habilidades.py)
    ANIMS['desenvainar'] = (12 if arma in ('arco', 'ballesta') else 8, anim_desenvainar)
    ANIMS['envainar'] = (ANIMS['desenvainar'][0], anim_envainar)


elegir(ARMA)
SE_QUEDAN = ('muerte', 'muerte_arma', 'desenvainar', 'envainar', 'cadena', 'rafaga', 'enemigos') + tuple('corte_' + n for n in cortes.DE) + escenas.SE_QUEDAN + habilidades.SE_QUEDAN + estoque_hab.SE_QUEDAN   # no vuelven al principio: el ultimo fotograma es el final


def instante(anim, i):
    n = ANIMS[anim][0]
    return i / float(n - 1 if anim in SE_QUEDAN else n)


if __name__ == '__main__':
    os.makedirs(SALIDA, exist_ok=True)
    img = fotograma(POSE(arma=''), 0)
    caja = img.getbbox()
    print('silueta (x0, y0, x1, y1):', caja, ' alto', caja[3] - caja[1] if caja else 0)
    grande = img.resize((img.width * 8, img.height * 8), Image.NEAREST)
    fondo = Image.new('RGBA', grande.size, (46, 44, 52, 255))
    fondo.alpha_composite(grande)
    fondo.save(os.path.join(SALIDA, 'personaje_prueba.png'))
