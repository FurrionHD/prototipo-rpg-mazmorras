# ============================================================
#  sdf_gpu_rejilla.py -- LAS PIEZAS QUE LA GRAFICA NO SABE LEER, EN UNA REJILLA 3D (26/12/2026)
#  El jefe: "el horno tarda demasiado, solo son imagenes 2D". El 85 % del tiempo se iba en las piezas escritas a mano
#  en numpy (la hoja, la vaina, el escudo, el pelo...): en cada paso de cada rayo los puntos bajaban a la CPU y volvian.
#  Ahora cada una se cuenta UNA vez en una rejilla fina de su espacio (el del hueso: es la misma en todos los fotogramas,
#  solo se mueve el hueso) y la grafica la lee como una textura 3D (trilineal). Fuera de su caja, la distancia a la caja,
#  que nunca es mas larga que la de verdad (el rayo no se salta nada). Vale para cualquier pieza: personajes y bichos.
#  REJILLA=0 vuelve a lo de antes (sdf_gpu_personaje.raros).
# ============================================================
import os, hashlib
import numpy as np
import torch
import torch.nn.functional as F

PASO = float(os.environ.get('REJILLA_PASO', 0.06))   # el pixel del personaje es ~0,19
BUSCA, GRUESO = 32.0, 0.8                              # donde se busca la pieza la primera vez, y con que paso
_CACHE = {}                                            # clave de la pieza -> (rejilla [1,1,Z,Y,X], minimo, maximo)


def _huella(v, h, vistos):
    if isinstance(v, np.ndarray):
        h.update(b'A'); h.update(str(v.dtype).encode()); h.update(str(v.shape).encode()); h.update(np.ascontiguousarray(v).tobytes())
    elif isinstance(v, (int, float, bool, str, bytes, type(None))):
        h.update(repr((type(v).__name__, v)).encode())
    elif isinstance(v, (tuple, list)):
        h.update(b'(')
        for x in v: _huella(x, h, vistos)
        h.update(b')')
    elif isinstance(v, dict):   # (26/12) las medidas del cuerpo (H en personaje_prueba_sdf.escena): nuevo en cada escena,
        h.update(b'{')          # y sin leerlo cada postura hacia su rejilla (las mangas de malla llenaban la grafica)
        for k in sorted(v, key=repr): _huella(k, h, vistos); _huella(v[k], h, vistos)
        h.update(b'}')
    elif callable(v) and hasattr(v, '__code__'):
        if id(v) in vistos:
            h.update(b'R'); return
        vistos.add(id(v))
        c = v.__code__
        h.update(c.co_code); h.update(repr(c.co_consts).encode()); h.update(repr(c.co_names).encode())
        for cel in (v.__closure__ or ()):
            try: _huella(cel.cell_contents, h, vistos)
            except ValueError: h.update(b'vacia')
        _huella(v.__defaults__ or (), h, vistos)
        for nom in c.co_names:   # lo que lee de su modulo (constantes y funciones)
            g = v.__globals__.get(nom)
            if isinstance(g, (np.ndarray, int, float)) or (callable(g) and hasattr(g, '__code__') and g.__module__ == v.__module__):
                h.update(nom.encode()); _huella(g, h, vistos)
    else:
        h.update(repr(type(v)).encode()); h.update(str(id(v)).encode())   # lo que no se sabe leer: sin compartir


def clave(fn):
    h = hashlib.blake2b(digest_size=16); _huella(fn, h, set())
    return h.hexdigest()


def _eval(fn, pts):
    out = np.empty(len(pts))
    for k in range(0, len(pts), 1 << 20):
        out[k:k + (1 << 20)] = fn(pts[k:k + (1 << 20)])
    return out


def _hornear(fn, dispositivo, tipo):
    ej = np.arange(-BUSCA, BUSCA + 1e-9, GRUESO)
    X, Y, Z = np.meshgrid(ej, ej, ej, indexing='ij')
    pts = np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1)
    d = _eval(fn, pts)
    cerca = d < GRUESO
    if not cerca.any():
        return None
    lo = pts[cerca].min(0) - GRUESO - 0.3; hi = pts[cerca].max(0) + GRUESO + 0.3
    n = np.ceil((hi - lo) / PASO).astype(int) + 1
    hi = lo + (n - 1) * PASO
    xs, ys, zs = (np.linspace(lo[i], hi[i], n[i]) for i in range(3))
    Zg, Yg, Xg = np.meshgrid(zs, ys, xs, indexing='ij')   # [Z, Y, X], como pide grid_sample
    v = _eval(fn, np.stack([Xg.ravel(), Yg.ravel(), Zg.ravel()], 1)).reshape(n[2], n[1], n[0])
    g = torch.as_tensor(v, device=dispositivo, dtype=tipo)[None, None]
    return g, torch.as_tensor(lo, device=dispositivo, dtype=tipo), torch.as_tensor(hi, device=dispositivo, dtype=tipo)


def rejilla(fn, dispositivo, tipo):
    try:
        return fn._rejilla   # ya mirada (raros se llama en cada paso del rayo)
    except AttributeError:
        pass
    k = clave(fn)
    if k not in _CACHE:
        _CACHE[k] = _hornear(fn, dispositivo, tipo)
    try:
        fn._rejilla = _CACHE[k]
    except AttributeError:
        pass
    return _CACHE[k]


def distancia(r, qx, qy, qz):
    """La pieza en esos puntos (cualquier forma de tensor)."""
    if r is None:
        return torch.full_like(qx, 1e3)
    g, lo, hi = r
    forma = qx.shape
    x, y, z = qx.reshape(-1), qy.reshape(-1), qz.reshape(-1)
    cx = torch.minimum(torch.maximum(x, lo[0]), hi[0]); cy = torch.minimum(torch.maximum(y, lo[1]), hi[1])
    cz = torch.minimum(torch.maximum(z, lo[2]), hi[2])
    fuera = torch.sqrt((x - cx) ** 2 + (y - cy) ** 2 + (z - cz) ** 2)
    nx = (cx - lo[0]) / (hi[0] - lo[0]) * 2 - 1; ny = (cy - lo[1]) / (hi[1] - lo[1]) * 2 - 1
    nz = (cz - lo[2]) / (hi[2] - lo[2]) * 2 - 1
    s = F.grid_sample(g, torch.stack([nx, ny, nz], -1).view(1, 1, 1, -1, 3), mode='bilinear', align_corners=True)
    return (s.view(-1) + fuera).view(forma)


def raros(lo, D, qx, qy, qz, fs, ten):
    """Lo mismo que sdf_gpu_personaje.raros, pero en la grafica: por pieza, los fotogramas que comparten rejilla juntos."""
    fl = fs.tolist()
    for i in lo.raros:
        h = lo.hueso_de[i]
        por = {}
        for j, f in enumerate(fl):
            fn = lo.fotos[f].L[i][0]
            r = rejilla(fn, qx.device, qx.dtype)
            por.setdefault(id(r) if r is not None else 0, (r, []))[1].append(j)
        for r, js in por.values():
            if len(js) == len(fl):
                D[i] = distancia(r, qx[h], qy[h], qz[h])
            else:
                D[i, js] = distancia(r, qx[h, js], qy[h, js], qz[h, js])
