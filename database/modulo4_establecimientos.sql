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
