# ============================================================
#  EL DERRIBO (04/12): como cae, se queda en el suelo y se levanta cada enemigo que se puede derribar (StatusEffects.DERRIBADO)
#  Tres hojas por enemigo, con SUS articulaciones (los parametros POSE de su *_sdf.py):
#    derribar    le fallan las patas y cae            (6 marcos)
#    derribado   en el suelo, revolviendose, en bucle (6 marcos)
#    levantarse  se rehace                            (6 marcos)
#  En cada *_sdf.py solo hay una linea: derribo.poner(ANIMS, POSE, 'rata'). Los mutantes usan las de su cuerpo.
#  El juego las pide por su nombre (scripts/ui/tactico/derribos.gd).
#    python derribo.py lamina [rata jabali...]   -> laminas para el jefe
# ============================================================
import math
import os
import sys

TAU = 2 * math.pi


def _tr(t, *claves):
    if t <= claves[0][0]:
        return claves[0][1]
    for (a, va), (b, vb) in zip(claves, claves[1:]):
        if t <= b:
            u = (t - a) / (b - a)
            return va + (vb - va) * u * u * (3 - 2 * u)
    return claves[-1][1]


def _s(t, n=1.0, f=0.0):
    return math.sin(TAU * (t * n + f))


# ------------------------------------------------------------
#  CADA UNO: f(caido 0..1, w = cuanto se revuelve 0..1, t del bucle, sube = se esta levantando) -> sus parametros
# ------------------------------------------------------------
def rata(k, w, t, sube):
    # Rueda hasta quedar casi panza arriba y patalea, con la cola dando latigazos.
    return dict(tumba=1.62 * k + 0.14 * w * _s(t), apoyo=4.5 * k, agacha=0.5 * math.sin(math.pi * k), estira=1.0 - 0.06 * k,
                patas=w * _s(t, 2), cola=0.4 * k + 1.3 * w * _s(t), cuello=0.5 * w * _s(t, 1, 0.2),
                cabeza_lado=0.5 * w * _s(t, 1, 0.4))


def jabali(k, w, t, sube):
    # Cae de lado como un tronco y cocea.
    return dict(muere=0.94 * k + 0.03 * w * _s(t), agacha=0.45 * k, cocea=w * _s(t, 2),
                cabeza=(1.6 if sube else -1.2) * math.sin(math.pi * k) + 1.6 * w * _s(t))


def trent(k, w, t, sube):
    # Cae como un arbol y bracea para incorporarse.
    return dict(tumba=_tr(k, (0, 0), (0.5, 0.35), (1, 0.95)) - 0.03 * w * abs(_s(t)), recoge=6.5 * k, derrumbe=0.11 * k,
                alza=-0.35 * k + 0.35 * w * _s(t), columpio=1.2 * w * _s(t, 1, 0.25), patas=0.9 * w * _s(t, 1, 0.1))


def miconido(k, w, t, sube):
    # Se va de morros: el ala del sombrero clavada en el suelo y las piernas pateando al aire.
    return dict(mece=8.0 * k + 0.4 * w * _s(t), balanceo=4.5 * k + 0.6 * w * _s(t, 1, 0.3), hunde=0.35 * k, brazos=0.5 * k + 1.3 * w * _s(t, 1, 0.25),
                patas=1.7 * w * _s(t, 2), sacude=0.5 * w * _s(t, 1, 0.1))


def arana(k, w, t, sube):
    # Se vuelca PATAS ARRIBA y las mueve a lo loco, meciendose en el abdomen.
    return dict(vuelco=k * math.pi + 0.16 * w * _s(t), vuelco_z=7.0, encoge=0.42 * k + 0.16 * w * _s(t, 2),
                abdomen=-0.3 * k + 0.3 * w * _s(t), fase=TAU * t if w else 0.0, paso=1.0 * w)


def ciempies(k, w, t, sube):
    # Pierde pie entero y se retuerce en el sitio.
    return dict(enrosca=0.42 * k + 0.05 * w * _s(t), onda=0.42 + 0.75 * k, fase=t if w else 0.3 * k, paso=0.6 * w,
                alza=0.55 * math.sin(math.pi * k) + 0.12 * w * max(0.0, _s(t)))


def escarabajo(k, w, t, sube):
    # Patas arriba, meciendose en el caparazon.
    return dict(tumba=2.0 * k + 0.10 * w * _s(t), agacha=0.35 * k, cielo=0.8 * k, antena=w * _s(t, 2),
                fase=TAU * t if w else 0.0, paso=0.8 * w)


def aberracion(k, w, t, sube):
    # Se vuelca con el ojo al cielo y azota los tentaculos buscando apoyo.
    return dict(vuelco=1.75 * k + 0.12 * w * _s(t), vuelco_z=6.5, aplasta=0.25 * k, palpita=-0.4 * k + 0.8 * w * _s(t), onda=TAU * t if w else 0.0,
                azota=0.55 * w * _s(t), boca=0.15 + 0.5 * k, parpado=0.5 * k + 0.15 * w * _s(t, 2))


def segadora(k, w, t, sube):
    # De espaldas, con las patas encogidas y las guadañas dando tajos al aire.
    return dict(vuelca=1.0 * k + 0.03 * w * _s(t), agacha=0.9 * k, encoge=0.45 * k + 0.2 * w * _s(t, 2),
                abre=0.10 * k + 0.12 * w * _s(t), cabeza=0.8 * w * _s(t, 1, 0.25))


def acechador(k, w, t, sube):
    # De costado, pataleando y lanzando bocados.
    return dict(tumba=0.96 * k + 0.04 * w * _s(t), agacha=0.5 * k + 0.35 * math.sin(math.pi * k), patas=w * _s(t, 2),
                pasof=w * _s(t, 2, 0.25), cabeza=-1.4 * k + 1.2 * w * _s(t), cola=0.3 * k + 0.8 * w * _s(t, 1, 0.3),
                boca=0.4 * w * max(0.0, _s(t, 2)))


def garrapata(k, w, t, sube):
    # Patas arriba (el pelotero, al lado de su bola).
    return dict(vuelco=k * math.pi + 0.2 * w * _s(t), vuelco_z=3.2, paso=w, fase=TAU * t if w else 0.0)


pelotero = garrapata


def minotauro(k, w, t, sube):
    # Cae DE RODILLAS, suelta el hacha y se sostiene con los brazos en el suelo, resoplando con la cabeza gacha.
    b = (1.25 * k + 0.05 * w * _s(t), 0.28 * k, 0.15)
    atras = -6.0 * k
    return dict(agacha=10.0 * k, pierna_d=(0.2 * k, 1.6 * k), pierna_i=(0.2 * k, 1.6 * k), inclina=0.35 * k + 0.05 * w * _s(t),
                cabeza=-0.35 * k + 0.22 * w * _s(t, 1, 0.2), cabeza_gira=0.2 * w * _s(t), brazo_d=b, brazo_i=b,
                hacha='suelo' if k > 0.5 else 'mano', vuelca=0.62 * k, vuelca_y=3.7 + atras, avance=atras, cola=0.35 * w * _s(t))


# ---- los mutantes con otro cuerpo ----
def bicefalo(k, w, t, sube):
    # Las dos cabezas tiran cada una por su lado y el cuerpo se queda sin pie.
    return dict(enrosca=0.40 * k + 0.05 * w * _s(t), onda=0.4 + 0.7 * k, fase=t if w else 0.3 * k, paso=0.6 * w,
                altoA=1.2 * w * max(0.0, _s(t)), altoB=1.2 * w * max(0.0, -_s(t)))


def nudo(k, w, t, sube):
    # El monton se viene abajo y se desparrama.
    return dict(bicefalo(k, w, t, sube), enrosca=0.2 * k, sube=1.0 - 0.6 * k, abre=1.0 + 0.25 * k)


def ambarino(k, w, t, sube):
    # Se le van las patas y el tocon da en el suelo, ladeado, con las raices al aire.
    return dict(recoge=0.95 * k + 0.22 * w * _s(t, 2), hunde=7.4 * k, balanceo=1.7 * k + 0.3 * w * _s(t),
                alza=-0.3 * k + 0.5 * w * _s(t, 1, 0.2), columpio=0.8 * w * _s(t))


def espantajo(k, w, t, sube):
    # De rodillas y doblado hacia un lado, braceando.
    return dict(tumba=0.50 * k + 0.02 * w * _s(t), hunde=10.0 * k, mece=2.2 * k + 0.4 * w * _s(t), alza=0.5 * k + 0.5 * w * _s(t, 1, 0.2),
                recoge=2.0 * k, columpio=1.1 * w * _s(t))


def iman(k, w, t, sube):
    # El iman pesa: lo vuelca patas arriba y ahi pedalea.
    return dict(vuelco=k * math.pi + 0.12 * w * _s(t), vuelco_z=5.5, agacha=0.4 * k, cielo=0.6 * k, fase=t if w else 0.0, paso=0.9 * w)


CUERPOS = dict(rata=rata, jabali=jabali, trent=trent, miconido=miconido, arana=arana, ciempies=ciempies,
               escarabajo=escarabajo, aberracion=aberracion, segadora=segadora, acechador=acechador, garrapata=garrapata,
               pelotero=pelotero, minotauro=minotauro, bicefalo=bicefalo, nudo=nudo, ambarino=ambarino, espantajo=espantajo,
               iman=iman)


# VOLCAR EL CUERPO ENTERO (los que no tienen un hueso de todo, como la araña): gira todas sus piezas alrededor de su eje largo,
# a la altura 'vuelco_z'. En su *_sdf.py: escena = derribo.con_vuelco(escena).
def con_vuelco(escena):
    from sdf_comun import comp, sobre, ry
    import numpy as np

    def otra(pose, *a, **k):
        L = escena(pose, *a, **k)
        g = pose.get('vuelco', 0.0)
        if g == 0.0:
            return L
        T = sobre(np.array([0.0, 0.0, pose.get('vuelco_z', 4.0)]), ry(g))
        return [(fn, m, gr, kk, X if h == 'bola' else comp(T, X), h) for (fn, m, gr, kk, X, h) in L]
    return otra


def poner(anims, pose, cuerpo, envuelve=None):
    """'envuelve' (los mutantes): lo suyo encima de cada pose."""
    f = CUERPOS[cuerpo]
    e = envuelve or (lambda fn: fn)

    def derribar(t):
        return pose(**f(_tr(t, (0, 0.0), (0.25, 0.18), (0.75, 1.06), (1, 1.0)), 0.0, 0.0, False))

    def derribado(t):
        return pose(**f(1.0, 1.0, t, False))

    def levantarse(t):
        return pose(**f(_tr(t, (0, 1.0), (0.3, 0.92), (0.8, 0.06), (1, 0.0)), 0.0, 0.0, True))

    anims['derribar'] = (6, 14.0, False, 8, e(derribar))
    anims['derribado'] = (6, 7.0, True, 8, e(derribado))
    anims['levantarse'] = (6, 11.0, False, 8, e(levantarse))


# Las que son un modelo con variables: nombre -> (modulo, variables). Las usan la lamina y el horno de todos (derribo_horno.py).
VARIANTES = {
    'garrapata': ('bichos_ambar_sdf', {'BICHO': 'garrapata'}), 'pelotero': ('bichos_ambar_sdf', {'BICHO': 'pelotero'}),
    'garrapata_h1': ('bichos_ambar_sdf', {'BICHO': 'garrapata', 'HINCHA': '1'}),
    'garrapata_h2': ('bichos_ambar_sdf', {'BICHO': 'garrapata', 'HINCHA': '2'}),
    'garrapata_h3': ('bichos_ambar_sdf', {'BICHO': 'garrapata', 'HINCHA': '3'}),
    'rata_rey': ('rata_sdf', {'RATA_VAR': 'rey'}), 'rata_sombria': ('rata_sdf', {'RATA_VAR': 'sombria'}),
    'rata_drusa': ('rata_sdf', {'RATA_VAR': 'drusa'}), 'rata_cuarzo': ('rata_sdf', {'RATA_VAR': 'cuarzo'}),
    'rata_cloacas': ('rata_sdf', {'RATA_VAR': 'cloacas'}), 'rata_desguace': ('rata_sdf', {'RATA_VAR': 'desguace'}),
    'rata_chatarra': ('rata_sdf', {'RATA_VAR': 'chatarra'}),
    'jabali_colmillo': ('jabali_sdf', {'JABALI_VAR': 'colmillo'}),
    'jabali_colmillo_rotos': ('jabali_sdf', {'JABALI_VAR': 'colmillo', 'JABALI_ROTOS': '1'}),
    'jabali_ancestral': ('jabali_sdf', {'JABALI_VAR': 'ancestral'}),
    'jabali_ancestral_rotos': ('jabali_sdf', {'JABALI_VAR': 'ancestral', 'JABALI_ROTOS': '1'}),
    'jabali_ancestral_pelado': ('jabali_sdf', {'JABALI_VAR': 'ancestral', 'JABALI_PELADO': '1'}),
    'jabali_ancestral_pelado_rotos': ('jabali_sdf', {'JABALI_VAR': 'ancestral', 'JABALI_PELADO': '1', 'JABALI_ROTOS': '1'}),
    'acechador_sombra': ('acechador_mut_sdf', {'ACECHADOR_VAR': 'sombra'}),
    'acechador_cazador': ('acechador_mut_sdf', {'ACECHADOR_VAR': 'cazador'}),
    'arana_tejedora': ('arana_mutantes_sdf', {'ARANA_VAR': 'tejedora'}),
    'arana_tormentosa': ('arana_mutantes_sdf', {'ARANA_VAR': 'tormentosa'}),
    'segadora_sierra': ('segadora_mut_sdf', {'SEG_VAR': 'sierra'}), 'segadora_vendaval': ('segadora_mut_sdf', {'SEG_VAR': 'vendaval'}),
    'miconido_campana': ('miconido_mut_sdf', {'MIC_VAR': 'campana'}), 'miconido_florecido': ('miconido_mut_sdf', {'MIC_VAR': 'florecido'}),
    'ciempies_bicefalo': ('ciempies_mut_sdf', {'CIEM_VAR': 'bicefalo'}), 'ciempies_nudo': ('ciempies_mut_sdf', {'CIEM_VAR': 'nudo'}),
    'trent_ambarino': ('trent_mutantes_sdf', {'TRENT_VAR': 'ambarino'}),
    'trent_ambarino_sin_costra': ('trent_mutantes_sdf', {'TRENT_VAR': 'ambarino', 'TRENT_SIN_COSTRA': '1'}),
    'trent_espantajo': ('trent_mutantes_sdf', {'TRENT_VAR': 'espantajo'}),
    'escarabajo_iman': ('escarabajo_mut_sdf', {'ESC_VAR': 'iman'}),
}


# ------------------------------------------------------------
#  LA LAMINA (sin hornear): una fila por direccion; caer, en el suelo y levantarse
# ------------------------------------------------------------
def _foto(a):
    import importlib
    mod, anim, t, d = a
    m = importlib.import_module(mod)
    if mod == 'minotauro_sdf':
        return m.render(d, m.ANIMS[anim][4](t))
    from sdf_comun import render
    return render(m.MODELO, m.escena(m.ANIMS[anim][4](t)), d)


def lamina(cuerpo, salida, mod=None, dirs=(0, 2, 5)):
    from concurrent.futures import ProcessPoolExecutor
    from PIL import Image
    if cuerpo in VARIANTES:
        mod, variables = VARIANTES[cuerpo]
        for v in VARIANTES.values():
            for c in v[1]:
                os.environ.pop(c, None)
        os.environ.update(variables)   # (las lee al cargar)
    mod = mod or cuerpo + '_sdf'
    trabajos = []
    for d in dirs:
        trabajos.append((mod, 'idle', 0.0, d))
        for a in ('derribar', 'derribado', 'levantarse'):
            n = 6
            trabajos += [(mod, a, i / (n if a == 'derribado' else n - 1), d) for i in range(n)]
    with ProcessPoolExecutor(4) as ex:
        fotos = list(ex.map(_foto, trabajos))
    fotos = [f if isinstance(f, Image.Image) else Image.fromarray(f) for f in fotos]
    w, h = fotos[0].size
    cols = len(fotos) // len(dirs)
    im = Image.new('RGBA', (w * cols, h * len(dirs)), (62, 60, 70, 255))
    for i, f in enumerate(fotos):
        x, y = (i % cols) * w, (i // cols) * h
        if (i % cols) in range(7, 13):
            im.paste((74, 70, 60, 255), (x, y, x + w, y + h))
        im.alpha_composite(f.convert('RGBA'), (x, y))
    k = 2
    im = im.resize((im.width * k, im.height * k), Image.NEAREST)
    os.makedirs(salida, exist_ok=True)
    p = os.path.join(salida, 'derribo_%s.png' % cuerpo)
    im.save(p)
    print(p, im.size)


if __name__ == '__main__' and sys.argv[1:2] == ['lamina']:
    for c in sys.argv[2:]:
        lamina(c, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'salida', 'derribo'))
