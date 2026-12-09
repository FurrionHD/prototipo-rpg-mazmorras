# HORNEAR CON MAS LIENZO, DE PRUEBA (09/12): el mismo bicho con su lienzo agrandado, en otra carpeta (no toca los assets).
# Uso: LIENZO_DE=gargola_sdf LIENZO_MAS=arr,aba,izq,der python tools/sprites_sdf/lienzo_mas.py <salida> anim [anim ...]
# (Para chillon_mut_sdf, ademas su VAR=pina.) Los pies se mueven con lo que se añade arriba e izquierda: el bicho queda igual.
# Los procesos del horno importan ESTE modulo por nombre: el lienzo se cambia aqui, al importarlo, y les llega a todos.
import importlib
import os
import sys

_orig = importlib.import_module(os.environ['LIENZO_DE'])
_arr, _aba, _izq, _der = (int(v) for v in os.environ.get('LIENZO_MAS', '0,0,0,0').split(','))
if not getattr(_orig.MODELO, '_lienzo_mas', False):
    _m = _orig.MODELO
    _m.W += _izq + _der
    _m.H += _arr + _aba
    _m.OX += _izq
    _m.OY += _arr
    _m._lienzo_mas = True
globals().update({k: v for k, v in vars(_orig).items() if not k.startswith('__')})

if __name__ == '__main__':
    from sdf_comun import hornear
    salida = sys.argv[1].rstrip('/') + '/'
    hornear('lienzo_mas', sys.argv[2:] or list(_orig.ANIMS.keys()), salida, salida + 'vistas/')
