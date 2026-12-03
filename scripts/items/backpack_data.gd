# ============================================================
#  backpack_data.gd
#  MOCHILA: lo unico que sube la CAPACIDAD DE CARGA. Un .tres por modelo.
#
#  No es equipo de combate ni es de NADIE: es del GRUPO, como la bolsa que llena. No ocupa mano, no
#  pesa y no entra en el loadout; vive en Game.mochila_equipo y se equipa desde el inventario [I].
#
#  OJO con lo que NO hace: no multiplica tu capacidad, la SUMA al contenedor. La Fuerza es la
#  que multiplica el conjunto (ver Game.ficha.capacidad_carga), asi que una mochila le rinde mas a un
#  grupo fortachon que a uno de alfeñiques... sin que haya que escribir eso en ningun sitio.
#
#  Tier y rareza (Game.desgaste.meta_de) SI la escalan: ver Game.ficha.capacidad_mochila().
# ============================================================

extends Resource
class_name BackpackData

@export var nombre: String = "Mochila"
@export_multiline var descripcion: String = ""

# Carga que SUMA al zurron de serie (Game.ficha.base_capacity = 25). La basica: +25.
# OJO: este default lo PISA el .tres (resources/backpacks/mochila_basica.tres). Si lo cambias
# aqui, cambialo tambien alli o no servira de nada. Y ademas debe cuadrar con el primer valor de
# Game.ficha.MOCHILA_CAPACIDAD_TIER, que es el que da los factores de tier.
@export var capacidad: float = 25.0

# PRECIO de tienda (ver WeaponData.valor_base).
@export var valor_base: int = 400
