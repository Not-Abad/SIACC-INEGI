"""Funciones comunes de acceso a datos para los DAO de SIACC.

Todas abren y cierran la conexion con config/db.py y convierten los
errores de MySQL (incluidos los SIGNAL de los procedimientos) en
SiaccError con un mensaje legible.
"""
from mysql.connector import Error

from config.db import conectar, desconectar


class SiaccError(Exception):
    """Error de negocio o de base de datos con mensaje para el usuario."""


def _mensaje(error):
    return getattr(error, "msg", None) or str(error)


def consultar(sql, params=()):
    """SELECT parametrizado. Devuelve lista de tuplas."""
    conn = cursor = None
    try:
        conn = conectar()
        cursor = conn.cursor()
        cursor.execute(sql, params)
        return cursor.fetchall()
    except Error as e:
        raise SiaccError(_mensaje(e)) from e
    finally:
        desconectar(conn, cursor)


def llamar(procedimiento, args=()):
    """Ejecuta un procedimiento que modifica datos. Devuelve los argumentos (con los OUT)."""
    conn = cursor = None
    try:
        conn = conectar()
        cursor = conn.cursor()
        resultado = cursor.callproc(procedimiento, args)
        for _ in cursor.stored_results():
            pass
        conn.commit()
        return resultado
    except Error as e:
        if conn is not None and conn.is_connected():
            conn.rollback()
        raise SiaccError(_mensaje(e)) from e
    finally:
        desconectar(conn, cursor)


def llamar_consulta(procedimiento, args=()):
    """Ejecuta un procedimiento que devuelve un SELECT. Devuelve sus filas."""
    conn = cursor = None
    try:
        conn = conectar()
        cursor = conn.cursor()
        cursor.callproc(procedimiento, args)
        filas = []
        for resultado in cursor.stored_results():
            filas.extend(resultado.fetchall())
        return filas
    except Error as e:
        raise SiaccError(_mensaje(e)) from e
    finally:
        desconectar(conn, cursor)
