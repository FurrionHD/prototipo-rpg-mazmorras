# INVENTARIO de las habilidades de ARMA y ESCUDO con sus nodos, leido de los .tres (21/12): para hacer los gestos de los personajes
# nuevos y apuntar los sonidos sin dejarse ninguno.   python tools/inventario_habilidades.py [parte del nombre del arma]
import re, os, sys, glob
sys.stdout.reconfigure(encoding='utf-8')
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
leer = lambda f: open(f, encoding='utf-8').read()
FX = leer(R + '/scripts/fx/combat_fx.gd')
EST = {}
i = 0
_enum = re.sub(r'#.*', '', re.search(r'enum Estilo\s*\{(.*?)\}', leer(R + '/scripts/fx/fx_combate/tablas_fx.gd'), re.S)[1])
for x in [x.strip() for x in _enum.split(',') if x.strip()]:
    n, _, v = [y.strip() for y in x.partition('=')]
    i = int(v) if v else i
    EST[i] = n; i += 1
GESTO = {}
for m in re.finditer(r'Estilo\.([A-Z0-9_]+):\s*"([a-z_0-9]+)"', FX):
    GESTO.setdefault(m[1], m[2])


def campo(t, n, d=''):
    m = re.search(r'^%s = (.*)$' % n, t, re.M)
    return m[1].strip('"') if m else d


def habilidad(ruta):
    t = leer(ruta); cola = t[t.index('[resource]'):]
    e = EST.get(int(campo(cola, 'fx_estilo', '0')), '?')
    nodos = [(campo(b, 'nombre'), campo(b, 'cambios')) for b in re.split(r'\n(?=\[)', t) if 'nodo_mejora' in b and 'cambios' in b and '&"linea_' not in b.split('padres')[0]]
    v = {}
    for n, c in nodos:
        c = re.sub(r'"potencia(_coste)?": \["presupuesto", [\d.]+\],? ?|"', '', c).strip('{}, ')
        v[(n, c)] = 1
    return campo(cola, 'nombre'), e, GESTO.get(e, '-'), campo(cola, 'golpes_min', '1') + '-' + campo(cola, 'golpes_max', '1'), campo(cola, 'descripcion'), list(v)


if __name__ == '__main__':
    vistas = set()
    for f in sorted(glob.glob(R + '/resources/weapons/*.tres') + glob.glob(R + '/resources/shields/*.tres') + glob.glob(R + '/resources/wands/*.tres')):
        habs = [h for h in re.findall(r'res://(resources/abilities/[a-z_0-9]+\.tres)', leer(f))]
        if len(sys.argv) > 1 and sys.argv[1] not in f or tuple(habs) in vistas:
            continue
        vistas.add(tuple(habs))
        print('\n## %s' % os.path.basename(f)[:-5])
        for h in habs:
            n, e, g, k, d, nodos = habilidad(R + '/' + h)
            print('# %s [%s -> %s] golpes %s: %s' % (n, e, g, k, d))
            for a, c in nodos:
                if c:
                    print('   - %s: %s' % (a, c[:150]))
