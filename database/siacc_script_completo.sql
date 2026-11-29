-- =====================================================================
-- SIACC - Script SQL completo (modulos 1 a 4 + bitacoras)
-- Procedimientos almacenados, vistas, y al final el apartado BITACORAS
-- (tablas bitacora y triggers de auditoria) para la base
-- base_inegi_correccion_final. Ejecutar completo en Workbench.
-- =====================================================================


-- =====================================================================
-- SIACC - Modulo 1: Geografia y Territorialidad
-- Tablas: entidad, municipio, localidad
-- Contenido:
--   1. Consultas por rangos (BETWEEN) como procedimientos almacenados
--   2. Procedimientos transaccionales de alta / modificacion / baja
--      controlada de localidades (con validacion de llaves foraneas)
-- Se puede ejecutar varias veces. No borra datos de las tablas oficiales.
-- =====================================================================

USE base_inegi_correccion_final;

DROP PROCEDURE IF EXISTS sp_m1_entidades_rango;
DROP PROCEDURE IF EXISTS sp_m1_municipios_rango;
DROP PROCEDURE IF EXISTS sp_m1_localidades_rango;
DROP PROCEDURE IF EXISTS sp_m1_localidad_alta;
DROP PROCEDURE IF EXISTS sp_m1_localidad_modificar;
DROP PROCEDURE IF EXISTS sp_m1_localidad_eliminar;

DELIMITER $$

-- ---------------------------------------------------------------------
-- 1. Consultas con BETWEEN
-- ---------------------------------------------------------------------
-- Entidades cuya clave esta entre p_desde y p_hasta (ej. '01' y '10')
CREATE PROCEDURE sp_m1_entidades_rango(
    IN p_desde VARCHAR(2),
    IN p_hasta VARCHAR(2)
)
BEGIN
    SELECT e.cve_ent, e.nombre_entidad,
           (SELECT COUNT(*) FROM municipio m WHERE m.cve_ent = e.cve_ent) AS municipios,
           (SELECT COUNT(*) FROM localidad l WHERE l.cve_ent = e.cve_ent) AS localidades
    FROM entidad e
    WHERE e.cve_ent BETWEEN LPAD(p_desde, 2, '0') AND LPAD(p_hasta, 2, '0')
    ORDER BY e.cve_ent;
END$$

-- Municipios de una entidad con clave de municipio entre p_desde y p_hasta
CREATE PROCEDURE sp_m1_municipios_rango(
    IN p_cve_ent VARCHAR(2),
    IN p_desde   VARCHAR(3),
    IN p_hasta   VARCHAR(3)
)
BEGIN
    SELECT m.cve_ent, m.cve_mun, m.nombre_municipio,
           (SELECT COUNT(*) FROM localidad l
             WHERE l.cve_ent = m.cve_ent AND l.cve_mun = m.cve_mun) AS localidades
    FROM municipio m
    WHERE m.cve_ent = LPAD(p_cve_ent, 2, '0')
      AND m.cve_mun BETWEEN LPAD(p_desde, 3, '0') AND LPAD(p_hasta, 3, '0')
    ORDER BY m.cve_mun;
END$$

-- Localidades de un municipio con clave de localidad entre p_desde y p_hasta
CREATE PROCEDURE sp_m1_localidades_rango(
    IN p_cve_ent VARCHAR(2),
    IN p_cve_mun VARCHAR(3),
    IN p_desde   VARCHAR(4),
    IN p_hasta   VARCHAR(4)
)
BEGIN
    SELECT l.id_localidad, l.cve_ent, l.cve_mun, l.cve_loc, l.nombre_localidad,
           (SELECT COUNT(*) FROM direccion d WHERE d.id_localidad = l.id_localidad) AS direcciones
    FROM localidad l
    WHERE l.cve_ent = LPAD(p_cve_ent, 2, '0')
      AND l.cve_mun = LPAD(p_cve_mun, 3, '0')
      AND l.cve_loc BETWEEN LPAD(p_desde, 4, '0') AND LPAD(p_hasta, 4, '0')
    ORDER BY l.cve_loc;
END$$

-- ---------------------------------------------------------------------
-- 2. Altas, modificaciones y bajas de localidad (transaccionales)
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_m1_localidad_alta(
    IN  p_cve_ent VARCHAR(2),
    IN  p_cve_mun VARCHAR(3),
    IN  p_cve_loc VARCHAR(4),
    IN  p_nombre  VARCHAR(120),
    OUT p_id      INT
)
BEGIN
    DECLARE v_ent CHAR(2);
    DECLARE v_mun CHAR(3);
    DECLARE v_loc CHAR(4);
    DECLARE v_nombre VARCHAR(120);
    DECLARE v_msg VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET v_ent = LPAD(TRIM(p_cve_ent), 2, '0');
    SET v_mun = LPAD(TRIM(p_cve_mun), 3, '0');
    SET v_loc = LPAD(TRIM(p_cve_loc), 4, '0');
    SET v_nombre = TRIM(p_nombre);

    IF v_nombre IS NULL OR v_nombre = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nombre de la localidad es obligatorio.';
    END IF;
    IF v_loc NOT REGEXP '^[0-9]{4}$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La clave de localidad debe tener 4 digitos.';
    END IF;

    START TRANSACTION;
        -- Validacion de llave foranea (municipio)
        IF NOT EXISTS (SELECT 1 FROM municipio WHERE cve_ent = v_ent AND cve_mun = v_mun) THEN
            SET v_msg = CONCAT('No existe el municipio ', v_ent, '-', v_mun, '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
        IF EXISTS (SELECT 1 FROM localidad
                   WHERE cve_ent = v_ent AND cve_mun = v_mun AND cve_loc = v_loc) THEN
            SET v_msg = CONCAT('Ya existe la localidad ', v_ent, '-', v_mun, '-', v_loc, '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        INSERT INTO localidad (cve_ent, cve_mun, cve_loc, nombre_localidad)
        VALUES (v_ent, v_mun, v_loc, v_nombre);
        SET p_id = LAST_INSERT_ID();
    COMMIT;
END$$

CREATE PROCEDURE sp_m1_localidad_modificar(
    IN p_id     INT,
    IN p_nombre VARCHAR(120)
)
BEGIN
    DECLARE v_nombre VARCHAR(120);
    DECLARE v_msg VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET v_nombre = TRIM(p_nombre);
    IF v_nombre IS NULL OR v_nombre = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nombre de la localidad es obligatorio.';
    END IF;

    START TRANSACTION;
        IF NOT EXISTS (SELECT 1 FROM localidad WHERE id_localidad = p_id FOR UPDATE) THEN
            SET v_msg = CONCAT('No existe la localidad con id ', IFNULL(p_id, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        UPDATE localidad SET nombre_localidad = v_nombre WHERE id_localidad = p_id;
    COMMIT;
END$$

CREATE PROCEDURE sp_m1_localidad_eliminar(
    IN p_id INT
)
BEGIN
    DECLARE v_usos INT DEFAULT 0;
    DECLARE v_msg VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
        IF NOT EXISTS (SELECT 1 FROM localidad WHERE id_localidad = p_id FOR UPDATE) THEN
            SET v_msg = CONCAT('No existe la localidad con id ', IFNULL(p_id, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        -- Baja controlada: no se borra si alguna direccion la usa
        SELECT COUNT(*) INTO v_usos FROM direccion WHERE id_localidad = p_id;
        IF v_usos > 0 THEN
            SET v_msg = CONCAT('No se puede eliminar: ', v_usos, ' direcciones usan esta localidad.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        DELETE FROM localidad WHERE id_localidad = p_id;
    COMMIT;
END$$

DELIMITER ;


-- =====================================================================
-- SIACC - Modulo 2: Infraestructura Urbana
-- Tablas: tipo_vialidad, asentamiento, detalle_vialidad
-- Contenido:
--   1. Procedimientos almacenados transaccionales
--      (START TRANSACTION / COMMIT / ROLLBACK) para altas,
--      modificaciones, bajas y validaciones de existencia.
-- La bitacora y los triggers de este modulo estan en modulo5_bitacoras.sql
-- Se puede ejecutar varias veces: borra y vuelve a crear sus objetos.
-- No modifica ni borra datos de las 9 tablas oficiales.
-- =====================================================================

USE base_inegi_correccion_final;

-- ---------------------------------------------------------------------
-- 1. Procedimientos almacenados transaccionales
--    Todos usan un EXIT HANDLER: ante cualquier error (incluidas las
--    validaciones con SIGNAL) hacen ROLLBACK y devuelven el mensaje.
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_m2_tipo_vialidad_alta;
DROP PROCEDURE IF EXISTS sp_m2_tipo_vialidad_modificar;
DROP PROCEDURE IF EXISTS sp_m2_tipo_vialidad_eliminar;
DROP PROCEDURE IF EXISTS sp_m2_asentamiento_alta;
DROP PROCEDURE IF EXISTS sp_m2_asentamiento_modificar;
DROP PROCEDURE IF EXISTS sp_m2_asentamiento_eliminar;
DROP PROCEDURE IF EXISTS sp_m2_detalle_vialidad_alta;
DROP PROCEDURE IF EXISTS sp_m2_detalle_vialidad_modificar;
DROP PROCEDURE IF EXISTS sp_m2_detalle_vialidad_eliminar;

DELIMITER $$

-- =========================== TIPO_VIALIDAD ===========================
CREATE PROCEDURE sp_m2_tipo_vialidad_alta(
    IN  p_nombre VARCHAR(255),
    OUT p_id     INT
)
BEGIN
    DECLARE v_nombre VARCHAR(255);
    DECLARE v_msg    VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET v_nombre = UPPER(TRIM(p_nombre));
    IF v_nombre IS NULL OR v_nombre = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nombre del tipo de vialidad es obligatorio.';
    END IF;

    START TRANSACTION;
        IF EXISTS (SELECT 1 FROM tipo_vialidad WHERE nombre_tipo_vialidad = v_nombre) THEN
            SET v_msg = CONCAT('Ya existe el tipo de vialidad ', v_nombre, '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        SELECT IFNULL(MAX(id_tipo_vialidad), 0) + 1 INTO p_id
        FROM tipo_vialidad FOR UPDATE;

        INSERT INTO tipo_vialidad (id_tipo_vialidad, nombre_tipo_vialidad)
        VALUES (p_id, v_nombre);
    COMMIT;
END$$

CREATE PROCEDURE sp_m2_tipo_vialidad_modificar(
    IN p_id     INT,
    IN p_nombre VARCHAR(255)
)
BEGIN
    DECLARE v_nombre VARCHAR(255);
    DECLARE v_msg    VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET v_nombre = UPPER(TRIM(p_nombre));
    IF v_nombre IS NULL OR v_nombre = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nombre del tipo de vialidad es obligatorio.';
    END IF;

    START TRANSACTION;
        IF NOT EXISTS (SELECT 1 FROM tipo_vialidad WHERE id_tipo_vialidad = p_id FOR UPDATE) THEN
            SET v_msg = CONCAT('No existe el tipo de vialidad con id ', IFNULL(p_id, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
        IF EXISTS (SELECT 1 FROM tipo_vialidad
                   WHERE nombre_tipo_vialidad = v_nombre AND id_tipo_vialidad <> p_id) THEN
            SET v_msg = CONCAT('Ya existe otro tipo de vialidad llamado ', v_nombre, '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        UPDATE tipo_vialidad
        SET nombre_tipo_vialidad = v_nombre
        WHERE id_tipo_vialidad = p_id;
    COMMIT;
END$$

CREATE PROCEDURE sp_m2_tipo_vialidad_eliminar(
    IN p_id INT
)
BEGIN
    DECLARE v_usos INT DEFAULT 0;
    DECLARE v_msg  VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
        IF NOT EXISTS (SELECT 1 FROM tipo_vialidad WHERE id_tipo_vialidad = p_id FOR UPDATE) THEN
            SET v_msg = CONCAT('No existe el tipo de vialidad con id ', IFNULL(p_id, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        -- Baja controlada: no se borra si alguna vialidad lo usa
        SELECT COUNT(*) INTO v_usos FROM detalle_vialidad WHERE id_tipo_vialidad = p_id;
        IF v_usos > 0 THEN
            SET v_msg = CONCAT('No se puede eliminar: ', v_usos,
                               ' vialidades usan este tipo de vialidad.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        DELETE FROM tipo_vialidad WHERE id_tipo_vialidad = p_id;
    COMMIT;
END$$

-- ============================ ASENTAMIENTO ===========================
CREATE PROCEDURE sp_m2_asentamiento_alta(
    IN  p_tipo VARCHAR(30),
    OUT p_id   INT
)
BEGIN
    DECLARE v_tipo VARCHAR(30);
    DECLARE v_msg  VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET v_tipo = UPPER(TRIM(p_tipo));
    IF v_tipo IS NULL OR v_tipo = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El tipo de asentamiento es obligatorio.';
    END IF;

    START TRANSACTION;
        IF EXISTS (SELECT 1 FROM asentamiento WHERE tipo_asentamiento = v_tipo) THEN
            SET v_msg = CONCAT('Ya existe el tipo de asentamiento ', v_tipo, '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        SELECT IFNULL(MAX(id_asentamiento), 0) + 1 INTO p_id
        FROM asentamiento FOR UPDATE;

        INSERT INTO asentamiento (id_asentamiento, tipo_asentamiento)
        VALUES (p_id, v_tipo);
    COMMIT;
END$$

CREATE PROCEDURE sp_m2_asentamiento_modificar(
    IN p_id   INT,
    IN p_tipo VARCHAR(30)
)
BEGIN
    DECLARE v_tipo VARCHAR(30);
    DECLARE v_msg  VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET v_tipo = UPPER(TRIM(p_tipo));
    IF v_tipo IS NULL OR v_tipo = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El tipo de asentamiento es obligatorio.';
    END IF;

    START TRANSACTION;
        IF NOT EXISTS (SELECT 1 FROM asentamiento WHERE id_asentamiento = p_id FOR UPDATE) THEN
            SET v_msg = CONCAT('No existe el asentamiento con id ', IFNULL(p_id, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
        IF EXISTS (SELECT 1 FROM asentamiento
                   WHERE tipo_asentamiento = v_tipo AND id_asentamiento <> p_id) THEN
            SET v_msg = CONCAT('Ya existe otro asentamiento llamado ', v_tipo, '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        UPDATE asentamiento
        SET tipo_asentamiento = v_tipo
        WHERE id_asentamiento = p_id;
    COMMIT;
END$$

CREATE PROCEDURE sp_m2_asentamiento_eliminar(
    IN p_id INT
)
BEGIN
    DECLARE v_usos INT DEFAULT 0;
    DECLARE v_msg  VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
        IF NOT EXISTS (SELECT 1 FROM asentamiento WHERE id_asentamiento = p_id FOR UPDATE) THEN
            SET v_msg = CONCAT('No existe el asentamiento con id ', IFNULL(p_id, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        -- Baja controlada: no se borra si alguna direccion lo usa
        SELECT COUNT(*) INTO v_usos FROM direccion WHERE id_asentamiento = p_id;
        IF v_usos > 0 THEN
            SET v_msg = CONCAT('No se puede eliminar: ', v_usos,
                               ' direcciones usan este asentamiento.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        DELETE FROM asentamiento WHERE id_asentamiento = p_id;
    COMMIT;
END$$

-- ========================== DETALLE_VIALIDAD =========================
-- p_id_tipo puede ser NULL (la tabla lo permite).
CREATE PROCEDURE sp_m2_detalle_vialidad_alta(
    IN  p_id_direccion INT,
    IN  p_id_tipo      INT,
    IN  p_nombre       VARCHAR(160),
    OUT p_id           INT
)
BEGIN
    DECLARE v_nombre VARCHAR(160);
    DECLARE v_msg    VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET v_nombre = TRIM(p_nombre);
    IF v_nombre IS NULL OR v_nombre = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nombre de la vialidad es obligatorio.';
    END IF;

    START TRANSACTION;
        -- Validacion de llaves foraneas
        IF NOT EXISTS (SELECT 1 FROM direccion WHERE id_direccion = p_id_direccion) THEN
            SET v_msg = CONCAT('No existe la direccion con id ', IFNULL(p_id_direccion, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
        IF p_id_tipo IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM tipo_vialidad WHERE id_tipo_vialidad = p_id_tipo) THEN
            SET v_msg = CONCAT('No existe el tipo de vialidad con id ', p_id_tipo, '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        SELECT IFNULL(MAX(id_detalle_vialidad), 0) + 1 INTO p_id
        FROM detalle_vialidad FOR UPDATE;

        INSERT INTO detalle_vialidad (id_detalle_vialidad, id_direccion, id_tipo_vialidad, nombre_vialidad)
        VALUES (p_id, p_id_direccion, p_id_tipo, v_nombre);
    COMMIT;
END$$

CREATE PROCEDURE sp_m2_detalle_vialidad_modificar(
    IN p_id           INT,
    IN p_id_direccion INT,
    IN p_id_tipo      INT,
    IN p_nombre       VARCHAR(160)
)
BEGIN
    DECLARE v_nombre VARCHAR(160);
    DECLARE v_msg    VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET v_nombre = TRIM(p_nombre);
    IF v_nombre IS NULL OR v_nombre = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nombre de la vialidad es obligatorio.';
    END IF;

    START TRANSACTION;
        IF NOT EXISTS (SELECT 1 FROM detalle_vialidad WHERE id_detalle_vialidad = p_id FOR UPDATE) THEN
            SET v_msg = CONCAT('No existe la vialidad con id ', IFNULL(p_id, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
        IF NOT EXISTS (SELECT 1 FROM direccion WHERE id_direccion = p_id_direccion) THEN
            SET v_msg = CONCAT('No existe la direccion con id ', IFNULL(p_id_direccion, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
        IF p_id_tipo IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM tipo_vialidad WHERE id_tipo_vialidad = p_id_tipo) THEN
            SET v_msg = CONCAT('No existe el tipo de vialidad con id ', p_id_tipo, '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        UPDATE detalle_vialidad
        SET id_direccion     = p_id_direccion,
            id_tipo_vialidad = p_id_tipo,
            nombre_vialidad  = v_nombre
        WHERE id_detalle_vialidad = p_id;
    COMMIT;
END$$

CREATE PROCEDURE sp_m2_detalle_vialidad_eliminar(
    IN p_id INT
)
BEGIN
    DECLARE v_msg VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
        IF NOT EXISTS (SELECT 1 FROM detalle_vialidad WHERE id_detalle_vialidad = p_id FOR UPDATE) THEN
            SET v_msg = CONCAT('No existe la vialidad con id ', IFNULL(p_id, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        DELETE FROM detalle_vialidad WHERE id_detalle_vialidad = p_id;
    COMMIT;
END$$

DELIMITER ;

-- ---------------------------------------------------------------------
-- Verificacion rapida (opcional)
-- SHOW TRIGGERS LIKE 'tipo_vialidad';
-- SHOW PROCEDURE STATUS WHERE Db = 'base_inegi_correccion_final' AND Name LIKE 'sp_m2%';
-- ---------------------------------------------------------------------


-- =====================================================================
-- SIACC - Modulo 3: Clasificacion Economica
-- Tabla: actividad
-- Contenido:
--   1. Procedimientos almacenados para altas, consultas, actualizacion,
--      baja controlada y validacion de existencia de giros economicos
-- La bitacora y los triggers de este modulo estan en modulo5_bitacoras.sql
-- Se puede ejecutar varias veces. No borra datos de las tablas oficiales.
-- =====================================================================

USE base_inegi_correccion_final;

-- ---------------------------------------------------------------------
-- 1. Procedimientos almacenados
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_m3_actividad_existe;
DROP PROCEDURE IF EXISTS sp_m3_actividad_consultar;
DROP PROCEDURE IF EXISTS sp_m3_actividad_alta;
DROP PROCEDURE IF EXISTS sp_m3_actividad_actualizar;
DROP PROCEDURE IF EXISTS sp_m3_actividad_eliminar;

DELIMITER $$

-- Validacion de existencia: p_existe = 1 si el codigo existe, 0 si no
CREATE PROCEDURE sp_m3_actividad_existe(
    IN  p_codigo CHAR(6),
    OUT p_existe TINYINT
)
BEGIN
    SET p_existe = IF(EXISTS (SELECT 1 FROM actividad WHERE codigo_actividad = TRIM(p_codigo)), 1, 0);
END$$

-- Consulta: texto en el nombre y rango de codigos (BETWEEN).
-- Incluye cuantos establecimientos tiene cada giro.
CREATE PROCEDURE sp_m3_actividad_consultar(
    IN p_texto VARCHAR(100),
    IN p_desde CHAR(6),
    IN p_hasta CHAR(6)
)
BEGIN
    SELECT a.codigo_actividad, a.nombre_actividad, COUNT(e.id_establecimiento) AS establecimientos
    FROM actividad a
    LEFT JOIN establecimiento e ON e.codigo_actividad = a.codigo_actividad
    WHERE a.nombre_actividad LIKE CONCAT('%', IFNULL(TRIM(p_texto), ''), '%')
      AND a.codigo_actividad BETWEEN IFNULL(NULLIF(TRIM(p_desde), ''), '000000')
                                 AND IFNULL(NULLIF(TRIM(p_hasta), ''), '999999')
    GROUP BY a.codigo_actividad, a.nombre_actividad
    ORDER BY a.codigo_actividad;
END$$

CREATE PROCEDURE sp_m3_actividad_alta(
    IN p_codigo CHAR(6),
    IN p_nombre VARCHAR(200)
)
BEGIN
    DECLARE v_codigo CHAR(6);
    DECLARE v_nombre VARCHAR(200);
    DECLARE v_msg VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET v_codigo = TRIM(p_codigo);
    SET v_nombre = TRIM(p_nombre);
    IF v_codigo IS NULL OR v_codigo NOT REGEXP '^[0-9]{6}$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El codigo de actividad debe tener 6 digitos (SCIAN).';
    END IF;
    IF v_nombre IS NULL OR v_nombre = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nombre de la actividad es obligatorio.';
    END IF;

    START TRANSACTION;
        IF EXISTS (SELECT 1 FROM actividad WHERE codigo_actividad = v_codigo FOR UPDATE) THEN
            SET v_msg = CONCAT('Ya existe la actividad con codigo ', v_codigo, '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        INSERT INTO actividad (codigo_actividad, nombre_actividad) VALUES (v_codigo, v_nombre);
    COMMIT;
END$$

CREATE PROCEDURE sp_m3_actividad_actualizar(
    IN p_codigo CHAR(6),
    IN p_nombre VARCHAR(200)
)
BEGIN
    DECLARE v_nombre VARCHAR(200);
    DECLARE v_msg VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET v_nombre = TRIM(p_nombre);
    IF v_nombre IS NULL OR v_nombre = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nombre de la actividad es obligatorio.';
    END IF;

    START TRANSACTION;
        IF NOT EXISTS (SELECT 1 FROM actividad WHERE codigo_actividad = TRIM(p_codigo) FOR UPDATE) THEN
            SET v_msg = CONCAT('No existe la actividad con codigo ', IFNULL(p_codigo, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        UPDATE actividad SET nombre_actividad = v_nombre WHERE codigo_actividad = TRIM(p_codigo);
    COMMIT;
END$$

CREATE PROCEDURE sp_m3_actividad_eliminar(
    IN p_codigo CHAR(6)
)
BEGIN
    DECLARE v_usos INT DEFAULT 0;
    DECLARE v_msg VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
        IF NOT EXISTS (SELECT 1 FROM actividad WHERE codigo_actividad = TRIM(p_codigo) FOR UPDATE) THEN
            SET v_msg = CONCAT('No existe la actividad con codigo ', IFNULL(p_codigo, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        -- Baja controlada: no se borra un giro que tenga establecimientos
        SELECT COUNT(*) INTO v_usos FROM establecimiento WHERE codigo_actividad = TRIM(p_codigo);
        IF v_usos > 0 THEN
            SET v_msg = CONCAT('No se puede eliminar: ', v_usos, ' establecimientos tienen este giro.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        DELETE FROM actividad WHERE codigo_actividad = TRIM(p_codigo);
    COMMIT;
END$$

DELIMITER ;


-- =====================================================================
-- SIACC - Modulo 4: Nucleo de Establecimientos y Direcciones
-- Tablas: establecimiento, direccion (+ detalle_vialidad de la direccion)
-- Contenido:
--   1. Columna estatus ('ALTA' / 'BAJA') para bajas controladas (logicas)
--   2. Vista vw_m4_establecimientos con JOIN multiples
--   3. Procedimientos transaccionales: alta con validacion de llaves
--      foraneas, actualizacion, baja controlada y reactivacion
--   4. Complementos: vista vw_establecimientos_completo y procedimientos
--      sp_actividad_*, sp_direccion_* y sp_establecimiento_* (antes
--      modulo4_faltantes.sql)
-- La bitacora y los triggers de este modulo estan en modulo5_bitacoras.sql
-- Se puede ejecutar varias veces. Nunca borra fisicamente establecimientos.
-- =====================================================================

USE base_inegi_correccion_final;

-- ---------------------------------------------------------------------
-- 1. Columna estatus (se agrega solo si no existe)
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_m4_agregar_estatus;
DELIMITER $$
CREATE PROCEDURE sp_m4_agregar_estatus()
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.COLUMNS
                   WHERE TABLE_SCHEMA = DATABASE()
                     AND TABLE_NAME = 'establecimiento'
                     AND COLUMN_NAME = 'estatus') THEN
        ALTER TABLE establecimiento
            ADD COLUMN estatus VARCHAR(10) NOT NULL DEFAULT 'ALTA';
    END IF;
END$$
DELIMITER ;
CALL sp_m4_agregar_estatus();
DROP PROCEDURE IF EXISTS sp_m4_agregar_estatus;

-- ---------------------------------------------------------------------
-- 2. Vista con JOIN multiples (consulta completa de un local comercial)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_m4_establecimientos AS
SELECT e.id_establecimiento,
       e.clee,
       e.nombre_establecimiento,
       e.razon_social,
       e.codigo_actividad,
       a.nombre_actividad,
       e.personal_ocupado,
       e.telefono,
       e.correo_electronico,
       e.tipo_unidad_economica,
       e.fecha_alta,
       e.estatus,
       d.id_direccion,
       tv.nombre_tipo_vialidad,
       dv.nombre_vialidad,
       d.numero_exterior,
       ase.tipo_asentamiento,
       d.codigo_postal,
       l.id_localidad,
       l.nombre_localidad,
       m.nombre_municipio,
       ent.cve_ent,
       ent.nombre_entidad
FROM establecimiento e
JOIN actividad    a   ON a.codigo_actividad = e.codigo_actividad
JOIN direccion    d   ON d.id_direccion = e.id_direccion
JOIN asentamiento ase ON ase.id_asentamiento = d.id_asentamiento
JOIN localidad    l   ON l.id_localidad = d.id_localidad
JOIN municipio    m   ON m.cve_ent = l.cve_ent AND m.cve_mun = l.cve_mun
JOIN entidad      ent ON ent.cve_ent = m.cve_ent
LEFT JOIN detalle_vialidad dv
       ON dv.id_detalle_vialidad = (SELECT MIN(x.id_detalle_vialidad)
                                    FROM detalle_vialidad x
                                    WHERE x.id_direccion = d.id_direccion)
LEFT JOIN tipo_vialidad tv ON tv.id_tipo_vialidad = dv.id_tipo_vialidad;

-- ---------------------------------------------------------------------
-- 3. Procedimientos almacenados transaccionales
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_m4_establecimiento_alta;
DROP PROCEDURE IF EXISTS sp_m4_establecimiento_actualizar;
DROP PROCEDURE IF EXISTS sp_m4_establecimiento_baja;
DROP PROCEDURE IF EXISTS sp_m4_establecimiento_reactivar;
DROP PROCEDURE IF EXISTS sp_m4_establecimiento_existe;
DROP PROCEDURE IF EXISTS sp_m4_direccion_existe;

DELIMITER $$

-- Validacion de existencia de un establecimiento por su CLEE.
-- p_existe = 1 si existe; p_id y p_estatus devuelven sus datos (NULL si no existe).
CREATE PROCEDURE sp_m4_establecimiento_existe(
    IN  p_clee    VARCHAR(30),
    OUT p_existe  TINYINT,
    OUT p_id      INT,
    OUT p_estatus VARCHAR(10)
)
BEGIN
    SET p_id = NULL;
    SET p_estatus = NULL;
    SELECT id_establecimiento, estatus INTO p_id, p_estatus
    FROM establecimiento WHERE clee = UPPER(TRIM(p_clee)) LIMIT 1;
    SET p_existe = IF(p_id IS NULL, 0, 1);
END$$

-- Validacion de existencia de una direccion.
-- p_existe = 1 si existe; p_usos = cuantos establecimientos la usan.
CREATE PROCEDURE sp_m4_direccion_existe(
    IN  p_id_direccion INT,
    OUT p_existe       TINYINT,
    OUT p_usos         INT
)
BEGIN
    SET p_existe = IF(EXISTS (SELECT 1 FROM direccion WHERE id_direccion = p_id_direccion), 1, 0);
    SELECT COUNT(*) INTO p_usos FROM establecimiento WHERE id_direccion = p_id_direccion;
END$$

-- Alta: crea direccion + vialidad principal + establecimiento en UNA transaccion.
-- Valida todas las llaves foraneas antes de insertar.
CREATE PROCEDURE sp_m4_establecimiento_alta(
    IN  p_clee             VARCHAR(30),
    IN  p_nombre           VARCHAR(200),
    IN  p_razon_social     VARCHAR(200),
    IN  p_codigo_actividad CHAR(6),
    IN  p_personal_ocupado VARCHAR(20),
    IN  p_telefono         VARCHAR(20),
    IN  p_correo           VARCHAR(100),
    IN  p_tipo_unidad      VARCHAR(10),
    IN  p_id_localidad     INT,
    IN  p_id_asentamiento  INT,
    IN  p_codigo_postal    VARCHAR(10),
    IN  p_numero_exterior  VARCHAR(10),
    IN  p_id_tipo_vialidad INT,
    IN  p_nombre_vialidad  VARCHAR(160),
    OUT p_id               INT
)
BEGIN
    DECLARE v_clee   VARCHAR(30);
    DECLARE v_nombre VARCHAR(200);
    DECLARE v_id_dir INT;
    DECLARE v_id_dv  INT;
    DECLARE v_msg    VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET v_clee   = UPPER(TRIM(p_clee));
    SET v_nombre = UPPER(TRIM(p_nombre));
    IF v_clee IS NULL OR v_clee = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La CLEE es obligatoria.';
    END IF;
    IF v_nombre IS NULL OR v_nombre = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nombre del establecimiento es obligatorio.';
    END IF;
    IF TRIM(IFNULL(p_nombre_vialidad, '')) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nombre de la calle (vialidad) es obligatorio.';
    END IF;

    START TRANSACTION;
        -- Validacion de llaves foraneas
        IF NOT EXISTS (SELECT 1 FROM actividad WHERE codigo_actividad = TRIM(p_codigo_actividad)) THEN
            SET v_msg = CONCAT('No existe la actividad ', IFNULL(p_codigo_actividad, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
        IF NOT EXISTS (SELECT 1 FROM localidad WHERE id_localidad = p_id_localidad) THEN
            SET v_msg = CONCAT('No existe la localidad con id ', IFNULL(p_id_localidad, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
        IF NOT EXISTS (SELECT 1 FROM asentamiento WHERE id_asentamiento = p_id_asentamiento) THEN
            SET v_msg = CONCAT('No existe el asentamiento con id ', IFNULL(p_id_asentamiento, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
        IF p_id_tipo_vialidad IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM tipo_vialidad WHERE id_tipo_vialidad = p_id_tipo_vialidad) THEN
            SET v_msg = CONCAT('No existe el tipo de vialidad con id ', p_id_tipo_vialidad, '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
        IF EXISTS (SELECT 1 FROM establecimiento WHERE clee = v_clee) THEN
            SET v_msg = CONCAT('Ya existe un establecimiento con la CLEE ', v_clee, '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        -- 1) Direccion
        SELECT IFNULL(MAX(id_direccion), 0) + 1 INTO v_id_dir FROM direccion FOR UPDATE;
        INSERT INTO direccion (id_direccion, id_localidad, id_asentamiento, codigo_postal, numero_exterior)
        VALUES (v_id_dir, p_id_localidad, p_id_asentamiento,
                NULLIF(TRIM(p_codigo_postal), ''), NULLIF(TRIM(p_numero_exterior), ''));

        -- 2) Vialidad principal de la direccion
        SELECT IFNULL(MAX(id_detalle_vialidad), 0) + 1 INTO v_id_dv FROM detalle_vialidad FOR UPDATE;
        INSERT INTO detalle_vialidad (id_detalle_vialidad, id_direccion, id_tipo_vialidad, nombre_vialidad)
        VALUES (v_id_dv, v_id_dir, p_id_tipo_vialidad, TRIM(p_nombre_vialidad));

        -- 3) Establecimiento
        SELECT IFNULL(MAX(id_establecimiento), 0) + 1 INTO p_id FROM establecimiento FOR UPDATE;
        INSERT INTO establecimiento
            (id_establecimiento, clee, nombre_establecimiento, razon_social, codigo_actividad,
             id_direccion, personal_ocupado, telefono, correo_electronico, tipo_unidad_economica,
             fecha_alta, estatus)
        VALUES (p_id, v_clee, v_nombre, NULLIF(TRIM(p_razon_social), ''), TRIM(p_codigo_actividad),
                v_id_dir, NULLIF(TRIM(p_personal_ocupado), ''), NULLIF(TRIM(p_telefono), ''),
                NULLIF(TRIM(p_correo), ''), NULLIF(TRIM(p_tipo_unidad), ''),
                DATE_FORMAT(CURDATE(), '%Y-%m'), 'ALTA');
    COMMIT;
END$$

-- Actualizacion de datos del establecimiento y de su direccion (misma transaccion)
CREATE PROCEDURE sp_m4_establecimiento_actualizar(
    IN p_id               INT,
    IN p_nombre           VARCHAR(200),
    IN p_razon_social     VARCHAR(200),
    IN p_codigo_actividad CHAR(6),
    IN p_personal_ocupado VARCHAR(20),
    IN p_telefono         VARCHAR(20),
    IN p_correo           VARCHAR(100),
    IN p_codigo_postal    VARCHAR(10),
    IN p_numero_exterior  VARCHAR(10)
)
BEGIN
    DECLARE v_estatus VARCHAR(10);
    DECLARE v_id_dir  INT;
    DECLARE v_nombre  VARCHAR(200);
    DECLARE v_msg     VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET v_nombre = UPPER(TRIM(p_nombre));
    IF v_nombre IS NULL OR v_nombre = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nombre del establecimiento es obligatorio.';
    END IF;

    START TRANSACTION;
        SELECT estatus, id_direccion INTO v_estatus, v_id_dir
        FROM establecimiento WHERE id_establecimiento = p_id FOR UPDATE;

        IF v_id_dir IS NULL THEN
            SET v_msg = CONCAT('No existe el establecimiento con id ', IFNULL(p_id, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
        IF v_estatus = 'BAJA' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El establecimiento esta dado de BAJA; reactivalo antes de modificarlo.';
        END IF;
        IF NOT EXISTS (SELECT 1 FROM actividad WHERE codigo_actividad = TRIM(p_codigo_actividad)) THEN
            SET v_msg = CONCAT('No existe la actividad ', IFNULL(p_codigo_actividad, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;

        UPDATE establecimiento
        SET nombre_establecimiento = v_nombre,
            razon_social           = NULLIF(TRIM(p_razon_social), ''),
            codigo_actividad       = TRIM(p_codigo_actividad),
            personal_ocupado       = NULLIF(TRIM(p_personal_ocupado), ''),
            telefono               = NULLIF(TRIM(p_telefono), ''),
            correo_electronico     = NULLIF(TRIM(p_correo), '')
        WHERE id_establecimiento = p_id;

        UPDATE direccion
        SET codigo_postal   = NULLIF(TRIM(p_codigo_postal), ''),
            numero_exterior = NULLIF(TRIM(p_numero_exterior), '')
        WHERE id_direccion = v_id_dir;
    COMMIT;
END$$

-- Baja controlada (logica): estatus = 'BAJA'. No borra el registro ni su direccion.
CREATE PROCEDURE sp_m4_establecimiento_baja(
    IN p_id INT
)
BEGIN
    DECLARE v_estatus VARCHAR(10);
    DECLARE v_msg VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
        SELECT estatus INTO v_estatus FROM establecimiento WHERE id_establecimiento = p_id FOR UPDATE;
        IF v_estatus IS NULL THEN
            SET v_msg = CONCAT('No existe el establecimiento con id ', IFNULL(p_id, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
        IF v_estatus = 'BAJA' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El establecimiento ya estaba dado de BAJA.';
        END IF;

        UPDATE establecimiento SET estatus = 'BAJA' WHERE id_establecimiento = p_id;
    COMMIT;
END$$

CREATE PROCEDURE sp_m4_establecimiento_reactivar(
    IN p_id INT
)
BEGIN
    DECLARE v_estatus VARCHAR(10);
    DECLARE v_msg VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
        SELECT estatus INTO v_estatus FROM establecimiento WHERE id_establecimiento = p_id FOR UPDATE;
        IF v_estatus IS NULL THEN
            SET v_msg = CONCAT('No existe el establecimiento con id ', IFNULL(p_id, 'NULL'), '.');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
        IF v_estatus = 'ALTA' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El establecimiento ya esta de ALTA.';
        END IF;

        UPDATE establecimiento SET estatus = 'ALTA' WHERE id_establecimiento = p_id;
    COMMIT;
END$$

DELIMITER ;

-- ---------------------------------------------------------------------
-- 4. Complementos del modulo 4 (integrados desde modulo4_faltantes.sql)
--    Vista vw_establecimientos_completo y procedimientos sp_actividad_*,
--    sp_direccion_* y sp_establecimiento_*. Las bajas logicas y los cambios
--    se registran en la bitacora mediante los triggers de modulo5_bitacoras.sql
-- ---------------------------------------------------------------------
SET @modo_anterior = @@sql_mode;
SET SESSION sql_mode = 'ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- Vista con multiples JOIN. Muestra una vialidad por direccion (la de menor id)
-- para no repetir establecimientos.
DROP VIEW IF EXISTS vw_establecimientos_completo;
CREATE VIEW vw_establecimientos_completo AS
SELECT e.id_establecimiento, e.clee, e.nombre_establecimiento, e.razon_social,
       e.estatus, e.telefono, e.tipo_unidad_economica,
       a.codigo_actividad, a.nombre_actividad,
       d.id_direccion, tv.nombre_tipo_vialidad, dv.nombre_vialidad,
       d.numero_exterior, s.tipo_asentamiento, d.codigo_postal,
       l.nombre_localidad, m.nombre_municipio, en.nombre_entidad
FROM establecimiento e
INNER JOIN actividad a ON a.codigo_actividad = e.codigo_actividad
INNER JOIN direccion d ON d.id_direccion = e.id_direccion
INNER JOIN asentamiento s ON s.id_asentamiento = d.id_asentamiento
INNER JOIN localidad l ON l.id_localidad = d.id_localidad
INNER JOIN municipio m ON m.cve_ent = l.cve_ent AND m.cve_mun = l.cve_mun
INNER JOIN entidad en ON en.cve_ent = m.cve_ent
LEFT JOIN detalle_vialidad dv ON dv.id_detalle_vialidad = (
    SELECT MIN(x.id_detalle_vialidad) FROM detalle_vialidad x
    WHERE x.id_direccion = d.id_direccion)
LEFT JOIN tipo_vialidad tv ON tv.id_tipo_vialidad = dv.id_tipo_vialidad;

DROP PROCEDURE IF EXISTS sp_actividad_alta;
DROP PROCEDURE IF EXISTS sp_actividad_actualizar;
DROP PROCEDURE IF EXISTS sp_direccion_alta;
DROP PROCEDURE IF EXISTS sp_establecimiento_completo_alta;
DROP PROCEDURE IF EXISTS sp_establecimiento_actualizar;
DROP PROCEDURE IF EXISTS sp_establecimiento_baja;
DROP PROCEDURE IF EXISTS sp_direccion_actualizar;

DELIMITER $$

CREATE PROCEDURE sp_actividad_alta(IN p_codigo VARCHAR(20), IN p_nombre VARCHAR(200))
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    IF COALESCE(TRIM(p_codigo), '') NOT REGEXP '^[0-9]{6}$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El codigo debe tener 6 digitos';
    END IF;
    IF COALESCE(TRIM(p_nombre), '') = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nombre es obligatorio';
    END IF;
    IF EXISTS (SELECT 1 FROM actividad WHERE codigo_actividad = TRIM(p_codigo)) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La actividad ya existe';
    END IF;
    INSERT INTO actividad (codigo_actividad, nombre_actividad)
    VALUES (TRIM(p_codigo), TRIM(p_nombre));
    COMMIT;
    SELECT 'Actividad guardada' AS resultado;
END$$

CREATE PROCEDURE sp_actividad_actualizar(IN p_codigo VARCHAR(20), IN p_nombre VARCHAR(200))
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    IF COALESCE(TRIM(p_nombre), '') = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nombre es obligatorio';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM actividad WHERE codigo_actividad = TRIM(p_codigo)) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La actividad no existe';
    END IF;
    UPDATE actividad SET nombre_actividad = TRIM(p_nombre)
    WHERE codigo_actividad = TRIM(p_codigo);
    COMMIT;
    SELECT 'Actividad actualizada' AS resultado;
END$$

CREATE PROCEDURE sp_direccion_alta(IN p_localidad INT, IN p_asentamiento INT,
    IN p_cp VARCHAR(10), IN p_numero VARCHAR(10))
BEGIN
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    IF NOT EXISTS (SELECT 1 FROM localidad WHERE id_localidad = p_localidad) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La localidad no existe';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM asentamiento WHERE id_asentamiento = p_asentamiento) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El asentamiento no existe';
    END IF;
    SELECT COALESCE(MAX(id_direccion), 0) + 1 INTO v_id FROM direccion FOR UPDATE;
    INSERT INTO direccion (id_direccion, id_localidad, id_asentamiento, codigo_postal, numero_exterior)
    VALUES (v_id, p_localidad, p_asentamiento, NULLIF(TRIM(p_cp), ''), NULLIF(TRIM(p_numero), ''));
    COMMIT;
    SELECT CONCAT('Direccion guardada con ID ', v_id) AS resultado;
END$$

CREATE PROCEDURE sp_establecimiento_completo_alta(
    IN p_clee VARCHAR(30), IN p_nombre VARCHAR(200), IN p_razon VARCHAR(200),
    IN p_tipo VARCHAR(10), IN p_actividad VARCHAR(6), IN p_localidad INT,
    IN p_asentamiento INT, IN p_cp VARCHAR(10), IN p_numero VARCHAR(10),
    IN p_tipo_vialidad INT, IN p_vialidad VARCHAR(160))
BEGIN
    DECLARE v_dir INT;
    DECLARE v_detalle INT;
    DECLARE v_est INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    IF COALESCE(TRIM(p_clee), '') = '' OR COALESCE(TRIM(p_nombre), '') = ''
       OR COALESCE(TRIM(p_vialidad), '') = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CLEE, nombre y vialidad son obligatorios';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM actividad WHERE codigo_actividad = p_actividad) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La actividad no existe';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM localidad WHERE id_localidad = p_localidad) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La localidad no existe';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM asentamiento WHERE id_asentamiento = p_asentamiento) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El asentamiento no existe';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM tipo_vialidad WHERE id_tipo_vialidad = p_tipo_vialidad) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El tipo de vialidad no existe';
    END IF;

    -- Los ids no son AUTO_INCREMENT
    SELECT COALESCE(MAX(id_establecimiento), 0) + 1 INTO v_est FROM establecimiento FOR UPDATE;
    IF EXISTS (SELECT 1 FROM establecimiento WHERE clee = UPPER(TRIM(p_clee))) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ya existe un establecimiento con ese CLEE';
    END IF;
    SELECT COALESCE(MAX(id_direccion), 0) + 1 INTO v_dir FROM direccion FOR UPDATE;
    SELECT COALESCE(MAX(id_detalle_vialidad), 0) + 1 INTO v_detalle FROM detalle_vialidad FOR UPDATE;

    INSERT INTO direccion (id_direccion, id_localidad, id_asentamiento, codigo_postal, numero_exterior)
    VALUES (v_dir, p_localidad, p_asentamiento, NULLIF(TRIM(p_cp), ''), NULLIF(TRIM(p_numero), ''));

    INSERT INTO detalle_vialidad (id_detalle_vialidad, id_direccion, id_tipo_vialidad, nombre_vialidad)
    VALUES (v_detalle, v_dir, p_tipo_vialidad, TRIM(p_vialidad));

    INSERT INTO establecimiento (id_establecimiento, clee, nombre_establecimiento, razon_social,
        codigo_actividad, id_direccion, tipo_unidad_economica, fecha_alta, estatus)
    VALUES (v_est, UPPER(TRIM(p_clee)), TRIM(p_nombre), NULLIF(TRIM(p_razon), ''),
        p_actividad, v_dir, NULLIF(UPPER(TRIM(p_tipo)), ''),
        DATE_FORMAT(CURDATE(), '%Y-%m'), 'ALTA');
    COMMIT;
    SELECT CONCAT('Establecimiento guardado con ID ', v_est) AS resultado;
END$$

CREATE PROCEDURE sp_establecimiento_actualizar(IN p_id INT, IN p_nombre VARCHAR(200),
    IN p_razon VARCHAR(200), IN p_telefono VARCHAR(20))
BEGIN
    DECLARE v_n INT;
    DECLARE v_estatus VARCHAR(10);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    SELECT COUNT(*), MAX(estatus) INTO v_n, v_estatus
    FROM establecimiento WHERE id_establecimiento = p_id FOR UPDATE;
    IF v_n = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El establecimiento no existe';
    END IF;
    IF UPPER(TRIM(v_estatus)) = 'BAJA' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No se puede modificar un establecimiento dado de baja';
    END IF;
    IF COALESCE(TRIM(p_nombre), '') = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nombre es obligatorio';
    END IF;
    -- Un campo opcional vacio conserva el valor anterior
    UPDATE establecimiento
    SET nombre_establecimiento = TRIM(p_nombre),
        razon_social = COALESCE(NULLIF(TRIM(p_razon), ''), razon_social),
        telefono = COALESCE(NULLIF(TRIM(p_telefono), ''), telefono)
    WHERE id_establecimiento = p_id;
    COMMIT;
    SELECT 'Establecimiento actualizado' AS resultado;
END$$

CREATE PROCEDURE sp_establecimiento_baja(IN p_id INT)
BEGIN
    DECLARE v_n INT;
    DECLARE v_estatus VARCHAR(10);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    SELECT COUNT(*), MAX(estatus) INTO v_n, v_estatus
    FROM establecimiento WHERE id_establecimiento = p_id FOR UPDATE;
    IF v_n = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El establecimiento no existe';
    END IF;
    IF UPPER(TRIM(v_estatus)) = 'BAJA' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El establecimiento ya estaba dado de baja';
    END IF;
    -- Baja logica: el trigger la registra en la bitacora
    UPDATE establecimiento SET estatus = 'BAJA' WHERE id_establecimiento = p_id;
    COMMIT;
    SELECT 'Establecimiento dado de baja' AS resultado;
END$$

CREATE PROCEDURE sp_direccion_actualizar(IN p_id_establecimiento INT,
    IN p_cp VARCHAR(10), IN p_numero VARCHAR(10))
BEGIN
    DECLARE v_n INT;
    DECLARE v_estatus VARCHAR(10);
    DECLARE v_dir INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    SELECT COUNT(*), MAX(estatus), MAX(id_direccion) INTO v_n, v_estatus, v_dir
    FROM establecimiento WHERE id_establecimiento = p_id_establecimiento FOR UPDATE;
    IF v_n = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El establecimiento no existe';
    END IF;
    IF UPPER(TRIM(v_estatus)) = 'BAJA' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No se puede modificar un establecimiento dado de baja';
    END IF;
    IF (SELECT COUNT(*) FROM establecimiento WHERE id_direccion = v_dir) > 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Direccion compartida: no se modifica para no afectar a otros locales';
    END IF;
    UPDATE direccion
    SET codigo_postal = COALESCE(NULLIF(TRIM(p_cp), ''), codigo_postal),
        numero_exterior = COALESCE(NULLIF(TRIM(p_numero), ''), numero_exterior)
    WHERE id_direccion = v_dir;
    COMMIT;
    SELECT 'Direccion actualizada' AS resultado;
END$$

DELIMITER ;
SET SESSION sql_mode = @modo_anterior;


-- =====================================================================
-- SIACC - Bitacoras (modulo externo de auditoria)
-- Tablas: bitacora_infraestructura, bitacora_actividad, bitacora_establecimiento
-- Contenido:
--   1. Bitacora de infraestructura (tipo_vialidad, asentamiento, detalle_vialidad)
--   2. Bitacora de actividades (actividad)
--   3. Bitacora de establecimientos (establecimiento: altas, cambios, BAJA, REACTIVA)
-- Cada bitacora tiene su tabla y sus triggers AFTER INSERT / UPDATE / DELETE.
-- Ejecutar DESPUES de los modulos 1 a 4 (usa la columna establecimiento.estatus).
-- Se puede ejecutar varias veces. No borra datos de las tablas oficiales.
-- =====================================================================

USE base_inegi_correccion_final;


-- #####################################################################
-- 1. BITACORA DE INFRAESTRUCTURA (modulo 2)
-- #####################################################################

-- ---------------------------------------------------------------------
-- 1.1 Tabla bitacora_infraestructura
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS bitacora_infraestructura (
    id_bitacora    INT          NOT NULL AUTO_INCREMENT,
    tabla          VARCHAR(30)  NOT NULL,
    operacion      VARCHAR(10)  NOT NULL,
    id_registro    INT          NOT NULL,
    valor_anterior VARCHAR(255) DEFAULT NULL,
    valor_nuevo    VARCHAR(255) DEFAULT NULL,
    usuario        VARCHAR(100) NOT NULL,
    fecha          DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id_bitacora)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------------------------------------------------------------------
-- 1.2 Triggers de infraestructura (modulo 2)
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_m2_tipo_vialidad_ai;
DROP TRIGGER IF EXISTS trg_m2_tipo_vialidad_au;
DROP TRIGGER IF EXISTS trg_m2_tipo_vialidad_ad;
DROP TRIGGER IF EXISTS trg_m2_asentamiento_ai;
DROP TRIGGER IF EXISTS trg_m2_asentamiento_au;
DROP TRIGGER IF EXISTS trg_m2_asentamiento_ad;
DROP TRIGGER IF EXISTS trg_m2_detalle_vialidad_ai;
DROP TRIGGER IF EXISTS trg_m2_detalle_vialidad_au;
DROP TRIGGER IF EXISTS trg_m2_detalle_vialidad_ad;

DELIMITER $$

-- tipo_vialidad --------------------------------------------------------
CREATE TRIGGER trg_m2_tipo_vialidad_ai
AFTER INSERT ON tipo_vialidad
FOR EACH ROW
BEGIN
    INSERT INTO bitacora_infraestructura
        (tabla, operacion, id_registro, valor_anterior, valor_nuevo, usuario)
    VALUES ('tipo_vialidad', 'INSERT', NEW.id_tipo_vialidad,
            NULL, NEW.nombre_tipo_vialidad, USER());
END$$

CREATE TRIGGER trg_m2_tipo_vialidad_au
AFTER UPDATE ON tipo_vialidad
FOR EACH ROW
BEGIN
    -- Solo se registra si el nombre cambio de verdad
    IF NOT (OLD.nombre_tipo_vialidad <=> NEW.nombre_tipo_vialidad) THEN
        INSERT INTO bitacora_infraestructura
            (tabla, operacion, id_registro, valor_anterior, valor_nuevo, usuario)
        VALUES ('tipo_vialidad', 'UPDATE', NEW.id_tipo_vialidad,
                OLD.nombre_tipo_vialidad, NEW.nombre_tipo_vialidad, USER());
    END IF;
END$$

CREATE TRIGGER trg_m2_tipo_vialidad_ad
AFTER DELETE ON tipo_vialidad
FOR EACH ROW
BEGIN
    INSERT INTO bitacora_infraestructura
        (tabla, operacion, id_registro, valor_anterior, valor_nuevo, usuario)
    VALUES ('tipo_vialidad', 'DELETE', OLD.id_tipo_vialidad,
            OLD.nombre_tipo_vialidad, NULL, USER());
END$$

-- asentamiento ---------------------------------------------------------
CREATE TRIGGER trg_m2_asentamiento_ai
AFTER INSERT ON asentamiento
FOR EACH ROW
BEGIN
    INSERT INTO bitacora_infraestructura
        (tabla, operacion, id_registro, valor_anterior, valor_nuevo, usuario)
    VALUES ('asentamiento', 'INSERT', NEW.id_asentamiento,
            NULL, NEW.tipo_asentamiento, USER());
END$$

CREATE TRIGGER trg_m2_asentamiento_au
AFTER UPDATE ON asentamiento
FOR EACH ROW
BEGIN
    IF NOT (OLD.tipo_asentamiento <=> NEW.tipo_asentamiento) THEN
        INSERT INTO bitacora_infraestructura
            (tabla, operacion, id_registro, valor_anterior, valor_nuevo, usuario)
        VALUES ('asentamiento', 'UPDATE', NEW.id_asentamiento,
                OLD.tipo_asentamiento, NEW.tipo_asentamiento, USER());
    END IF;
END$$

CREATE TRIGGER trg_m2_asentamiento_ad
AFTER DELETE ON asentamiento
FOR EACH ROW
BEGIN
    INSERT INTO bitacora_infraestructura
        (tabla, operacion, id_registro, valor_anterior, valor_nuevo, usuario)
    VALUES ('asentamiento', 'DELETE', OLD.id_asentamiento,
            OLD.tipo_asentamiento, NULL, USER());
END$$

-- detalle_vialidad -----------------------------------------------------
-- Formato del valor: id_direccion | id_tipo_vialidad | nombre_vialidad
CREATE TRIGGER trg_m2_detalle_vialidad_ai
AFTER INSERT ON detalle_vialidad
FOR EACH ROW
BEGIN
    INSERT INTO bitacora_infraestructura
        (tabla, operacion, id_registro, valor_anterior, valor_nuevo, usuario)
    VALUES ('detalle_vialidad', 'INSERT', NEW.id_detalle_vialidad, NULL,
            LEFT(CONCAT(NEW.id_direccion, ' | ', IFNULL(NEW.id_tipo_vialidad, 'NULL'),
                        ' | ', IFNULL(NEW.nombre_vialidad, 'NULL')), 255),
            USER());
END$$

CREATE TRIGGER trg_m2_detalle_vialidad_au
AFTER UPDATE ON detalle_vialidad
FOR EACH ROW
BEGIN
    IF NOT (OLD.id_direccion     <=> NEW.id_direccion)
       OR NOT (OLD.id_tipo_vialidad <=> NEW.id_tipo_vialidad)
       OR NOT (OLD.nombre_vialidad  <=> NEW.nombre_vialidad) THEN
        INSERT INTO bitacora_infraestructura
            (tabla, operacion, id_registro, valor_anterior, valor_nuevo, usuario)
        VALUES ('detalle_vialidad', 'UPDATE', NEW.id_detalle_vialidad,
                LEFT(CONCAT(OLD.id_direccion, ' | ', IFNULL(OLD.id_tipo_vialidad, 'NULL'),
                            ' | ', IFNULL(OLD.nombre_vialidad, 'NULL')), 255),
                LEFT(CONCAT(NEW.id_direccion, ' | ', IFNULL(NEW.id_tipo_vialidad, 'NULL'),
                            ' | ', IFNULL(NEW.nombre_vialidad, 'NULL')), 255),
                USER());
    END IF;
END$$

CREATE TRIGGER trg_m2_detalle_vialidad_ad
AFTER DELETE ON detalle_vialidad
FOR EACH ROW
BEGIN
    INSERT INTO bitacora_infraestructura
        (tabla, operacion, id_registro, valor_anterior, valor_nuevo, usuario)
    VALUES ('detalle_vialidad', 'DELETE', OLD.id_detalle_vialidad,
            LEFT(CONCAT(OLD.id_direccion, ' | ', IFNULL(OLD.id_tipo_vialidad, 'NULL'),
                        ' | ', IFNULL(OLD.nombre_vialidad, 'NULL')), 255),
            NULL, USER());
END$$

DELIMITER ;

-- #####################################################################
-- 2. BITACORA DE ACTIVIDADES (modulo 3)
-- #####################################################################

-- ---------------------------------------------------------------------
-- 2.1 Tabla bitacora_actividad
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS bitacora_actividad (
    id_bitacora     INT          NOT NULL AUTO_INCREMENT,
    operacion       VARCHAR(10)  NOT NULL,
    codigo          CHAR(6)      NOT NULL,
    nombre_anterior VARCHAR(200) DEFAULT NULL,
    nombre_nuevo    VARCHAR(200) DEFAULT NULL,
    usuario         VARCHAR(100) NOT NULL,
    fecha           DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id_bitacora)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------------------------------------------------------------------
-- 2.2 Triggers de actividad (modulo 3)
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_m3_actividad_ai;
DROP TRIGGER IF EXISTS trg_m3_actividad_au;
DROP TRIGGER IF EXISTS trg_m3_actividad_ad;

DELIMITER $$

CREATE TRIGGER trg_m3_actividad_ai
AFTER INSERT ON actividad
FOR EACH ROW
BEGIN
    INSERT INTO bitacora_actividad (operacion, codigo, nombre_anterior, nombre_nuevo, usuario)
    VALUES ('INSERT', NEW.codigo_actividad, NULL, NEW.nombre_actividad, USER());
END$$

CREATE TRIGGER trg_m3_actividad_au
AFTER UPDATE ON actividad
FOR EACH ROW
BEGIN
    IF NOT (OLD.nombre_actividad <=> NEW.nombre_actividad) THEN
        INSERT INTO bitacora_actividad (operacion, codigo, nombre_anterior, nombre_nuevo, usuario)
        VALUES ('UPDATE', NEW.codigo_actividad, OLD.nombre_actividad, NEW.nombre_actividad, USER());
    END IF;
END$$

CREATE TRIGGER trg_m3_actividad_ad
AFTER DELETE ON actividad
FOR EACH ROW
BEGIN
    INSERT INTO bitacora_actividad (operacion, codigo, nombre_anterior, nombre_nuevo, usuario)
    VALUES ('DELETE', OLD.codigo_actividad, OLD.nombre_actividad, NULL, USER());
END$$

DELIMITER ;

-- #####################################################################
-- 3. BITACORA DE ESTABLECIMIENTOS (modulo 4)
-- #####################################################################

-- ---------------------------------------------------------------------
-- 3.1 Tabla bitacora_establecimiento y triggers de establecimiento (modulo 4)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS bitacora_establecimiento (
    id_bitacora        INT          NOT NULL AUTO_INCREMENT,
    operacion          VARCHAR(10)  NOT NULL,
    id_establecimiento INT          NOT NULL,
    clee               VARCHAR(30)  NOT NULL,
    nombre             VARCHAR(200) NOT NULL,
    valor_anterior     VARCHAR(255) DEFAULT NULL,
    valor_nuevo        VARCHAR(255) DEFAULT NULL,
    usuario            VARCHAR(100) NOT NULL,
    fecha              DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id_bitacora)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP TRIGGER IF EXISTS trg_m4_establecimiento_ai;
DROP TRIGGER IF EXISTS trg_m4_establecimiento_au;

DELIMITER $$

CREATE TRIGGER trg_m4_establecimiento_ai
AFTER INSERT ON establecimiento
FOR EACH ROW
BEGIN
    INSERT INTO bitacora_establecimiento
        (operacion, id_establecimiento, clee, nombre, valor_anterior, valor_nuevo, usuario)
    VALUES ('INSERT', NEW.id_establecimiento, NEW.clee, NEW.nombre_establecimiento, NULL,
            LEFT(CONCAT('actividad=', NEW.codigo_actividad, ' | estatus=', NEW.estatus), 255),
            USER());
END$$

-- Registra cambios de nombre, giro y estatus (alta/baja)
CREATE TRIGGER trg_m4_establecimiento_au
AFTER UPDATE ON establecimiento
FOR EACH ROW
BEGIN
    DECLARE v_op VARCHAR(10);
    IF NOT (OLD.estatus <=> NEW.estatus)
       OR NOT (OLD.codigo_actividad <=> NEW.codigo_actividad)
       OR NOT (OLD.nombre_establecimiento <=> NEW.nombre_establecimiento) THEN
        SET v_op = CASE
                       WHEN NEW.estatus = 'BAJA' AND OLD.estatus <> 'BAJA' THEN 'BAJA'
                       WHEN NEW.estatus = 'ALTA' AND OLD.estatus <> 'ALTA' THEN 'REACTIVA'
                       ELSE 'UPDATE'
                   END;
        INSERT INTO bitacora_establecimiento
            (operacion, id_establecimiento, clee, nombre, valor_anterior, valor_nuevo, usuario)
        VALUES (v_op, NEW.id_establecimiento, NEW.clee, NEW.nombre_establecimiento,
                LEFT(CONCAT('nombre=', OLD.nombre_establecimiento, ' | actividad=',
                            OLD.codigo_actividad, ' | estatus=', OLD.estatus), 255),
                LEFT(CONCAT('nombre=', NEW.nombre_establecimiento, ' | actividad=',
                            NEW.codigo_actividad, ' | estatus=', NEW.estatus), 255),
                USER());
    END IF;
END$$

DELIMITER ;
