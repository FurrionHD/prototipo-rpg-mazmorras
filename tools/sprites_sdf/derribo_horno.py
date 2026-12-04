# EL HORNO DEL DERRIBO: las tres hojas (derribar, derribado, levantarse) de TODOS los que se pueden derribar, uno detras de otro
# (derribo.py: CUERPOS de siempre y VARIANTES). Con nombres, solo esos.   python derribo_horno.py [rata jabali_colmillo ...]
import os
import subprocess
import sys
import time

import derribo

HOJAS = ['derribar', 'derribado', 'levantarse']
NORMALES = ['rata', 'jabali', 'trent', 'miconido', 'arana', 'ciempies', 'escarabajo', 'aberracion', 'segadora', 'acechador']
TODOS = {n: (n + '_sdf', {}) for n in NORMALES}
TODOS.update(derribo.VARIANTES)
TODOS['minotauro'] = ('minotauro_sdf', {})
TODOS['minotauro_roto'] = ('minotauro_sdf', {})

if __name__ == '__main__':
    aqui = os.path.dirname(os.path.abspath(__file__))
    mal = []
    limpio = {k: v for k, v in os.environ.items() if not any(k in x[1] for x in derribo.VARIANTES.values())}
    for n in sys.argv[1:] or list(TODOS):
        mod, variables = TODOS[n]
        t = time.time()
        orden = [sys.executable, os.path.join(aqui, mod + '.py')] + (['roto'] if n == 'minotauro_roto' else []) + HOJAS
        r = subprocess.run(orden, cwd=os.path.join(aqui, '..', '..'), env=dict(limpio, **variables), capture_output=True, text=True)
        bien = r.returncode == 0
        print('%-32s %s %5.0f s' % (n, 'ok ' if bien else 'MAL', time.time() - t), '' if bien else r.stderr[-400:], flush=True)
        if not bien:
            mal.append(n)
    print('TODO HORNEADO' if not mal else 'MAL: %s' % mal)
