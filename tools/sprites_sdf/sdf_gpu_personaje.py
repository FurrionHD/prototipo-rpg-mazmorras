# ============================================================
#  sdf_gpu_personaje.py -- LAS PIEZAS DE LOS PERSONAJES NUEVOS EN LA GRAFICA (21/12/2026). El jefe: "mejor dejarlo ya
#  funcionando con el horno bueno" (con ropa, pelos, bocas y poses, en la CPU serian dias). Tres cosas que sdf_gpu no leia:
#   - LA CABEZA ABOMBADA (personaje_cabeza.abombar): la pieza es la de siempre con la Y estirada por delante. La sonda devuelve
#     la pieza de dentro con MARCA al final, y aqui se estira la Y antes de medir.
#   - LA HOJA DEL HACHA de los personajes (personaje_hacha.sd_hoja): la media luna con barba, la misma cuenta.
#   - LA CINTA (personaje_fundas._cinta): la correa pegada a otras piezas del mismo hueso; sale de sus distancias, que ya estan.
# ============================================================
import torch


class _Marca:
    pass

MARCA = _Marca()   # (la ultima cosa de lo que devuelve la sonda de una pieza abombada)
MARGEN = float(__import__("os").environ.get("MARGEN", 3.0))   # (21/12) dentro de esto, la de verdad: la sombra de contacto mira algo lejos


def es_abombada(leida):
    return isinstance(leida, tuple) and len(leida) > 1 and leida[-1] is MARCA


def abombar(py, mask):
    """py: [pieza, fotograma, rayo]; mask: [pieza] bool. Como personaje_cabeza._llevar."""
    import personaje_cabeza as c
    y = py - c.EJE
    return torch.where(mask[:, None, None] & (y > 0), c.EJE + y / c.ABOMBA, py)


def hoja(px, py, pz, par):
    """Como personaje_hacha.sd_hoja; par = (m,) como [pieza, fotograma, 1, 3]."""
    import personaje_hacha as h
    m, = par
    u = px - m[..., 0]; v = py - m[..., 1] - h.CABEZA
    k = torch.clamp(u / h.HASTA_FILO, 0.0, 1.0)
    d = torch.maximum(torch.maximum(v - (1.0 + 2.2 * k ** 1.7), (-1.0 - 3.1 * k ** 1.5) - v),
                      torch.maximum(-u, u - (h.HASTA_FILO - 0.1 * (v + 0.35) ** 2)))
    lado = (pz - m[..., 2]).abs() - (0.72 - 0.09 * torch.clamp(u, 0.0, 4.2))
    return torch.maximum(d, lado) * 0.7


def cintas(lo, D, qx, qy, qz, fs, ten):
    """Las correas, despues de las demas piezas (salen de sus distancias). Todo el lote a la vez."""
    fl = fs.tolist()
    for i in lo.cintas:
        h = lo.hueso_de[i]
        leidas = [lo.fotos[f].leidas[i] for f in fl]
        q = ten([x[1] for x in leidas])[:, None, :]; n = ten([x[2] for x in leidas])[:, None, :]
        grueso = ten([x[3] for x in leidas])[:, None]; ancho = ten([x[4] for x in leidas])[:, None]
        por_base = {}
        for j, x in enumerate(leidas):
            por_base.setdefault(tuple(x[5]), []).append(j)
        d = torch.empty_like(qx[h])
        for base, js in por_base.items():
            d[js] = D[list(base)][:, js].amin(0)
        plano = ((qx[h] - q[..., 0]) * n[..., 0] + (qy[h] - q[..., 1]) * n[..., 1] + (qz[h] - q[..., 2]) * n[..., 2]).abs() - ancho
        D[i] = torch.maximum(d - grueso, plano) * 0.9


def raros(lo, D, qx, qy, qz, fs, ten):
    """Las piezas que la grafica no lee (el pelo, que tendra muchos peinados): numpy SOLO en los rayos que caen dentro de su
    esfera ('cota' = centro, radio; la pone personaje_cabeza.abombar), y de una vez para todos los fotogramas con la misma
    'clave' (la misma cabeza). Fuera, la distancia a esa esfera, que nunca es mas larga que la de verdad."""
    fl = fs.tolist()
    for i in lo.raros:
        h = lo.hueso_de[i]
        fns = [lo.fotos[f].L[i][0] for f in fl]
        if any(getattr(fn, 'cota', None) is None or getattr(fn, 'clave', None) is None for fn in fns):
            for j, fn in enumerate(fns):   # la de siempre: numpy en todos los rayos, de uno en uno
                qq = torch.stack([qx[h, j], qy[h, j], qz[h, j]], dim=1).double().cpu().numpy()
                D[i, j] = ten(fn(qq))
            continue
        c, r = fns[0].cota
        s = torch.sqrt((qx[h] - c[0]) ** 2 + (qy[h] - c[1]) ** 2 + (qz[h] - c[2]) ** 2) - r
        dentro = s < MARGEN
        por_clave = {}
        for j, fn in enumerate(fns):
            por_clave.setdefault(fn.clave, (fn, []))[1].append(j)
        for fn, js in por_clave.values():
            M = torch.zeros_like(dentro); M[js] = dentro[js]
            pts = torch.stack([qx[h][M], qy[h][M], qz[h][M]], dim=1)
            if len(pts):
                s[M] = ten(fn(pts.double().cpu().numpy()))
        D[i] = s
