#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""La musica de mandar una expedicion (17/12): audio/musica/expedicion/1.ogg.
El golpe del original (5,34 s) cae con el sellazo de la animacion (3,83 s): se quita 1,5 s del silencio de antes.
Se sube la cola, que casi no se oia, y lleva silencio al final para que no vuelva a empezar si la animacion se alarga."""
import os
import re
import subprocess

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DE = os.path.join(RAIZ, "material", "sonidos de los encargos", "musica_expedicion", "Short_instrumental_c_#1-1797506623254.wav")
A = os.path.join(RAIZ, "audio", "musica", "expedicion", "1.ogg")
MONTAJE = ("[0]asplit[x][y];[x]atrim=0:3.84,asetpts=PTS-STARTPTS[p];[y]atrim=start=5.28,asetpts=PTS-STARTPTS[q];"
	"[p][q]acrossfade=d=0.06:c1=tri:c2=tri,volume='if(lt(t,4.6),1,min(5,1+(t-4.6)*1.3))':eval=frame,"
	"apad,atrim=0:9.95,afade=t=out:st=8.6:d=1.3")
LUFS = -16.0   # como el resto de la musica

r = subprocess.run(["ffmpeg", "-hide_banner", "-i", DE, "-filter_complex", MONTAJE + ",ebur128", "-f", "null", "-"], capture_output=True, text=True)
tiene = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", r.stderr)[-1])
subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", DE, "-filter_complex",
	MONTAJE + ",volume=%.2fdB,alimiter=limit=0.95:level=0,apad=pad_dur=6" % (LUFS - tiene), "-ar", "48000", "-c:a", "libvorbis", "-q:a", "5", A], check=True)
print("%.1f LUFS -> %.1f: %s" % (tiene, LUFS, A))
