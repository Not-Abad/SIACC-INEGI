"""DAO del Modulo 4: Establecimientos y Direcciones.

- Consulta con la vista vw_m4_establecimientos (JOIN multiples).
- Alta (con validacion de llaves foraneas), actualizacion, baja controlada
  y reactivacion mediante procedimientos sp_m4_* (database/modulo4_establecimientos.sql).
- Complementos (antes modulo4_faltantes.sql): direcciones sueltas (sp_direccion_*)
  y giros economicos (sp_actividad_*).
- Las bitacoras se consultan en el modulo externo (dao/bitacora_dao.py).
"""
from dao.base import consultar, llamar, llamar_consulta

LIMITE_RESULTADOS = 200

_COLUMNAS = (
    "id_establecimiento, clee, nombre_establecimiento, codigo_actividad, nombre_actividad, "
    "CONCAT_WS(' ', nombre_tipo_vialidad, nombre_vialidad, numero_exterior) AS domicilio, "
    "tipo_asentamiento, codigo_postal, nombre_localidad, nombre_municipio, nombre_entidad, estatus"
)


def buscar_establecimientos(texto="", cve_ent=None, estatus=None):
    """Busca por nombre o CLEE, entidad y estatus. Maximo 200 filas."""
    # Primero se eligen los 200 ids sobre las tablas base (rapido) y despues
    # se traen sus datos completos de la vista con JOIN multiples.
    condiciones, params = [], []
    joins = ""
    if texto.strip():
        condiciones.append("(e.nombre_establecimiento LIKE %s OR e.clee LIKE %s)")
        params += [f"%{texto.strip()}%", f"%{texto.strip()}%"]
    if cve_ent:
        joins = ("JOIN direccion d ON d.id_direccion = e.id_direccion "
                 "JOIN localidad l ON l.id_localidad = d.id_localidad ")
        condiciones.append("l.cve_ent = %s")
        params.append(cve_ent)
    if estatus:
        condiciones.append("e.estatus = %s")
        params.append(estatus)
    where = ("WHERE " + " AND ".join(condiciones) + " ") if condiciones else ""
    params.append(LIMITE_RESULTADOS)
    sql = (f"SELECT {_COLUMNAS} FROM ("
           f"  SELECT e.id_establecimiento AS id_sel FROM establecimiento e {joins}{where}"
           "  ORDER BY e.id_establecimiento DESC LIMIT %s) sel "
           "JOIN vw_m4_establecimientos v ON v.id_establecimiento = sel.id_sel "
           "ORDER BY v.id_establecimiento DESC")
    return consultar(sql, tuple(params))


def obtener_establecimiento(id_establecimiento):
    filas = consultar(
        "SELECT id_establecimiento, clee, nombre_establecimiento, razon_social, codigo_actividad, "
        "       personal_ocupado, telefono, correo_electronico, codigo_postal, numero_exterior, estatus "
        "FROM vw_m4_establecimientos WHERE id_establecimiento = %s",
        (id_establecimiento,),
    )
    return filas[0] if filas else None


def listar_asentamientos():
    return consultar("SELECT id_asentamiento, tipo_asentamiento FROM asentamiento "
                     "ORDER BY tipo_asentamiento")


def listar_tipos_vialidad():
    return consultar("SELECT id_tipo_vialidad, nombre_tipo_vialidad FROM tipo_vialidad "
                     "ORDER BY nombre_tipo_vialidad")


def alta_establecimiento(datos):
    """datos: dict con las llaves del formulario. Devuelve el id nuevo."""
    args = (
        datos["clee"], datos["nombre"], datos["razon_social"], datos["codigo_actividad"],
        datos["personal_ocupado"], datos["telefono"], datos["correo"], datos["tipo_unidad"],
        datos["id_localidad"], datos["id_asentamiento"], datos["codigo_postal"],
        datos["numero_exterior"], datos["id_tipo_vialidad"], datos["nombre_vialidad"], 0,
    )
    return llamar("sp_m4_establecimiento_alta", args)[14]


def actualizar_establecimiento(id_establecimiento, datos):
    llamar("sp_m4_establecimiento_actualizar", (
        id_establecimiento, datos["nombre"], datos["razon_social"], datos["codigo_actividad"],
        datos["personal_ocupado"], datos["telefono"], datos["correo"],
        datos["codigo_postal"], datos["numero_exterior"],
    ))


def baja_establecimiento(id_establecimiento):
    llamar("sp_m4_establecimiento_baja", (id_establecimiento,))


def reactivar_establecimiento(id_establecimiento):
    llamar("sp_m4_establecimiento_reactivar", (id_establecimiento,))


def existe_establecimiento(clee):
    """Devuelve (existe, id, estatus) usando sp_m4_establecimiento_existe."""
    r = llamar("sp_m4_establecimiento_existe", (clee, 0, 0, ""))
    return r[1] == 1, r[2], r[3]


def existe_direccion(id_direccion):
    """Devuelve (existe, establecimientos_que_la_usan) usando sp_m4_direccion_existe."""
    r = llamar("sp_m4_direccion_existe", (id_direccion, 0, 0))
    return r[1] == 1, r[2]



# ---------------------------------------------------------------------
# Complementos del modulo 4 (sp_direccion_* y sp_actividad_*)
# ---------------------------------------------------------------------
def _resultado(procedimiento, args):
    """Ejecuta un procedimiento que termina con SELECT '...' AS resultado y devuelve ese texto."""
    filas = llamar_consulta(procedimiento, args)
    return filas[0][0] if filas else ""


def alta_direccion(id_localidad, id_asentamiento, codigo_postal, numero_exterior):
    return _resultado("sp_direccion_alta",
                      (id_localidad, id_asentamiento, codigo_postal, numero_exterior))


def actualizar_direccion(id_establecimiento, codigo_postal, numero_exterior):
    return _resultado("sp_direccion_actualizar",
                      (id_establecimiento, codigo_postal, numero_exterior))


def alta_giro(codigo, nombre):
    return _resultado("sp_actividad_alta", (codigo, nombre))


def actualizar_giro(codigo, nombre):
    return _resultado("sp_actividad_actualizar", (codigo, nombre))
