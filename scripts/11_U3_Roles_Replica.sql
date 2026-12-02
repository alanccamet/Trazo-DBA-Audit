-- =====================================================
-- TRAZO
-- 11: UNIDAD 3 - ROLES, CUENTAS Y REPLICA
-- =====================================================
-- Pasa de permisos sueltos por cuenta a ROLES por funcion
-- (aplicacion, soporte, analitica, replicacion, DBA), repara la
-- sincronizacion de la replica y la deja en solo lectura.
-- Se puede ejecutar varias veces: CREATE ... IF NOT EXISTS,
-- GRANT repetido no falla y los REVOKE no dan error si ya se quitaron.

CREATE DATABASE IF NOT EXISTS dba_admin;

-- -----------------------------------------------------
-- 1. Roles con privilegio minimo
-- -----------------------------------------------------
CREATE ROLE IF NOT EXISTS 'rol_app', 'rol_soporte', 'rol_analitica', 'rol_replicacion', 'rol_dba';

-- Aplicacion: solo datos de produccion. Sin DROP no puede hacer
-- TRUNCATE (TRUNCATE requiere el privilegio DROP).
GRANT SELECT, INSERT, UPDATE, DELETE ON trazo_prod.* TO 'rol_app';

-- Soporte: consulta todo y solo puede reasignar o cambiar estado/prioridad
GRANT SELECT ON trazo_prod.* TO 'rol_soporte';
GRANT UPDATE (estado, id_asignado, prioridad) ON trazo_prod.issues TO 'rol_soporte';

-- Analitica: solo lectura (reportes)
GRANT SELECT ON trazo_prod.* TO 'rol_analitica';

-- Replicacion: privilegios de replicacion nativa (para la propuesta de
-- servidor secundario) y, mientras siga la copia nocturna, lectura de
-- produccion y escritura solo en la replica.
GRANT REPLICATION SLAVE, REPLICATION CLIENT ON *.* TO 'rol_replicacion';
GRANT SELECT ON trazo_prod.* TO 'rol_replicacion';
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, DROP, ALTER ON trazo_replica.* TO 'rol_replicacion';

-- DBA: administracion completa, solo para personas
GRANT ALL PRIVILEGES ON *.* TO 'rol_dba' WITH GRANT OPTION;

-- Procedimiento auxiliar: quita un permiso directo sin fallar si ya no
-- existe (equivale a REVOKE IF EXISTS, que solo existe desde MySQL 8.0.30)
DROP PROCEDURE IF EXISTS dba_admin.sp_quitar_permiso;
DELIMITER $$
CREATE PROCEDURE dba_admin.sp_quitar_permiso(IN p_sql TEXT)
BEGIN
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION BEGIN END;
    SET @q = p_sql;
    PREPARE s FROM @q; EXECUTE s; DEALLOCATE PREPARE s;
END$$
DELIMITER ;

-- -----------------------------------------------------
-- 2. Cuenta de la aplicacion: del permiso directo al rol
-- -----------------------------------------------------
-- En Remediacion_Seguridad.sql le dimos los permisos directamente.
-- Ahora los recibe a traves del rol, que es mas facil de auditar.
CALL dba_admin.sp_quitar_permiso("REVOKE SELECT, INSERT, UPDATE, DELETE ON trazo_prod.* FROM 'trazo'@'localhost'");
GRANT 'rol_app' TO 'trazo'@'localhost';
SET DEFAULT ROLE 'rol_app' TO 'trazo'@'localhost';
-- La contraseña original era igual al usuario ('trazo'):
ALTER USER 'trazo'@'localhost' IDENTIFIED BY '<CAMBIAR_PASSWORD>';

-- -----------------------------------------------------
-- 3. Cuenta de replicacion: del permiso directo al rol
-- -----------------------------------------------------
CALL dba_admin.sp_quitar_permiso("REVOKE SELECT ON trazo_prod.* FROM 'replicador'@'localhost'");
CALL dba_admin.sp_quitar_permiso("REVOKE SELECT, INSERT, UPDATE, DELETE ON trazo_replica.* FROM 'replicador'@'localhost'");
GRANT 'rol_replicacion' TO 'replicador'@'localhost';
SET DEFAULT ROLE 'rol_replicacion' TO 'replicador'@'localhost';
ALTER USER 'replicador'@'localhost' IDENTIFIED BY '<CAMBIAR_PASSWORD>';

-- -----------------------------------------------------
-- 4. Cuentas nominales por funcion
-- -----------------------------------------------------
CREATE USER IF NOT EXISTS 'soporte_trazo'@'localhost'   IDENTIFIED BY '<CAMBIAR_PASSWORD>';
CREATE USER IF NOT EXISTS 'analitica_trazo'@'localhost' IDENTIFIED BY '<CAMBIAR_PASSWORD>';
CREATE USER IF NOT EXISTS 'dba_trazo'@'localhost'       IDENTIFIED BY '<CAMBIAR_PASSWORD>'
    PASSWORD EXPIRE INTERVAL 90 DAY;
GRANT 'rol_soporte'   TO 'soporte_trazo'@'localhost';
GRANT 'rol_analitica' TO 'analitica_trazo'@'localhost';
GRANT 'rol_dba'       TO 'dba_trazo'@'localhost';
SET DEFAULT ROLE 'rol_soporte'   TO 'soporte_trazo'@'localhost';
SET DEFAULT ROLE 'rol_analitica' TO 'analitica_trazo'@'localhost';
SET DEFAULT ROLE 'rol_dba'       TO 'dba_trazo'@'localhost';

-- -----------------------------------------------------
-- 5. Reparar la sincronizacion de la replica
-- -----------------------------------------------------
-- SHOW REPLICA STATUS confirmo que no hay replicacion nativa: la
-- "replica" era una copia nocturna. Este procedimiento la reemplaza:
-- copia TODAS las tablas (antes solo 4) con sus llaves e indices,
-- quita y vuelve a poner el modo solo lectura y registra el resultado
-- REAL en bitacora_replica (si algo falla, registra el error).
DROP PROCEDURE IF EXISTS dba_admin.sp_sincronizar_replica;
DELIMITER $$
CREATE PROCEDURE dba_admin.sp_sincronizar_replica()
BEGIN
    DECLARE v_fin   INT DEFAULT 0;
    DECLARE v_tabla VARCHAR(64);
    DECLARE v_filas INT DEFAULT 0;
    DECLARE c_tablas CURSOR FOR
        SELECT table_name FROM information_schema.TABLES
        WHERE table_schema = 'trazo_prod' AND table_type = 'BASE TABLE'
          AND table_name NOT LIKE '%respaldo_duplicados'
          AND table_name <> 'issue_etiquetas_original';
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_fin = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 @msg_error = MESSAGE_TEXT;
        ALTER SCHEMA trazo_replica READ ONLY = 1;
        INSERT INTO trazo_prod.bitacora_replica (fecha, filas_copiadas, resultado)
        VALUES (NOW(), 0, LEFT(CONCAT('ERROR: ', @msg_error), 100));
        SELECT CONCAT('ERROR: ', @msg_error) AS resultado;
    END;

    ALTER SCHEMA trazo_replica READ ONLY = 0;

    OPEN c_tablas;
    copiar: LOOP
        FETCH c_tablas INTO v_tabla;
        IF v_fin = 1 THEN LEAVE copiar; END IF;

        SET @q = CONCAT('DROP TABLE IF EXISTS trazo_replica.`', v_tabla, '_nueva`');
        PREPARE s FROM @q; EXECUTE s; DEALLOCATE PREPARE s;
        SET @q = CONCAT('CREATE TABLE trazo_replica.`', v_tabla, '_nueva` LIKE trazo_prod.`', v_tabla, '`');
        PREPARE s FROM @q; EXECUTE s; DEALLOCATE PREPARE s;
        SET @q = CONCAT('INSERT INTO trazo_replica.`', v_tabla, '_nueva` SELECT * FROM trazo_prod.`', v_tabla, '`');
        PREPARE s FROM @q; EXECUTE s;
        SET v_filas = v_filas + ROW_COUNT();
        DEALLOCATE PREPARE s;
        SET @q = CONCAT('DROP TABLE IF EXISTS trazo_replica.`', v_tabla, '`');
        PREPARE s FROM @q; EXECUTE s; DEALLOCATE PREPARE s;
        SET @q = CONCAT('RENAME TABLE trazo_replica.`', v_tabla, '_nueva` TO trazo_replica.`', v_tabla, '`');
        PREPARE s FROM @q; EXECUTE s; DEALLOCATE PREPARE s;
    END LOOP;
    CLOSE c_tablas;

    ALTER SCHEMA trazo_replica READ ONLY = 1;

    INSERT INTO trazo_prod.bitacora_replica (fecha, filas_copiadas, resultado)
    VALUES (NOW(), v_filas, 'OK');
    SELECT CONCAT('OK: ', v_filas, ' filas copiadas a trazo_replica') AS resultado;
END$$
DELIMITER ;

GRANT EXECUTE ON PROCEDURE dba_admin.sp_sincronizar_replica TO 'rol_replicacion';

-- Programarla cada noche a las 00:30, como el proceso original.
-- La primera llamada deja trazo_replica en READ ONLY = 1: desde ese
-- momento un TRUNCATE ahi falla, aunque lo ejecute root.
SET GLOBAL event_scheduler = ON;
DROP EVENT IF EXISTS dba_admin.ev_sincronizar_replica;
CREATE EVENT dba_admin.ev_sincronizar_replica
    ON SCHEDULE EVERY 1 DAY STARTS (CURRENT_DATE + INTERVAL 1 DAY + INTERVAL 30 MINUTE)
    DO CALL dba_admin.sp_sincronizar_replica();

-- Primera sincronización ahora (tarda unos segundos)
CALL dba_admin.sp_sincronizar_replica();
SELECT * FROM trazo_prod.bitacora_replica ORDER BY id DESC LIMIT 3;


-- -----------------------------------------------------
-- 6. Resultado
-- -----------------------------------------------------
SHOW GRANTS FOR 'trazo'@'localhost';
SHOW GRANTS FOR 'trazo'@'localhost' USING 'rol_app';
SHOW GRANTS FOR 'replicador'@'localhost' USING 'rol_replicacion';
SHOW GRANTS FOR 'soporte_trazo'@'localhost' USING 'rol_soporte';
SHOW GRANTS FOR 'analitica_trazo'@'localhost' USING 'rol_analitica';
SELECT from_user AS rol, to_user AS cuenta FROM mysql.role_edges ORDER BY to_user;
SELECT schema_name, options FROM information_schema.SCHEMATA_EXTENSIONS
WHERE schema_name LIKE 'trazo%';
