# VIDEOS PARA ENSEÑAR (Discord, 15/12): uno por oficio y uno por refinado, con su sonido, en material/videos crear/.
#   python tools/videos_crear.py [nombre ...]
# Graba con --write-movie fuera de pantalla (tools/fuera_de_pantalla.py) y lo pasa a mp4 con ffmpeg.
import glob
import json
import os
import subprocess
import sys
import tempfile

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DESTINO = os.path.join(RAIZ, "material", "videos crear")
FFMPEG = glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Microsoft\WinGet\Packages\Gyan.FFmpeg*\ffmpeg*\bin\ffmpeg.exe"))[0]
VIDEOS = {
	"herreria": ("forja", [["forja", "weapons/espada_larga", 1, [0]], ["forja", "shields/escudo_normal", 2, [3]],
		["forja", "armor/placas_pecho", 3, [5]], ["forja", "weapons/mandobles", 3, [7]]]),
	"carpinteria": ("carpinteria", [["carpinteria", "weapons/baston", 1, [0]], ["carpinteria", "weapons/arco", 2, [3]],
		["carpinteria", "wands/varita", 3, [5]], ["carpinteria", "weapons/arco", 3, [7]]]),
	"peleteria": ("costura", [["costura", "armor/cuero_botas", 1, [0]], ["costura", "armor/cuero_pecho", 2, [3]],
		["costura", "backpacks/mochila_basica", 3, [5]], ["costura", "armor/cuero_pecho", 3, [7]]]),
	"lingotes": ("refinar", [["lingote_cobre", 2, "taller_prep_fundir", "taller_cae_metal"], ["lingote_hierro", 3, "taller_prep_fundir", "taller_cae_metal"], ["lingote_acero", 5, "taller_prep_fundir", "taller_cae_metal"]]),
	"tablones": ("refinar", [["tablon_comun", 2, "taller_prep_serrar", "taller_cae_madera"], ["tablon_duro", 3, "taller_prep_serrar", "taller_cae_madera"], ["tablon_ferrea", 5, "taller_prep_serrar", "taller_cae_madera"]]),
	"cuero": ("refinar", [["cuero_curtido", 2, "taller_prep_coser", "taller_cae_cuero"], ["curtido_reforzado", 3, "taller_prep_coser", "taller_cae_cuero"], ["curtido_placado", 5, "taller_prep_coser", "taller_cae_cuero"]]),
	"cocina": ("refinar", [["plato_bagre_guisado", 1, "taller_prep_cocinar", "taller_cae_plato"], ["plato_bagre_guisado", 3, "taller_prep_cocinar", "taller_cae_plato"], ["plato_bagre_guisado", 5, "taller_prep_cocinar", "taller_cae_plato"]]),
	"botica": ("refinar", [["antidoto_1", 1, "taller_prep_mezclar", "taller_cae_cristal"], ["antidoto_1", 3, "taller_prep_mezclar", "taller_cae_cristal"], ["antidoto_1", 5, "taller_prep_mezclar", "taller_cae_cristal"]]),
}


def main():
	os.makedirs(DESTINO, exist_ok=True)
	for nombre in sys.argv[1:] or VIDEOS:
		solo, casos = VIDEOS[nombre]
		with tempfile.TemporaryDirectory() as tmp:
			avi = os.path.join(tmp, "v.avi")
			entorno = dict(os.environ, CREAR_SOLO=solo, CREAR_SALIR="1", CREAR_CASOS=json.dumps(casos))
			subprocess.run([sys.executable, os.path.join(RAIZ, "tools", "fuera_de_pantalla.py"), "400", os.path.join(tmp, "v.log"), "--path", RAIZ,
				"--resolution", "1280x720", "--write-movie", avi, "--fixed-fps", "60", "res://tools/ver_anim_crear.tscn"], env=entorno, cwd=RAIZ)
			mp4 = os.path.join(DESTINO, "%s.mp4" % nombre)
			subprocess.run([FFMPEG, "-y", "-v", "error", "-ss", "0.1", "-i", avi, "-vf", "crop=640:360,scale=1280:720:flags=neighbor" if solo == "refinar" else "null",
				"-af", "volume=%ddB,alimiter=limit=0.9" % (13 if solo == "refinar" else 8), "-c:v", "libx264", "-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p",
				"-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", mp4], check=True)
			print("%s  %.1f MB" % (mp4, os.path.getsize(mp4) / 1e6))


if __name__ == "__main__":
	main()
