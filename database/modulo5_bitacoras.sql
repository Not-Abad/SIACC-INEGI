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
