# ============================================================
#  personaje_horno_nuevos.py -- (30/12) HORNEAR LO NUEVO sin rehornear lo de siempre:
#   - del HOMBRE, solo las capas que aun no hay (los 8 peinados, las 8 ropas y su cuero): personaje_horno_todo.uno
#     se salta lo que ya esta en tools/salida/sdf/horno;
#   - de la MUJER (CUERPO=mujer), su cuerpo, su ropa, su cuero y sus armaduras (el pelo, el arma, la funda, el escudo
#     y los objetos son los del hombre: no se deforman), en tools/salida/sdf/horno_mujer.
#  Al acabar cada configuracion copia a assets/sprites/player_sdf/<config>/ las capas nuevas (las de mujer con
#  'mujer_' delante). Se puede relanzar: lo HECHO (progreso.txt) no se repite.
#    python personaje_horno_nuevos.py [procesos]
# ============================================================
import os, sys, time, shutil, subprocess

AQUI = os.path.dirname(os.path.abspath(__file__))
SALIDA = os.path.join(AQUI, '..', 'salida', 'sdf')
ASSETS = os.path.join(AQUI, '..', '..', 'assets', 'sprites', 'player_sdf')
sys.path.insert(0, AQUI)
from personaje_horno_todo import CONFIGS

DE_MUJER = ('cuerpo', 'torso_', 'piernas_', 'detalle_', 'armadura_')


def de_mujer(clave):
    return clave.startswith(DE_MUJER)


def _copiar(cuerpo, config):
    sal = os.path.join(SALIDA, 'horno' if cuerpo == 'hombre' else 'horno_mujer', config)
    dest = os.path.join(ASSETS, config)
    n = 0
    for f in sorted(os.listdir(sal)):
        if not f.endswith(('_1.00.png', '_1.00.json')):
            continue
        if cuerpo == 'hombre':
            if f.startswith('cuerpo') or os.path.exists(os.path.join(dest, f)):
                continue   # lo de siempre se queda como esta en el juego
            nombre = f
        else:
            nombre = 'mujer_' + f
        shutil.copyfile(os.path.join(sal, f), os.path.join(dest, nombre)); n += 1
    return n


def todo(procesos=3):
    prog = os.path.join(SALIDA, 'horno_nuevos_progreso.txt')
    hechos = set()
    if os.path.exists(prog):
        hechos = {tuple(l.split()[1:3]) for l in open(prog) if l.startswith('HECHO')}
    trabajos = [(cu, c) for cu in ('hombre', 'mujer') for c in CONFIGS if (cu, c) not in hechos]
    vivos, t0 = [], time.time()
    while trabajos or vivos:
        while trabajos and len(vivos) < procesos:
            cu, c = trabajos.pop(0)
            env = dict(os.environ, CUERPO=cu)
            if cu == 'mujer':
                env['HORNO_SAL'] = os.path.join(SALIDA, 'horno_mujer')
            log = open(os.path.join(SALIDA, 'horno_nuevos_log_%s_%s.txt' % (cu, c)), 'w')
            vivos.append((cu, c, log, subprocess.Popen([sys.executable, os.path.join(AQUI, 'personaje_horno_todo.py'), 'uno', c, '1'],
                                                        env=env, stdout=log, stderr=subprocess.STDOUT, cwd=AQUI)))
        time.sleep(5)
        for v in list(vivos):
            cu, c, log, pr = v
            if pr.poll() is None:
                continue
            log.close(); vivos.remove(v)
            ok = pr.returncode == 0
            n = _copiar(cu, c) if ok else 0
            with open(prog, 'a') as f:
                f.write('%s %s %s codigo %d copiadas %d minutos %.1f\n' % ('HECHO' if ok else 'FALLO', cu, c, pr.returncode, n, (time.time() - t0) / 60))
    with open(prog, 'a') as f:
        f.write('TODO TERMINADO minutos %.1f\n' % ((time.time() - t0) / 60))


if __name__ == '__main__':
    todo(int(sys.argv[1]) if len(sys.argv) > 1 else 3)
