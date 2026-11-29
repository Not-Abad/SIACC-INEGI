"""DAO del Modulo 3: Clasificacion Economica (actividad).

Altas, consultas, actualizacion, bajas y validacion de existencia
SOLO mediante procedimientos almacenados sp_m3_* (database/modulo3_actividad.sql).
"""
from dao.base import llamar, llamar_consulta


def consultar_actividades(texto="", desde="", hasta=""):
    return llamar_consulta("sp_m3_actividad_consultar", (texto, desde, hasta))


def existe_actividad(codigo):
    return llamar("sp_m3_actividad_existe", (codigo, 0))[1] == 1


def alta_actividad(codigo, nombre):
    llamar("sp_m3_actividad_alta", (codigo, nombre))


def actualizar_actividad(codigo, nombre):
    llamar("sp_m3_actividad_actualizar", (codigo, nombre))


def eliminar_actividad(codigo):
    llamar("sp_m3_actividad_eliminar", (codigo,))

