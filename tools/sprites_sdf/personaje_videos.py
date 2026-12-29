# ============================================================
#  personaje_videos.py -- LOS GIF DE UNA CARPETA, EN UN SOLO VIDEO MP4 (21/12, el jefe: "para wasap": WhatsApp no anima los GIF).
#  Cada GIF dos veces seguidas, con su nombre encima, a 30 fps, H.264 (lo que reproduce cualquier movil). Pixel sin suavizar.
#  Uso: python tools/sprites_sdf/personaje_videos.py hacha:con_efecto dos:generico ...
#    -> tools/salida/sdf/personajes/<carpeta clara del arma, personaje_carpetas.py>/videos/<carpeta>_<con_efecto|generico...>.mp4
# ============================================================
import sys, os, glob, subprocess
from PIL import Image, ImageDraw, ImageFont, ImageSequence
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from personaje_laminas import SALIDA, FONDO
import personaje_carpetas as carpetas

FPS = 30
ANCHO_MAX = 1280
VUELTAS = 2
TITULO = 56   # alto de la franja del nombre


def _cuadros(ruta):
    im = Image.open(ruta)
    return [(f.convert('RGBA'), f.info.get('duration', 100)) for f in ImageSequence.Iterator(im)]


def video(arma, carpeta):
    gifs = sorted(glob.glob(os.path.join(SALIDA, carpetas.carpeta(arma), carpeta, '*.gif')))
    if not gifs:
        print(arma, carpeta, ': no hay GIF'); return
    clips = [(os.path.basename(g)[:-4], _cuadros(g)) for g in gifs]
    W = max(c[0][0].width for _, c in clips); H = max(c[0][0].height for _, c in clips)
    k = min(1.0, ANCHO_MAX / W)
    W2, H2 = int(W * k) // 2 * 2, (int(H * k) + TITULO) // 2 * 2
    try:
        letra = ImageFont.truetype('arial.ttf', 34)
    except OSError:
        letra = ImageFont.load_default()
    os.makedirs(os.path.join(SALIDA, carpetas.carpeta(arma), 'videos'), exist_ok=True)
    sal = os.path.join(SALIDA, carpetas.carpeta(arma), 'videos', '%s_%s.mp4' % (carpetas.carpeta(arma), carpeta))
    ff = subprocess.Popen(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', '%dx%d' % (W2, H2),
                           '-r', str(FPS), '-i', '-', '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '18', '-movflags', '+faststart', sal],
                          stdin=subprocess.PIPE)
    for nombre, cuadros in clips:
        hechos = []
        for im, ms in cuadros:
            lienzo = Image.new('RGB', (W2, H2), FONDO[:3])
            g = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.NEAREST)
            lienzo.paste(g, ((W2 - g.width) // 2, TITULO + (H2 - TITULO - g.height) // 2), g)
            ImageDraw.Draw(lienzo).text((W2 // 2, TITULO // 2), nombre.replace('_', ' '), fill=(235, 230, 220), font=letra, anchor='mm')
            hechos.append((lienzo.tobytes(), ms))
        t = 0.0
        for _ in range(VUELTAS):
            for b, ms in hechos:   # cada cuadro, los fotogramas de video que le tocan por su duracion
                t += ms
                n = int(round(t * FPS / 1000.0)); t -= n * 1000.0 / FPS
                for _ in range(n):
                    ff.stdin.write(b)
    ff.stdin.close(); ff.wait()
    print(sal)


if __name__ == '__main__':
    for x in sys.argv[1:]:
        video(*x.split(':'))
