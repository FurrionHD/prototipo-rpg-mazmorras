# VIDEO de la animacion de poner y quitar el set de runas (18/12), con su sonido, en material/videos crear/runas.mp4.
#   python tools/video_runa.py
# Como tools/videos_crear.py: graba con --write-movie fuera de pantalla y lo pasa a mp4 con ffmpeg.
import glob
import os
import subprocess
import sys
import tempfile

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DESTINO = os.path.join(RAIZ, "material", "videos crear")
FFMPEG = glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Microsoft\WinGet\Packages\Gyan.FFmpeg*\ffmpeg*\bin\ffmpeg.exe"))[0]

os.makedirs(DESTINO, exist_ok=True)
with tempfile.TemporaryDirectory() as tmp:
	avi = os.path.join(tmp, "v.avi")
	subprocess.run([sys.executable, os.path.join(RAIZ, "tools", "fuera_de_pantalla.py"), "300", os.path.join(tmp, "v.log"), "--path", RAIZ,
		"--resolution", "1280x720", "--write-movie", avi, "--fixed-fps", "60", "res://tools/ver_anim_runa.tscn"],
		env=dict(os.environ, RUNA_SALIR="1"), cwd=RAIZ)
	mp4 = os.path.join(DESTINO, "runas.mp4")
	subprocess.run([FFMPEG, "-y", "-v", "error", "-ss", "0.1", "-i", avi, "-af", "volume=8dB,alimiter=limit=0.9", "-c:v", "libx264",
		"-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", mp4], check=True)
	print("%s  %.1f MB" % (mp4, os.path.getsize(mp4) / 1e6))
