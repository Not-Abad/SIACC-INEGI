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
