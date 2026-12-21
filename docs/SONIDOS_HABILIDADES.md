# Sonidos que necesitan las habilidades y sus nodos

Se rellena al hacer los gestos de cada arma (21/12). **Aún no se genera ni se engancha ninguno.** Una línea por sonido distinto
(luego un prompt por línea; se mezclan por capas). El fotograma es el del gesto nuevo, para saber cuándo suena.
Los nodos que solo cambian números (daño, coste, recarga, radio...) no llevan sonido y no se apuntan.
La lista de habilidades y nodos sale de `python tools/inventario_habilidades.py <arma>`.

## Mandoble

| Habilidad | Sonido | Cuándo |
|---|---|---|
| Tajo devastador | Hoja enorme cayendo (aire pesado) | fot. 7 (de 0 a 15) |
| | La hoja se clava en el suelo | fot. 9 |
| | Arrancarla del suelo | fot. 13 |
| Molinete | Vuelta de hoja grande (aire que da la vuelta), una por giro | fot. 8 y 24 (y 40 con un giro más) |
| | Frenada: pies que arrastran | fot. al acabar la última vuelta |
| Grito de guerra | Grito de guerra (voz, sin palabras) | fot. 4 |
| Tajo del verdugo | Alzar la hoja (roce de metal y cuero) | `alzar`, fot. 1 |
| | Espera en alto: zumbido grave de tensión, en bucle | `en_alto` |
| | Caída del verdugo: corte seco y rodilla en tierra | `verdugo`, fot. 4 |
| Segar | Barrido en diagonal, hoja grande (dos variantes, una por lado) | fot. 8 y 20 |
| | Barrido recto, más largo (solo con el tercero) | fot. 32 |

| Nodo | De | Qué necesita |
|---|---|---|
| Un giro más | Molinete | Gesto `molinete_3` (hecho). La misma vuelta, otra vez |
| Tercer barrido | Segar | Gesto `segar_3` (hecho): el tercero es recto, con su sonido propio |
| Sin esperar | Tajo del verdugo | Sin gesto nuevo: `alzar` + `verdugo` seguidos. Sin el zumbido de la espera |
| Corte que sigue | Tajo devastador | Sonido: la hoja atraviesa al primero y sigue |
| Descargar el impulso / Descargar en la hoja | Devastador / Verdugo | Sonido: golpe extra de peso, por encima del normal |
| Sentencia | Tajo del verdugo | Sonido: remate grave, si cumple |
| Cabeza fuera | Tajo del verdugo | Sonido: miedo de los que lo ven caer |
| Grito que hiela / Rugido de racha | Grito de guerra | Sonido: capa fría o más ronca sobre el grito |
| Que os oigan | Grito de guerra | Sonido: los tuyos responden |
| Caer segado | Segar | Sonido: cuerpo que cae (el del derribo, común a todas) |

### Tiempos al meterlo en el juego (golpe, efecto del corte y sonido, los tres a la vez)

El jefe (21/12): el mandoble pesa, Molinete y Segar van más lentos y con más fotogramas. Hoy el juego da cada vuelta en 0,2 s
(`T_VUELTA_MOLINETE` en `scripts/ui/tactico/gestos.gd`, igual que `BarridoAire.T_ENTRE`) y el golpe en 0,20 / 0,16 s
(`scripts/fx/combat_fx.gd`): hay que cambiarlos a estos, y que la estela siga a la hoja a esta velocidad.

| Gesto | Fotogramas (ms cada uno) | Dura | El golpe cae en |
|---|---|---|---|
| molinete / molinete_3 | 51 / 67 (35) | 1,8 s / 2,3 s | a media vuelta: fot. 16, 32 (y 48) = 0,56 / 1,12 / 1,68 s (el jefe: 0,56 s por vuelta) |
| segar / segar_3 | 31 / 43 (62) | 1,9 s / 2,7 s | hoja al frente: fot. 10, 22 (y 34) = 0,62 / 1,36 / 2,11 s |

El Molinete de hoy gira siempre 2 vueltas (`_tick_gestos`), aunque se lleve «Un giro más»: tiene que dar tantas como golpes.

## Hacha grande

| Habilidad | Sonido | Cuándo |
|---|---|---|
| Golpe básico | Hacha grande que entra y se para en seco | `atacar`, fot. 6 (de 0 a 11) |
| Hendedura | Hacha que cae de arriba, pesada | fot. 8 (de 0 a 22) |
| | Se clava y raja el suelo | fot. 9 |
| | Tirón que la arranca (roce de piedra y esfuerzo) | fot. 15 a 18 |
| Hachazo brutal | Enroscarse: cuero que cruje y aire cogido | fot. 4 |
| | Barrido enorme que acelera | fot. 11 a 15 |
| | Traspié: pie que frena arrastrando | fot. 19 |
| Sed de sangre | Jadeo ronco, dos veces | fot. 4 a 13 |
| | La mirada: golpe grave, como un latido | fot. 19 |
| Carnicería | Tajo sucio que entra, tres variantes distintas | fot. 9, 20 y 31 |
| Desgarro | Hacha lanzada, con la cuerda que corre | fot. 8 |
| | Engancha la carne | fot. 11 |
| | Tirón de cuerda que desgarra (uno por tirón) | fot. 13 y 17 (Tirón largo: 13, 17 y 21) |
| | Recoger el hacha al vuelo | fot. 20 (Tirón largo: 24) |

| Nodo | De | Qué necesita |
|---|---|---|
| Un golpe más | Carnicería | Gesto `carniceria_4` (hecho): el cuarto va de lado, fot. 42. Una variante más del tajo |
| Último tajo | Carnicería | Gesto `carniceria_ultimo` (hecho): cargado y cae en diagonal al suelo, fot. 35. Sonido propio, más grave. Con los dos nodos, `carniceria_4_ultimo`, fot. 46 |
| Arco completo | Hachazo brutal | Gesto `hachazo_arco` (hecho). El mismo barrido, más largo |
| Tirón largo | Desgarro | Gesto `desgarro_largo` (hecho): la cuerda llega a 190 y tira tres veces dando pasos atrás |
| Partir en dos | Hendedura | Sonido: la raja sigue entera hasta el final |
| Sacrificio / Precio de sangre / Todo o nada / Sangre por fuerza | varias | Sonido: sangre propia que se gasta (el mismo para todos). Efecto: gotas suyas |
| Beber la herida / Arrancar la vida / Lo que pierde, lo ganas / Festín | varias | Sonido: vida que vuelve a él. Efecto: sangre que va hacia él |
| Rabia / Sangre en los ojos | varias | Sonido: gruñido bajo el golpe |
| Ejecución | Hachazo brutal | Sonido: remate seco, si cumple |
| Ojos inyectados | Sed de sangre | Efecto: ojos rojos. Sin sonido propio |
| Que lo vean todos | Sed de sangre | La misma mirada, onda más ancha y sonido más grande |
| Todos abren | Carnicería | Sonido: armadura que se abre, encima del tajo |

### Tiempos al meterlo en el juego

| Gesto | Fotogramas (ms cada uno) | Dura | El golpe cae en |
|---|---|---|---|
| atacar | 12 (95) | 1,1 s | fot. 6 = 0,57 s |
| hendedura | 23 (62) | 1,4 s | fot. 9 = 0,56 s |
| hachazo / hachazo_arco | 28 (62 / 66) | 1,7 s / 1,8 s | al frente en fot. 13 = 0,81 / 0,86 s |
| sed | 29 (95) | 2,8 s | fot. 19 = 1,8 s |
| carniceria / _4 | 41 / 52 (62) | 2,5 s / 3,2 s | fot. 9, 20, 31 (y 42) = 0,56 / 1,24 / 1,92 / 2,60 s |
| desgarro / _largo | 25 / 29 (65 / 68) | | engancha en fot. 11 = 0,72 s; arrastra del 12,5 al 20,5 (largo: 13 al 24) |

En el juego el Hachazo y el primer golpe de Carnicería barren de izquierda a derecha de la pantalla; en el gesto entran por su
derecha y acaban a su izquierda. Lo que manda es la hoja: `scripts/fx/tajo_hoja.gd` pinta el tajo por su camino, a su velocidad.
