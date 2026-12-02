-- =====================================================
-- TRAZO - 07: INDICES Y PERMISOS DEL REPLICADOR
-- =====================================================
-- Completa dos cambios que en la primera parte del proyecto se
-- hicieron a mano en Workbench y no quedaron en un script:
--  * los permisos del usuario replicador (seccion 15 del informe)
--  * los 3 indices compuestos de Optimizacion (seccion 18)
-- Se puede ejecutar varias veces.

-- 1. Permisos del replicador
GRANT SELECT ON trazo_prod.* TO 'replicador'@'localhost';
GRANT SELECT, INSERT, UPDATE, DELETE ON trazo_replica.* TO 'replicador'@'localhost';

-- 2. Los 3 indices compuestos de las consultas criticas (solo si no existen)
DROP PROCEDURE IF EXISTS mysql.tmp_crear_indice;
DELIMITER $$
CREATE PROCEDURE mysql.tmp_crear_indice(IN p_tabla VARCHAR(64), IN p_indice VARCHAR(64), IN p_columnas VARCHAR(200))
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.STATISTICS
                   WHERE table_schema = 'trazo_prod' AND table_name = p_tabla AND index_name = p_indice) THEN
        SET @q = CONCAT('CREATE INDEX ', p_indice, ' ON trazo_prod.', p_tabla, ' (', p_columnas, ')');
        PREPARE s FROM @q; EXECUTE s; DEALLOCATE PREPARE s;
        SELECT p_indice AS indice, 'CREADO' AS resultado;
    ELSE
        SELECT p_indice AS indice, 'YA EXISTIA' AS resultado;
    END IF;
END$$
DELIMITER ;
CALL mysql.tmp_crear_indice('issues', 'idx_issues_proyecto_estado_fecha', 'id_proyecto, estado, creado');
CALL mysql.tmp_crear_indice('comentarios', 'idx_comentarios_issue_fecha', 'id_issue, creado');
CALL mysql.tmp_crear_indice('issues', 'idx_issues_asignado_prioridad_fecha', 'id_asignado, prioridad, creado');
DROP PROCEDURE mysql.tmp_crear_indice;

-- 3. Comprobacion
SHOW GRANTS FOR 'replicador'@'localhost';
SELECT table_name, index_name, GROUP_CONCAT(column_name ORDER BY seq_in_index) AS columnas
FROM information_schema.STATISTICS
WHERE table_schema = 'trazo_prod' AND index_name LIKE 'idx%'
GROUP BY table_name, index_name;
