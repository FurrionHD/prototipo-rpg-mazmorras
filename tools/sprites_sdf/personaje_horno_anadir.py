# ============================================================
#  personaje_horno_anadir.py -- (29/12) AÑADIR UNA ANIMACION A LAS CAPAS YA HORNEADAS sin rehornearlo todo.
#  Hornea solo esas animaciones (personaje_horno_todo.uno con solo_anims) en una carpeta aparte y las pega debajo de cada
#  atlas que ya hay (el json gana sus animaciones; si ya las tenia, se cambian). Copia el resultado a assets.
#    python personaje_horno_anadir.py <anim> <config> [config ...]
# ============================================================
import os, sys, json, shutil, subprocess, tempfile
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
HORNO = os.path.join(AQUI, '..', 'salida', 'sdf', 'horno')
ASSETS = os.path.join(AQUI, '..', '..', 'assets', 'sprites', 'player_sdf')


def _pegar(viejo_png, nuevo_png, anims_nuevas):
    """Pega el atlas nuevo debajo del viejo. Devuelve (atlas, json)."""
    jv = json.load(open(viejo_png[:-4] + '.json'))
    jn = json.load(open(nuevo_png[:-4] + '.json'))
    av, an = Image.open(viejo_png), Image.open(nuevo_png)
    if an.mode != av.mode:
        an = an.convert(av.mode)
    alto = av.height + 1
    atlas = Image.new(av.mode, (max(av.width, an.width), alto + an.height))
    atlas.paste(av, (0, 0)); atlas.paste(an, (0, alto))
    for a in jn['anims']:
        a['f'] = [[f[0], f[1] + alto] + f[2:] if f[2] > 0 else f for f in a['f']]
    nombres = {a['n'] for a in jn['anims']}
    jv['anims'] = [a for a in jv['anims'] if a['n'] not in nombres] + jn['anims']
    return atlas, jv


def rellenar(dest, anim):
    """Las capas que no tienen nada en esa animacion (la nueva salio VACIA) tambien la necesitan, vacia: si no, el juego
    les pone otro gesto (prueba_capas_a_la_par)."""
    jc = json.load(open(os.path.join(dest, 'cuerpo_1.00.json')))
    nuevas = [a for a in jc['anims'] if a['n'].rsplit('_', 1)[0] == anim]
    for f in os.listdir(dest):
        if not f.endswith('_1.00.json') or f == 'cuerpo_1.00.json':
            continue
        ruta = os.path.join(dest, f)
        js = json.load(open(ruta))
        tiene = {a['n'] for a in js['anims']}
        falta = [dict(a, f=[[0, 0, 0, 0, 0, 0]] * len(a['f'])) for a in nuevas if a['n'] not in tiene]
        if falta:
            js['anims'] += falta
            with open(ruta, 'w') as fh:
                json.dump(js, fh, separators=(',', ':'))


def anadir(anim, config):
    tiers = (1,) if config.startswith('punos') else (1, 2, 3)
    tmp = tempfile.mkdtemp(prefix='horno_anadir_')
    for t in tiers:
        env = dict(os.environ, HORNO_SAL=tmp)
        r = subprocess.run([sys.executable, os.path.join(AQUI, 'personaje_horno_todo.py'), 'uno', config, str(t), anim],
                           env=env, capture_output=True, text=True)
        if 'HECHO' not in r.stdout:
            print('FALLO', config, 't%d' % t, (r.stderr or r.stdout)[-600:]); return False
    nueva = os.path.join(tmp, config)
    for dest in (os.path.join(HORNO, config), os.path.join(ASSETS, config)):
        for f in sorted(os.listdir(nueva)):
            if not f.endswith('.png'):
                continue
            np_, vp = os.path.join(nueva, f), os.path.join(dest, f)
            if os.path.exists(vp) and os.path.exists(vp[:-4] + '.json'):
                atlas, js = _pegar(vp, np_, anim)
            else:
                atlas, js = Image.open(np_), json.load(open(np_[:-4] + '.json'))
            atlas.save(vp, optimize=True)
            with open(vp[:-4] + '.json', 'w') as fh:
                json.dump(js, fh, separators=(',', ':'))
        rellenar(dest, anim)
    shutil.rmtree(tmp, ignore_errors=True)
    print('HECHO', config, anim, flush=True)
    return True


if __name__ == '__main__':
    if sys.argv[1] == 'rellenar':   # rellenar <anim> <config...>: solo las vacias (lo ya horneado)
        for c in sys.argv[3:]:
            for dest in (os.path.join(HORNO, c), os.path.join(ASSETS, c)):
                rellenar(dest, sys.argv[2])
    else:
        for c in sys.argv[2:]:
            anadir(sys.argv[1], c)
