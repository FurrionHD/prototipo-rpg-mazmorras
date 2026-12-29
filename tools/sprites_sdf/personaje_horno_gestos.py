# ============================================================
#  personaje_horno_gestos.py -- CUANDO GOLPEA CADA GESTO NUEVO (27/12, paso 4 del plan de meter los personajes SDF).
#  La pelea espera al arma: arranca el gesto lo que tarda en tocar antes del golpe (CombatFX.IMPACTO_ANIM_MAPA). Con los
#  personajes nuevos cada gesto tiene su ritmo, asi que se saca aqui, por configuracion y gesto:
#     {"<config>": {"<gesto>": {"dur": s, "golpes": [s, ...]}}}       en <horno>/gestos.json
#  dur: lo que dura (fotogramas / fps del atlas); golpes: cuando toca el arma, de los efectos (camino.json: cortes, estocadas,
#  mazazos, escudazos, flechas, baston). Sin efecto (gritos, mantos...), a la mitad. Uso: python personaje_horno_gestos.py
# ============================================================
import os, sys, json
AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
from personaje_horno_todo import SAL, CONFIGS

CAMINO = os.path.join(AQUI, '..', 'salida', 'sdf', 'efectos', 'camino.json')


def _golpes(g):
    """Las fracciones de la animacion (0-1) en las que toca el arma, de una entrada de camino.json."""
    t = []
    for c in g.get('cortes') or []:
        t += list(c.get('golpes') or [])
    for e in g.get('estocadas') or []:
        if e.get('golpe') is not None:
            t.append(e['golpe'])
    for k in ('maza_fx', 'flechas', 'baston_fx'):
        for e in g.get(k) or []:
            v = e.get('t') if isinstance(e, dict) else None
            if isinstance(v, (int, float)):
                t.append(v)
    for e in g.get('escudazos') or []:
        v = e.get('t')
        if isinstance(v, list) and v:
            t.append(v[-1])
    return sorted(set(round(float(x), 4) for x in t))


def main():
    camino = {g['nombre']: g for g in json.load(open(CAMINO))} if os.path.exists(CAMINO) else {}
    out = {}
    for cfg in CONFIGS:
        ruta = os.path.join(SAL, cfg, 'cuerpo_1.00.json')
        if not os.path.exists(ruta):
            continue
        js = json.load(open(ruta))
        g_cfg = {}
        for a in js['anims']:
            base, d = a['n'].rsplit('_', 1)
            if d != '0' or base in g_cfg:
                continue
            n = len(a['f']); fps = float(a['fps'])
            dur = n / fps
            fr = _golpes(camino[cfg + '_' + base]) if (cfg + '_' + base) in camino else []
            g_cfg[base] = {'dur': round(dur, 3), 'golpes': [round(min(f, 1.0) * dur, 3) for f in fr] or [round(dur * 0.5, 3)]}   # (las flechas siguen volando: se cuenta al soltar)
        out[cfg] = g_cfg
    with open(os.path.join(SAL, 'gestos.json'), 'w') as f:
        json.dump(out, f, separators=(',', ':'))
    print('GESTOS', len(out), 'configuraciones', sum(len(v) for v in out.values()), 'gestos')


if __name__ == '__main__':
    main()
