-- =====================================================
-- TRAZO
-- 19: UNIDAD 5 - TIEMPOS REALES, INDICES REDUNDANTES Y PARAMETROS
-- =====================================================
-- En Optimizacion comparamos COSTOS ESTIMADOS y la mejora salio
-- pequeña (239 -> 216). La razon: al crear las llaves foraneas, MySQL
-- creo automaticamente un indice simple por cada una (fk_issues_proyecto,
-- fk_issues_asignado, fk_comentarios_issue). Nuestro "antes" ya usaba
-- esos indices, no la tabla sin indices del cliente.
-- Aqui se miden TIEMPOS REALES en milisegundos de tres escenarios,
-- sin borrar nada, usando IGNORE INDEX:
--   1. Original del cliente (sin indices)    -> recorre toda la tabla
--   2. Solo indice de la llave foranea       -> nuestro "antes"
--   3. Indice compuesto                      -> nuestro "despues"
-- Requiere haber ejecutado 09 (crea dba_admin).

USE trazo_prod;

-- -----------------------------------------------------
-- 1. Procedimiento de medicion
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS dba_admin.mediciones (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    fecha       DATETIME DEFAULT CURRENT_TIMESTAMP,
    consulta    VARCHAR(60),
    escenario   VARCHAR(60),
    repeticiones INT,
    ms_promedio DECIMAL(10,3)
);

-- Ejecuta la consulta N veces y guarda el promedio en milisegundos
DROP PROCEDURE IF EXISTS dba_admin.sp_medir;
DELIMITER $$
CREATE PROCEDURE dba_admin.sp_medir(IN p_consulta VARCHAR(60), IN p_escenario VARCHAR(60),
                                    IN p_sql TEXT, IN p_veces INT)
BEGIN
    DECLARE i INT DEFAULT 0;
    DECLARE t0 DATETIME(6);
    SET @q = p_sql;
    PREPARE s FROM @q;
    EXECUTE s;                        -- una ejecucion de calentamiento (datos en memoria)
    SET t0 = NOW(6);
    WHILE i < p_veces DO
        EXECUTE s;
        SET i = i + 1;
    END WHILE;
    INSERT INTO dba_admin.mediciones (consulta, escenario, repeticiones, ms_promedio)
    VALUES (p_consulta, p_escenario, p_veces,
            TIMESTAMPDIFF(MICROSECOND, t0, NOW(6)) / 1000 / p_veces);
    DEALLOCATE PREPARE s;
END$$
DELIMITER ;

-- Mide los 3 escenarios de las 3 consultas. El escenario 2 solo se mide
-- si todavia existe el indice simple de la llave foranea.
DROP PROCEDURE IF EXISTS dba_admin.sp_medir_consultas;
DELIMITER $$
CREATE PROCEDURE dba_admin.sp_medir_consultas(IN p_veces INT)
BEGIN
    DECLARE v_fk_proy, v_fk_asig, v_fk_com INT;
    SELECT COUNT(*) INTO v_fk_proy FROM information_schema.STATISTICS
     WHERE table_schema = 'trazo_prod' AND table_name = 'issues' AND index_name = 'fk_issues_proyecto';
    SELECT COUNT(*) INTO v_fk_asig FROM information_schema.STATISTICS
     WHERE table_schema = 'trazo_prod' AND table_name = 'issues' AND index_name = 'fk_issues_asignado';
    SELECT COUNT(*) INTO v_fk_com FROM information_schema.STATISTICS
     WHERE table_schema = 'trazo_prod' AND table_name = 'comentarios' AND index_name = 'fk_comentarios_issue';

    -- Consulta A: issues abiertos del proyecto 321, mas recientes primero
    CALL dba_admin.sp_medir('A. Issues abiertos de un proyecto', '1. Original (sin indices)',
      CONCAT('SELECT COUNT(*), MAX(id_issue) INTO @a, @b FROM (SELECT id_issue, titulo, prioridad, creado FROM trazo_prod.issues IGNORE INDEX (idx_issues_proyecto_estado_fecha',
             IF(v_fk_proy > 0, ', fk_issues_proyecto', ''),
             ') WHERE id_proyecto = 321 AND estado = ''abierto'' ORDER BY creado DESC LIMIT 100000) t'), p_veces);
    IF v_fk_proy > 0 THEN
      CALL dba_admin.sp_medir('A. Issues abiertos de un proyecto', '2. Solo indice de llave foranea',
        'SELECT COUNT(*), MAX(id_issue) INTO @a, @b FROM (SELECT id_issue, titulo, prioridad, creado FROM trazo_prod.issues FORCE INDEX (fk_issues_proyecto) WHERE id_proyecto = 321 AND estado = ''abierto'' ORDER BY creado DESC LIMIT 100000) t', p_veces);
    END IF;
    CALL dba_admin.sp_medir('A. Issues abiertos de un proyecto', '3. Indice compuesto',
      'SELECT COUNT(*), MAX(id_issue) INTO @a, @b FROM (SELECT id_issue, titulo, prioridad, creado FROM trazo_prod.issues FORCE INDEX (idx_issues_proyecto_estado_fecha) WHERE id_proyecto = 321 AND estado = ''abierto'' ORDER BY creado DESC LIMIT 100000) t', p_veces);

    -- Consulta B: comentarios del issue 1500 en orden
    CALL dba_admin.sp_medir('B. Comentarios de un issue', '1. Original (sin indices)',
      CONCAT('SELECT COUNT(*), MAX(creado) INTO @a, @b FROM (SELECT c.id_usuario, c.texto, c.creado FROM trazo_prod.comentarios c IGNORE INDEX (idx_comentarios_issue_fecha',
             IF(v_fk_com > 0, ', fk_comentarios_issue', ''),
             ') WHERE c.id_issue = 1500 ORDER BY c.creado LIMIT 100000) t'), p_veces);
    IF v_fk_com > 0 THEN
      CALL dba_admin.sp_medir('B. Comentarios de un issue', '2. Solo indice de llave foranea',
        'SELECT COUNT(*), MAX(creado) INTO @a, @b FROM (SELECT c.id_usuario, c.texto, c.creado FROM trazo_prod.comentarios c FORCE INDEX (fk_comentarios_issue) WHERE c.id_issue = 1500 ORDER BY c.creado LIMIT 100000) t', p_veces);
    END IF;
    CALL dba_admin.sp_medir('B. Comentarios de un issue', '3. Indice compuesto',
      'SELECT COUNT(*), MAX(creado) INTO @a, @b FROM (SELECT c.id_usuario, c.texto, c.creado FROM trazo_prod.comentarios c FORCE INDEX (idx_comentarios_issue_fecha) WHERE c.id_issue = 1500 ORDER BY c.creado LIMIT 100000) t', p_veces);

    -- Consulta C: pendientes del usuario 18
    CALL dba_admin.sp_medir('C. Issues pendientes de un usuario', '1. Original (sin indices)',
      CONCAT('SELECT COUNT(*), MAX(id_issue) INTO @a, @b FROM (SELECT i.id_issue, i.titulo, i.estado, i.prioridad FROM trazo_prod.issues i IGNORE INDEX (idx_issues_asignado_prioridad_fecha',
             IF(v_fk_asig > 0, ', fk_issues_asignado', ''),
             ') WHERE i.id_asignado = 18 AND i.estado <> ''cerrado'' ORDER BY i.prioridad, i.creado LIMIT 100000) t'), p_veces);
    IF v_fk_asig > 0 THEN
      CALL dba_admin.sp_medir('C. Issues pendientes de un usuario', '2. Solo indice de llave foranea',
        'SELECT COUNT(*), MAX(id_issue) INTO @a, @b FROM (SELECT i.id_issue, i.titulo, i.estado, i.prioridad FROM trazo_prod.issues i FORCE INDEX (fk_issues_asignado) WHERE i.id_asignado = 18 AND i.estado <> ''cerrado'' ORDER BY i.prioridad, i.creado LIMIT 100000) t', p_veces);
    END IF;
    CALL dba_admin.sp_medir('C. Issues pendientes de un usuario', '3. Indice compuesto',
      'SELECT COUNT(*), MAX(id_issue) INTO @a, @b FROM (SELECT i.id_issue, i.titulo, i.estado, i.prioridad FROM trazo_prod.issues i FORCE INDEX (idx_issues_asignado_prioridad_fecha) WHERE i.id_asignado = 18 AND i.estado <> ''cerrado'' ORDER BY i.prioridad, i.creado LIMIT 100000) t', p_veces);

    -- Tabla comparativa (ultima medicion de cada escenario; el escenario 2
    -- conserva la medicion previa a borrar los indices redundantes)
    SELECT o.consulta,
           o.ms_promedio AS original_sin_indices_ms,
           f.ms_promedio AS solo_llave_foranea_ms,
           c.ms_promedio AS indice_compuesto_ms,
           CONCAT(ROUND(o.ms_promedio / NULLIF(c.ms_promedio, 0)), ' veces mas rapida') AS mejora_total
    FROM dba_admin.mediciones o
    LEFT JOIN dba_admin.mediciones f
           ON f.id = (SELECT MAX(id) FROM dba_admin.mediciones
                      WHERE consulta = o.consulta AND escenario LIKE '2.%')
    JOIN dba_admin.mediciones c
           ON c.id = (SELECT MAX(id) FROM dba_admin.mediciones
                      WHERE consulta = o.consulta AND escenario LIKE '3.%')
    WHERE o.id = (SELECT MAX(id) FROM dba_admin.mediciones
                  WHERE consulta = o.consulta AND escenario LIKE '1.%')
    ORDER BY o.consulta;
END$$
DELIMITER ;

-- -----------------------------------------------------
-- 2. Medicion (30 repeticiones de cada escenario, ~10 segundos)
-- -----------------------------------------------------
CALL dba_admin.sp_medir_consultas(30);

-- Planes de ejecucion del escenario final (deben usar el indice compuesto)
EXPLAIN SELECT id_issue, titulo, prioridad, creado FROM issues
WHERE id_proyecto = 321 AND estado = 'abierto' ORDER BY creado DESC;
EXPLAIN SELECT c.id_usuario, c.texto, c.creado FROM comentarios c
WHERE c.id_issue = 1500 ORDER BY c.creado;
EXPLAIN SELECT i.id_issue, i.titulo, i.estado, i.prioridad FROM issues i
WHERE i.id_asignado = 18 AND i.estado <> 'cerrado' ORDER BY i.prioridad, i.creado;

-- -----------------------------------------------------
-- 3. Indices redundantes
-- -----------------------------------------------------
-- Cada indice simple de llave foranea queda cubierto por el compuesto
-- que empieza con la misma columna. Tener los dos solo gasta espacio y
-- hace mas lentos los INSERT/UPDATE. MySQL permite borrar el simple
-- porque la llave foranea pasa a usar el compuesto (la FK no se pierde).
SELECT table_name, index_name, GROUP_CONCAT(column_name ORDER BY seq_in_index) AS columnas
FROM information_schema.STATISTICS
WHERE table_schema = 'trazo_prod'
  AND index_name IN ('fk_issues_proyecto', 'idx_issues_proyecto_estado_fecha',
                     'fk_issues_asignado', 'idx_issues_asignado_prioridad_fecha',
                     'fk_comentarios_issue', 'idx_comentarios_issue_fecha')
GROUP BY table_name, index_name ORDER BY table_name, columnas;

CALL dba_admin.sp_aplicar('issues: quitar indice redundante fk_issues_proyecto',
  "SELECT COUNT(*) > 0 FROM information_schema.STATISTICS WHERE table_schema='trazo_prod' AND table_name='issues' AND index_name='fk_issues_proyecto'",
  "ALTER TABLE trazo_prod.issues DROP INDEX fk_issues_proyecto");
CALL dba_admin.sp_aplicar('issues: quitar indice redundante fk_issues_asignado',
  "SELECT COUNT(*) > 0 FROM information_schema.STATISTICS WHERE table_schema='trazo_prod' AND table_name='issues' AND index_name='fk_issues_asignado'",
  "ALTER TABLE trazo_prod.issues DROP INDEX fk_issues_asignado");
CALL dba_admin.sp_aplicar('comentarios: quitar indice redundante fk_comentarios_issue',
  "SELECT COUNT(*) > 0 FROM information_schema.STATISTICS WHERE table_schema='trazo_prod' AND table_name='comentarios' AND index_name='fk_comentarios_issue'",
  "ALTER TABLE trazo_prod.comentarios DROP INDEX fk_comentarios_issue");

-- Las 9 llaves foraneas siguen existiendo
SELECT COUNT(*) AS llaves_foraneas FROM information_schema.REFERENTIAL_CONSTRAINTS
WHERE constraint_schema = 'trazo_prod';

-- -----------------------------------------------------
-- 4. Parametros del servidor
-- -----------------------------------------------------
-- ANTES
SELECT 'antes' AS momento,
       @@innodb_buffer_pool_size / 1048576 AS buffer_pool_mb,
       @@max_connections                  AS max_connections,
       @@innodb_flush_log_at_trx_commit   AS flush_log_at_trx_commit,
       @@global.slow_query_log            AS slow_query_log,
       @@global.long_query_time           AS long_query_time;

-- Se mantienen (justificado en Optimizacion, seccion 19 del informe):
--  * innodb_buffer_pool_size = 128 MB: tasa de aciertos de 99.98 %.
--    Revisar si la base pasa de ~250 MB (proyeccion de 10 a un año).
--  * max_connections = 151: el maximo usado fue 5.
--  * innodb_flush_log_at_trx_commit = 1: maxima durabilidad; despues
--    del incidente no se debe sacrificar ni una transaccion.
-- Se activa (unico cambio):
--  * slow_query_log = ON con long_query_time = 1 s. El contador de
--    consultas lentas no dice CUALES fueron; el registro si, y es la
--    forma de detectar consultas como las tres criticas antes de que
--    se quejen los clientes. Costo minimo: solo escribe las lentas.
SET PERSIST slow_query_log  = ON;
SET PERSIST long_query_time = 1;

-- DESPUES
SELECT 'despues' AS momento,
       @@innodb_buffer_pool_size / 1048576 AS buffer_pool_mb,
       @@max_connections                  AS max_connections,
       @@innodb_flush_log_at_trx_commit   AS flush_log_at_trx_commit,
       @@global.slow_query_log            AS slow_query_log,
       @@global.long_query_time           AS long_query_time,
       @@slow_query_log_file              AS archivo_del_registro;
