# ABRE GODOT SIN QUE SE VEA (13/12, el jefe: "la estas abriendo aqui abajo"). El motor no deja nacer fuera de la pantalla y el juego
# tarda en cargar: hasta entonces la ventana se quedaba gris en medio. Aqui se aparta desde fuera nada mas nacer, y sin robar el raton.
#   python tools/fuera_de_pantalla.py <segundos como mucho> <registro.log> <argumentos de godot...>
import ctypes, glob, os, subprocess, sys, time
from ctypes import wintypes

u = ctypes.WinDLL("user32", use_last_error=True)
TIPO = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
SIN_TAMANO, SIN_ORDEN, SIN_FOCO = 0x0001, 0x0004, 0x0010


def ventanas(pid):
    out = []
    def una(h, _l):
        p = wintypes.DWORD()
        u.GetWindowThreadProcessId(wintypes.HWND(h), ctypes.byref(p))
        if p.value == pid:
            out.append(h)
        return True
    u.EnumWindows(TIPO(una), 0)
    return out


def apartar(pid):
    for h in ventanas(pid):
        r = wintypes.RECT()
        u.GetWindowRect(wintypes.HWND(h), ctypes.byref(r))
        if r.left > -3000 and r.right > r.left:
            u.SetWindowPos(wintypes.HWND(h), None, -4000, 0, 0, 0, SIN_TAMANO | SIN_ORDEN | SIN_FOCO)


def main():
    tope, registro, args = float(sys.argv[1]), os.path.abspath(sys.argv[2]), sys.argv[3:]
    exe = [e for e in glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine*\Godot*win64.exe")) if "console" not in e][0]
    si = subprocess.STARTUPINFO()
    si.dwFlags, si.wShowWindow = subprocess.STARTF_USESHOWWINDOW, 4   # enseñarla sin activarla
    p = subprocess.Popen([exe, "--position", "5000,5000", "--log-file", registro] + args, startupinfo=si)
    t0 = time.time()
    while p.poll() is None:
        apartar(p.pid)
        if time.time() - t0 > tope:
            p.kill()
            print("CORTADO a los %d s" % tope)
            return 124
        time.sleep(0.004 if time.time() - t0 < 8 else 0.1)
    print("fin %d en %d s" % (p.returncode, time.time() - t0))
    return p.returncode


sys.exit(main())
