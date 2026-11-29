"""DAO del Modulo 1: Geografia y Territorialidad (entidad, municipio, localidad).

Consultas por rangos (BETWEEN) y altas/modificaciones/bajas de localidad
mediante los procedimientos sp_m1_* (database/modulo1_geografia.sql).
"""
from dao.base import consultar, llamar, llamar_consulta


# ------------------------------ catalogos ------------------------------
def listar_entidades():
    return consultar("SELECT cve_ent, nombre_entidad FROM entidad ORDER BY cve_ent")


def listar_municipios(cve_ent):
    return consultar(
        "SELECT cve_mun, nombre_municipio FROM municipio WHERE cve_ent = %s ORDER BY cve_mun",
        (cve_ent,),
    )


def listar_localidades(cve_ent, cve_mun):
    return consultar(
        "SELECT id_localidad, cve_loc, nombre_localidad FROM localidad "
        "WHERE cve_ent = %s AND cve_mun = %s ORDER BY cve_loc",
        (cve_ent, cve_mun),
    )


# ------------------------- consultas con BETWEEN -----------------------
def entidades_rango(desde, hasta):
    return llamar_consulta("sp_m1_entidades_rango", (desde or "01", hasta or "99"))


def municipios_rango(cve_ent, desde, hasta):
    return llamar_consulta("sp_m1_municipios_rango", (cve_ent, desde or "000", hasta or "999"))


def localidades_rango(cve_ent, cve_mun, desde, hasta):
    return llamar_consulta("sp_m1_localidades_rango",
                           (cve_ent, cve_mun, desde or "0000", hasta or "9999"))


# --------------------------- CRUD de localidad -------------------------
def alta_localidad(cve_ent, cve_mun, cve_loc, nombre):
    return llamar("sp_m1_localidad_alta", (cve_ent, cve_mun, cve_loc, nombre, 0))[4]


def modificar_localidad(id_localidad, nombre):
    llamar("sp_m1_localidad_modificar", (id_localidad, nombre))


def eliminar_localidad(id_localidad):
    llamar("sp_m1_localidad_eliminar", (id_localidad,))
