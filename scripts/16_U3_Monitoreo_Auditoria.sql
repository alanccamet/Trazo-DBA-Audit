-- =====================================================
-- TRAZO
-- 16: UNIDAD 3 - MONITOREO AUTOMATICO Y AUDITORIA
-- =====================================================
-- En Diagnostico_Seguridad.sql hicimos consultas con CASE que
-- clasifican ALERTA / CORRECTO, pero habia que ejecutarlas a mano.
-- Aqui se vuelven automaticas: un evento revisa cada hora y guarda
-- alertas en una tabla. Ademas se agrega auditoria de borrados,
-- que quedo pendiente al revisar general_log y log_bin.
-- Se puede ejecutar varias veces.

-- ================================================================ MONITOREO
CREATE DATABASE IF NOT EXISTS dba_admin;

CREATE TABLE IF NOT EXISTS dba_admin.alertas (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    fecha       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    componente  VARCHAR(30)  NOT NULL,     -- respaldos | replica
    severidad   VARCHAR(10)  NOT NULL,     -- CRITICA | ALTA
    mensaje     VARCHAR(255) NOT NULL,
    atendida    TINYINT(1)   NOT NULL DEFAULT 0
);

-- Vista de salud: el tablero que el DBA revisa cada mañana
CREATE OR REPLACE VIEW dba_admin.v_salud AS
SELECT 'Respaldos' AS componente,
       (SELECT MAX(fecha) FROM trazo_prod.bitacora_respaldos
         WHERE metodo = 'mysqldump' AND resultado = 'OK' AND tamano_mb > 0)          AS ultimo_ok,
       TIMESTAMPDIFF(HOUR,
         (SELECT MAX(fecha) FROM trazo_prod.bitacora_respaldos
           WHERE metodo = 'mysqldump' AND resultado = 'OK' AND tamano_mb > 0), NOW()) AS horas_sin_ok,
       (SELECT resultado FROM trazo_prod.bitacora_respaldos
         WHERE metodo = 'mysqldump' ORDER BY fecha DESC, id DESC LIMIT 1)            AS ultimo_resultado
UNION ALL
SELECT 'Sincronización de réplica',
       (SELECT MAX(fecha) FROM trazo_prod.bitacora_replica WHERE resultado = 'OK'),
       TIMESTAMPDIFF(HOUR,
         (SELECT MAX(fecha) FROM trazo_prod.bitacora_replica WHERE resultado = 'OK'), NOW()),
       (SELECT resultado FROM trazo_prod.bitacora_replica ORDER BY fecha DESC, id DESC LIMIT 1);

-- Procedimiento de revisión: genera una alerta por cada problema encontrado
DROP PROCEDURE IF EXISTS dba_admin.sp_revisar_salud;
DELIMITER $$
CREATE PROCEDURE dba_admin.sp_revisar_salud()
BEGIN
    DECLARE v_horas_respaldo INT;
    DECLARE v_falsos_ok      INT;
    DECLARE v_horas_replica  INT;
    DECLARE v_ultimo_replica VARCHAR(100);
    DECLARE v_dif_comentarios INT;

    -- 1. ¿Hay un respaldo OK y con datos en las últimas 26 horas?
    SELECT TIMESTAMPDIFF(HOUR, MAX(fecha), NOW()) INTO v_horas_respaldo
    FROM trazo_prod.bitacora_respaldos
    WHERE metodo = 'mysqldump' AND resultado = 'OK' AND tamano_mb > 0;

    IF v_horas_respaldo IS NULL OR v_horas_respaldo > 26 THEN
        INSERT INTO dba_admin.alertas (componente, severidad, mensaje)
        VALUES ('respaldos', 'CRITICA',
                CONCAT('No hay respaldo válido desde hace ', IFNULL(v_horas_respaldo, '?'), ' horas'));
    END IF;

    -- 2. ¿Algún respaldo de los últimos 7 días dice OK pero pesa 0? (el fallo de Trazo)
    SELECT COUNT(*) INTO v_falsos_ok
    FROM trazo_prod.bitacora_respaldos
    WHERE metodo = 'mysqldump' AND resultado = 'OK' AND tamano_mb = 0
      AND fecha >= NOW() - INTERVAL 7 DAY;

    IF v_falsos_ok > 0 THEN
        INSERT INTO dba_admin.alertas (componente, severidad, mensaje)
        VALUES ('respaldos', 'CRITICA',
                CONCAT(v_falsos_ok, ' respaldo(s) marcados OK con 0 MB en los últimos 7 días'));
    END IF;

    -- 3. ¿La réplica sincronizó bien en las últimas 26 horas?
    SELECT TIMESTAMPDIFF(HOUR, MAX(fecha), NOW()) INTO v_horas_replica
    FROM trazo_prod.bitacora_replica WHERE resultado = 'OK';

    SELECT resultado INTO v_ultimo_replica
    FROM trazo_prod.bitacora_replica ORDER BY fecha DESC, id DESC LIMIT 1;

    IF v_horas_replica IS NULL OR v_horas_replica > 26 THEN
        INSERT INTO dba_admin.alertas (componente, severidad, mensaje)
        VALUES ('replica', 'CRITICA',
                CONCAT('Réplica sin sincronizar desde hace ', IFNULL(v_horas_replica, '?'),
                       ' horas. Último resultado: ', IFNULL(v_ultimo_replica, 'sin registros')));
    END IF;

    -- 4. ¿Cuántos comentarios tiene producción que la réplica no tiene?
    SELECT (SELECT COUNT(*) FROM trazo_prod.comentarios)
         - (SELECT COUNT(*) FROM trazo_replica.comentarios) INTO v_dif_comentarios;

    IF v_dif_comentarios > 5000 THEN
        INSERT INTO dba_admin.alertas (componente, severidad, mensaje)
        VALUES ('replica', 'ALTA',
                CONCAT('La réplica tiene ', v_dif_comentarios, ' comentarios menos que producción'));
    END IF;

    SELECT * FROM dba_admin.alertas WHERE atendida = 0 ORDER BY id DESC;
END$$
DELIMITER ;

-- Revisión automática cada hora
SET GLOBAL event_scheduler = ON;
DROP EVENT IF EXISTS dba_admin.ev_revisar_salud;
CREATE EVENT dba_admin.ev_revisar_salud
    ON SCHEDULE EVERY 1 HOUR STARTS NOW() + INTERVAL 1 HOUR
    DO CALL dba_admin.sp_revisar_salud();

-- Tablero de salud actual
SELECT * FROM dba_admin.v_salud;

-- Prueba del monitoreo: se simula el fallo de Trazo (un respaldo "OK" de 0 MB,
-- escrito igual que lo hacía el procedimiento viejo) y se revisa la salud.
-- Debe aparecer una alerta CRITICA de respaldos.
INSERT INTO trazo_prod.bitacora_respaldos (fecha, metodo, tipo, destino, tamano_mb, resultado, detalle)
VALUES (NOW(), 'mysqldump', 'completo', 'SIMULACION.sql.gz', 0, 'OK', 'SIMULACION del fallo para probar el monitoreo');
SET @id_simulacion = LAST_INSERT_ID();

CALL dba_admin.sp_revisar_salud();

-- Limpieza de la simulación (la alerta queda registrada como atendida)
DELETE FROM trazo_prod.bitacora_respaldos WHERE id = @id_simulacion;
UPDATE dba_admin.alertas SET atendida = 1 WHERE atendida = 0 AND id > 0;

-- Simulación histórica: si este monitoreo hubiera existido, ¿cuándo habría alertado?
SELECT 'Respaldos vacíos marcados OK' AS fallo,
       MIN(fecha) AS primer_fallo,
       MIN(fecha) + INTERVAL 1 HOUR AS alerta_habria_salido,
       DATEDIFF('2026-10-23', MIN(fecha)) AS dias_de_ventaja_antes_del_incidente
FROM trazo_prod.bitacora_respaldos
WHERE metodo = 'mysqldump' AND tamano_mb = 0 AND resultado = 'OK'
UNION ALL
SELECT 'Réplica sin sincronizar',
       MIN(fecha), MIN(fecha) + INTERVAL 26 HOUR,
       DATEDIFF('2026-10-23', MIN(fecha))
FROM trazo_prod.bitacora_replica WHERE resultado LIKE 'ERROR%';

-- ================================================================ AUDITORÍA
CREATE TABLE IF NOT EXISTS dba_admin.auditoria_borrados (
    id          BIGINT AUTO_INCREMENT PRIMARY KEY,
    fecha       DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    usuario     VARCHAR(100) NOT NULL,     -- cuenta que ejecutó el borrado
    tabla       VARCHAR(64)  NOT NULL,
    id_registro INT          NOT NULL,
    datos       JSON         NOT NULL      -- copia completa de la fila borrada
);

USE trazo_prod;
DROP TRIGGER IF EXISTS trg_auditar_borrado_comentarios;
DROP TRIGGER IF EXISTS trg_auditar_borrado_issues;
DELIMITER $$
CREATE TRIGGER trg_auditar_borrado_comentarios
AFTER DELETE ON comentarios FOR EACH ROW
BEGIN
    INSERT INTO dba_admin.auditoria_borrados (usuario, tabla, id_registro, datos)
    VALUES (USER(), 'comentarios', OLD.id_comentario,
            JSON_OBJECT('id_comentario', OLD.id_comentario, 'id_issue', OLD.id_issue,
                        'id_usuario', OLD.id_usuario, 'texto', OLD.texto, 'creado', OLD.creado));
END$$

CREATE TRIGGER trg_auditar_borrado_issues
AFTER DELETE ON issues FOR EACH ROW
BEGIN
    INSERT INTO dba_admin.auditoria_borrados (usuario, tabla, id_registro, datos)
    VALUES (USER(), 'issues', OLD.id_issue,
            JSON_OBJECT('id_issue', OLD.id_issue, 'id_proyecto', OLD.id_proyecto,
                        'titulo', OLD.titulo, 'estado', OLD.estado, 'creado', OLD.creado));
END$$
DELIMITER ;

-- Prueba de auditoría: se crea un comentario de prueba, se borra y se revisa el registro
INSERT INTO comentarios (id_issue, id_usuario, texto, creado)
VALUES (1500, 18, 'Comentario de PRUEBA de auditoría', NOW());
SET @id_prueba = LAST_INSERT_ID();
DELETE FROM comentarios WHERE id_comentario = @id_prueba;

SELECT * FROM dba_admin.auditoria_borrados ORDER BY id DESC LIMIT 5;

-- Nota: TRUNCATE no dispara triggers. Por eso:
--  * las cuentas que no son DBA ya no tienen DROP (05_seguridad.sql) y no pueden hacer TRUNCATE;
--  * issues, usuarios, proyectos, organizaciones y etiquetas no se pueden truncar
--    porque tienen llaves foráneas que las referencian (04_esquema.sql);
--  * el binlog (activo por omisión en MySQL 8) registra cada TRUNCATE con fecha y hora.
SHOW BINARY LOGS;
