-- =====================================================
-- TRAZO
-- 10: UNIDAD 2 - ESPACIO, CRECIMIENTO Y DISPONIBILIDAD
-- =====================================================
-- Solo lectura: mide el espacio actual, proyecta un año de
-- crecimiento y detecta tablas candidatas a fragmentacion.

-- Estadisticas al dia antes de medir
ANALYZE TABLE trazo_prod.issues, trazo_prod.comentarios, trazo_prod.issue_etiquetas,
              trazo_prod.usuarios, trazo_prod.proyectos;

-- -----------------------------------------------------
-- 1. Espacio real por tabla (datos, indices y espacio libre)
-- -----------------------------------------------------
SELECT table_schema AS base, table_name AS tabla,
       table_rows   AS filas_aprox,
       ROUND(data_length  / 1048576, 2) AS datos_mb,
       ROUND(index_length / 1048576, 2) AS indices_mb,
       ROUND((data_length + index_length) / 1048576, 2) AS total_mb,
       ROUND(data_free    / 1048576, 2) AS libre_sin_usar_mb
FROM information_schema.TABLES
WHERE table_schema IN ('trazo_prod', 'trazo_replica') AND table_type = 'BASE TABLE'
ORDER BY data_length + index_length DESC;

-- Total por base
SELECT table_schema AS base,
       ROUND(SUM(data_length + index_length) / 1048576, 1) AS total_mb
FROM information_schema.TABLES
WHERE table_schema IN ('trazo_prod', 'trazo_replica', 'dba_admin')
GROUP BY table_schema;

-- -----------------------------------------------------
-- 2. Ritmo de crecimiento (12 meses completos: oct-2025 a sep-2026)
-- -----------------------------------------------------
SELECT 'issues' AS tabla,
       COUNT(*) AS filas_12_meses,
       ROUND(COUNT(*) / 12) AS filas_por_mes
FROM trazo_prod.issues
WHERE creado >= '2025-10-01' AND creado < '2026-10-01'
UNION ALL
SELECT 'comentarios', COUNT(*), ROUND(COUNT(*) / 12)
FROM trazo_prod.comentarios
WHERE creado >= '2025-10-01' AND creado < '2026-10-01';

-- -----------------------------------------------------
-- 3. Proyeccion a un año
-- -----------------------------------------------------
-- tamaño proyectado = tamaño actual + (filas nuevas en un año x bytes por fila)
-- bytes por fila = (datos + indices) / filas reales
WITH actual AS (
    SELECT 'issues' AS tabla, (SELECT COUNT(*) FROM trazo_prod.issues) AS filas,
           (SELECT data_length + index_length FROM information_schema.TABLES
            WHERE table_schema = 'trazo_prod' AND table_name = 'issues') AS bytes,
           (SELECT COUNT(*) FROM trazo_prod.issues
            WHERE creado >= '2025-10-01' AND creado < '2026-10-01') AS nuevas_por_anio
    UNION ALL
    SELECT 'comentarios', (SELECT COUNT(*) FROM trazo_prod.comentarios),
           (SELECT data_length + index_length FROM information_schema.TABLES
            WHERE table_schema = 'trazo_prod' AND table_name = 'comentarios'),
           (SELECT COUNT(*) FROM trazo_prod.comentarios
            WHERE creado >= '2025-10-01' AND creado < '2026-10-01')
    UNION ALL
    SELECT 'issue_etiquetas', (SELECT COUNT(*) FROM trazo_prod.issue_etiquetas),
           (SELECT data_length + index_length FROM information_schema.TABLES
            WHERE table_schema = 'trazo_prod' AND table_name = 'issue_etiquetas'),
           -- crece igual que issues (1 etiqueta por issue en promedio)
           (SELECT COUNT(*) FROM trazo_prod.issues
            WHERE creado >= '2025-10-01' AND creado < '2026-10-01')
)
SELECT tabla,
       filas AS filas_hoy,
       ROUND(bytes / filas) AS bytes_por_fila,
       ROUND(bytes / 1048576, 1) AS mb_hoy,
       nuevas_por_anio AS filas_nuevas_en_un_anio,
       ROUND((bytes + nuevas_por_anio * bytes / filas) / 1048576, 1) AS mb_en_un_anio,
       CONCAT('+', ROUND(100 * nuevas_por_anio / filas), ' %') AS crecimiento
FROM actual;

-- -----------------------------------------------------
-- 4. Candidatas a fragmentacion (particionado)
-- -----------------------------------------------------
-- Criterios: tabla grande, crece cada mes y se consulta casi siempre
-- por fecha reciente. Las bitacoras y catalogos no lo necesitan.
SELECT t.table_name AS tabla,
       ROUND((t.data_length + t.index_length) / 1048576, 1) AS total_mb,
       t.table_rows AS filas_aprox,
       (SELECT COUNT(*) FROM information_schema.REFERENTIAL_CONSTRAINTS r
        WHERE r.constraint_schema = 'trazo_prod'
          AND (r.table_name = t.table_name OR r.referenced_table_name = t.table_name)) AS llaves_foraneas_relacionadas,
       CASE
         WHEN t.table_name IN ('comentarios', 'issues') THEN 'CANDIDATA: grande, crece cada mes, se consulta por fecha'
         ELSE 'No necesaria'
       END AS evaluacion
FROM information_schema.TABLES t
WHERE t.table_schema = 'trazo_prod' AND t.table_type = 'BASE TABLE'
ORDER BY t.data_length + t.index_length DESC;

-- IMPORTANTE: en MySQL, una tabla InnoDB particionada NO puede tener
-- llaves foraneas (ni ser referenciada por ellas). Por eso la propuesta
-- es un ARCHIVO HISTORICO (mover issues cerrados con mas de 2 años a
-- tablas *_historico) en lugar de particionar, para no perder las
-- 9 llaves foraneas que acabamos de crear.

-- -----------------------------------------------------
-- 5. Disponibilidad actual (para calcular RTO y RPO)
-- -----------------------------------------------------
SELECT @@hostname AS servidor,
       @@port     AS puerto,
       (SELECT GROUP_CONCAT(schema_name) FROM information_schema.SCHEMATA
        WHERE schema_name LIKE 'trazo%') AS bases_en_el_mismo_servidor,
       @@log_bin AS binlog_activo,
       ROUND(@@binlog_expire_logs_seconds / 86400) AS binlog_retencion_dias,
       (SELECT MAX(fecha) FROM trazo_prod.bitacora_respaldos
        WHERE metodo = 'mysqldump' AND tamano_mb > 0) AS ultimo_respaldo_real_del_cliente,
       (SELECT MAX(fecha) FROM trazo_prod.bitacora_replica
        WHERE resultado = 'OK') AS ultima_sincronizacion_ok;
