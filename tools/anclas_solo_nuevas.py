# TRAS anclas_hongos.py: en algunos PC rebautiza TODAS las anclas con los mismos datos (14/12). Esto deja las que ya estaban en git
# como estaban y solo añade las de las hojas nuevas al indice.   python tools/anclas_solo_nuevas.py
import os, re, subprocess
D = 'assets/sprites/hongos/'
I = D + 'indice.tres'
git = lambda *a: subprocess.run(['git', *a], capture_output=True, text=True, encoding='utf-8').stdout
lineas = lambda s: dict(re.findall(r'^"(res://assets/sprites/[^"]+)": "([^"]+)"', s, re.M))
nuevo, viejo = lineas(open(I, encoding='utf-8').read()), lineas(git('show', 'HEAD:' + I))
faltan = {k: v for k, v in nuevo.items() if k not in viejo}
datos = {v: open(D + v.split('/')[-1], 'rb').read() for v in set(faltan.values())}
git('checkout', '--', D); git('clean', '-fdq', D)
s = open(I, encoding='utf-8', newline='').read(); nl = '\r\n' if '\r\n' in s else '\n'; ls = s.split(nl)
for k, v in sorted(faltan.items()):
    l = '"%s": "%s",' % (k, v)
    ls.insert(next(i for i, x in enumerate(ls) if x.startswith('"res') and x > l), l)
open(I, 'w', encoding='utf-8', newline='').write(nl.join(ls))
for v, b in datos.items():
    open(D + v.split('/')[-1], 'wb').write(b)
print('anclas nuevas:', sorted(k.split('/')[-1] for k in faltan))
