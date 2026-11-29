"""DAO del modulo externo Bitacoras (solo lectura).

Concentra las 3 bitacoras de auditoria que llenan los triggers
(database/modulo5_bitacoras.sql):
  - bitacora_infraestructura  (tipo_vialidad, asentamiento, detalle_vialidad)
  - bitacora_actividad        (actividad)
  - bitacora_establecimiento  (establecimiento: altas, cambios, BAJA, REACTIVA)
Las bitacoras no se modifican desde la aplicacion: solo se consultan.
"""
from dao.base import consultar

LIMITES = (50, 100, 500, 1000)
OPERACIONES_INFRAESTRUCTURA = ("INSERT", "UPDATE", "DELETE")
OPERACIONES_ACTIVIDAD = ("INSERT", "UPDATE", "DELETE")
OPERACIONES_ESTABLECIMIENTO = ("INSERT", "UPDATE", "BAJA", "REACTIVA")


def _listar(columnas, tabla, operacion, limite):
    """SELECT parametrizado de una bitacora; los mas recientes primero."""
    params = []
    where = ""
    if operacion:
        where = "WHERE operacion = %s "
        params.append(operacion)
    params.append(int(limite))
    return consultar(
        f"SELECT {columnas} FROM {tabla} {where}ORDER BY id_bitacora DESC LIMIT %s",
        tuple(params),
    )


def listar_infraestructura(operacion=None, limite=100):
    return _listar("id_bitacora, tabla, operacion, id_registro, valor_anterior, "
                   "valor_nuevo, usuario, fecha",
                   "bitacora_infraestructura", operacion, limite)


def listar_actividad(operacion=None, limite=100):
    return _listar("id_bitacora, operacion, codigo, nombre_anterior, nombre_nuevo, "
                   "usuario, fecha",
                   "bitacora_actividad", operacion, limite)


def listar_establecimiento(operacion=None, limite=100):
    return _listar("id_bitacora, operacion, id_establecimiento, clee, nombre, "
                   "valor_anterior, valor_nuevo, usuario, fecha",
                   "bitacora_establecimiento", operacion, limite)
