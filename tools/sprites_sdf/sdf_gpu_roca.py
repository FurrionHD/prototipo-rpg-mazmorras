# LA ROCA FACETADA EN LA GRAFICA (09/12): la pieza del coloso (coloso_versiones.sd_roca) caia entera a la CPU ("raro").
# Las mismas cuentas que sd_roca: q = ((P - c) @ R) / r; d = max_j(q . N_j) - 1; max(d * min(r), elipsoide(c, r * redondeo)).
# Las rocas tienen distinto numero de caras: se rellenan repitiendo la primera normal (el max no cambia).
import numpy as np
import torch


def params(fotos, ids, ten):
    """[pieza, fotograma, ...] de cada parametro: c, r, R, N (rellenada a las caras de la que mas tiene), redondeo."""
    leidas = [[f.leidas[i] for f in fotos] for i in ids]
    M = max(len(np.asarray(x[3])) for fila in leidas for x in fila)

    def caras(N):
        N = np.asarray(N, dtype=float)
        return np.concatenate([N, np.repeat(N[:1], M - len(N), axis=0)]) if len(N) < M else N

    c = np.array([[np.asarray(x[1], dtype=float) for x in fila] for fila in leidas])
    r = np.array([[np.asarray(x[2], dtype=float) for x in fila] for fila in leidas])
    N = np.array([[caras(x[3]) for x in fila] for fila in leidas])
    R = np.array([[np.asarray(x[4], dtype=float) for x in fila] for fila in leidas])
    red = np.array([[float(x[5]) for x in fila] for fila in leidas])
    return ten(c), ten(r), ten(R), ten(N), ten(red)


def distancia(px, py, pz, par):
    """px, py, pz: [pieza, fotograma, rayo]; par: los de params, ya como [pieza, fotograma, 1, ...]."""
    c, r, R, N, red = par
    vx = px - c[..., 0]; vy = py - c[..., 1]; vz = pz - c[..., 2]
    rx_ = r[..., 0]; ry_ = r[..., 1]; rz_ = r[..., 2]
    # (P - c) @ R: la columna k de R
    qx = (vx * R[..., 0, 0] + vy * R[..., 1, 0] + vz * R[..., 2, 0]) / rx_
    qy = (vx * R[..., 0, 1] + vy * R[..., 1, 1] + vz * R[..., 2, 1]) / ry_
    qz = (vx * R[..., 0, 2] + vy * R[..., 1, 2] + vz * R[..., 2, 2]) / rz_
    d = None
    for j in range(N.shape[-2]):
        e = qx * N[..., j, 0] + qy * N[..., j, 1] + qz * N[..., j, 2]
        d = e if d is None else torch.maximum(d, e)
    del qx, qy, qz
    d = (d - 1.0) * torch.minimum(torch.minimum(rx_, ry_), rz_)
    # el elipsoide de radios r * redondeo (como sdf_comun.sd_elipsoide)
    ex_ = rx_ * red; ey_ = ry_ * red; ez_ = rz_ * red
    ax = vx / ex_; ay = vy / ey_; az = vz / ez_
    k0 = torch.sqrt(ax * ax + ay * ay + az * az)
    ax /= ex_; ay /= ey_; az /= ez_
    k1 = torch.sqrt(ax * ax + ay * ay + az * az)
    eli = k0 * (k0 - 1.0) / torch.clamp(k1, min=1e-6)
    return torch.maximum(d, eli)
