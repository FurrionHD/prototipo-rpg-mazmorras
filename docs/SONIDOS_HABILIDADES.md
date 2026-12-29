

## Martillo grande (21/12, gestos hechos: `personaje_martillo_hab.py`)
Pesa mas que nada: cada golpe al suelo, grave y con temblor. Momento = fotograma x ms.

| Habilidad / nodo | Sonido | Cuando |
|---|---|---|
| Ataque basico (el mazazo) | Aire grave al subirlo / golpe sordo contra el suelo / rebote corto del hierro | fot. 5 / fot. 8 (0,76 s) / fot. 9 |
| Golpe sismico | Esfuerzo al subirlo por encima de la cabeza | fot. 4-7 |
| | Impacto que revienta el suelo + losas que se parten hacia fuera | fot. 10 (0,66 s) y el crujido despues |
| | Nodo Replica: el suelo que vuelve a romper en tu siguiente turno | al empezar tu turno |
| Onda expansiva | Mazazo contra el suelo + arrastre de piedra hacia delante (la onda sale del golpe) | fot. 8 (golpe), 9-12 (arrastre) |
| | Golpe al suelo + la onda que arrastra hacia delante | fot. 10 (0,64 s) |
| | Nodo Contra la pared: el golpe del enemigo contra la pared | al chocar |
| Rompecorazas | Aire del giro horizontal con el pico por delante (su estela sigue el martillo) | fot. 7-9 |
| | El pico que perfora la chapa (metal que cede) | fot. 9 (0,56 s) |
| | Arrancar el pico (chirrido corto) | fot. 14 |
| Martillo de guerra | Alzarlo (esfuerzo, el mango que cruje) | alzar, fot. 2-5 |
| | La espera en alto: respiracion fuerte (bucle) | en_alto |
| | La caida: aire que silba + impacto brutal + geiser de polvo y piedras | caida fot. 5 (0,29 s) |
| | Nodo Sin aviso: alzar y caer sin la espera | guerra_sin_aviso, impacto fot. 9 (0,56 s) |
| Temblor | Tres golpes al suelo, cada uno mas fuerte | fot. 6, 12 y 18 (0,38 / 0,77 / 1,15 s) |
| | El retumbar que sigue y las grietas que se abren | desde el primero |
| | Nodo Segunda onda: el cuarto golpe, el mas grande, y un anillo de onda | temblor_2, fot. 25 (1,6 s) |
| | Nodo Temblor que sigue: el suelo sigue retumbando (bucle) | los turnos que dura |
| Muerte en combate | El martillo que cae al suelo (muy pesado, sin rebote) | muerte_arma fot. 6 |

