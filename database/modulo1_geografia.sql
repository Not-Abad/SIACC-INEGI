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
