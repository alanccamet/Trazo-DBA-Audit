-- =====================================================
-- TRAZO
-- 20: VERIFICACION FINAL (ESTADO "DESPUES")
-- =====================================================
-- Una sola tabla con cada hallazgo, lo esperado, lo obtenido y
-- PASA / FALLA. Todas las filas deben decir PASA.
-- Los ID (H-01...) son los de la tabla de hallazgos del informe.
SELECT hallazgo, verificacion, esperado, obtenido,
       IF(obtenido = esperado, 'PASA', 'FALLA') AS estado
FROM (
  SELECT 'H-01' AS hallazgo, 'Comentarios recuperados siguen en producción' AS verificacion,
         '531638' AS esperado,
         CAST((SELECT COUNT(*) FROM trazo_prod.comentarios
               WHERE id_comentario <= 550000) AS CHAR) AS obtenido
  UNION ALL
  SELECT 'H-02', 'Comentarios faltantes (ids 1-550000 sin registro)', '18362',
         CAST(550000 - (SELECT COUNT(*) FROM trazo_prod.comentarios
                        WHERE id_comentario <= 550000) AS CHAR)
  UNION ALL
  SELECT 'H-03', 'Evento de respaldo falso desactivado', 'DISABLED',
         IFNULL((SELECT status FROM information_schema.EVENTS
                 WHERE event_schema = 'trazo_prod' AND event_name = 'ev_respaldo_nocturno'), 'DISABLED')
  UNION ALL
  SELECT 'H-03', 'Procedimiento de registro honesto existe', '1',
         CAST((SELECT COUNT(*) FROM information_schema.ROUTINES
               WHERE routine_schema = 'trazo_prod' AND routine_name = 'sp_registrar_respaldo') AS CHAR)
  UNION ALL
  SELECT 'H-04', 'Hay al menos un respaldo real registrado como OK', 'sí',
         IF((SELECT COUNT(*) FROM trazo_prod.bitacora_respaldos
             WHERE tipo = 'completo' AND resultado = 'OK' AND tamano_mb > 0) > 0, 'sí', 'no')
  UNION ALL
  SELECT 'H-06', 'replicador tiene el rol de replicación', '1',
         CAST((SELECT COUNT(*) FROM mysql.role_edges
               WHERE to_user = 'replicador' AND from_user = 'rol_replicacion') AS CHAR)
  UNION ALL
  SELECT 'H-06/H-11', 'Última sincronización de la réplica', 'OK',
         (SELECT resultado FROM trazo_prod.bitacora_replica ORDER BY fecha DESC, id DESC LIMIT 1)
  UNION ALL
  SELECT 'H-11', 'Tablas copiadas en la réplica', '9',
         CAST((SELECT COUNT(*) FROM information_schema.TABLES
               WHERE table_schema = 'trazo_replica') AS CHAR)
  UNION ALL
  SELECT 'H-07', 'trazo ya no tiene privilegios globales (DROP, SUPER, GRANT)', 'N/N/N',
         (SELECT CONCAT(drop_priv, '/', super_priv, '/', grant_priv)
          FROM mysql.user WHERE user = 'trazo' AND host = 'localhost')
  UNION ALL
  SELECT 'H-07', 'trazo usa el rol de aplicación', '1',
         CAST((SELECT COUNT(*) FROM mysql.role_edges
               WHERE to_user = 'trazo' AND from_user = 'rol_app') AS CHAR)
  UNION ALL
  SELECT 'H-08', 'Evento de monitoreo activo', 'ENABLED',
         (SELECT status FROM information_schema.EVENTS
          WHERE event_schema = 'dba_admin' AND event_name = 'ev_revisar_salud')
  UNION ALL
  SELECT 'H-08', 'Programador de eventos encendido', 'ON', @@global.event_scheduler
  UNION ALL
  SELECT 'H-09', 'Triggers de auditoría', '2',
         CAST((SELECT COUNT(*) FROM information_schema.TRIGGERS
               WHERE trigger_schema = 'trazo_prod' AND trigger_name LIKE 'trg_auditar%') AS CHAR)
  UNION ALL
  SELECT 'H-10', 'Réplica en solo lectura', 'READ ONLY=1',
         (SELECT options FROM information_schema.SCHEMATA_EXTENSIONS
          WHERE schema_name = 'trazo_replica')
  UNION ALL
  SELECT 'H-13/H-17', 'Tablas sin llave primaria', '0',
         CAST((SELECT COUNT(*) FROM information_schema.TABLES t
               LEFT JOIN information_schema.TABLE_CONSTRAINTS c
                      ON c.table_schema = t.table_schema AND c.table_name = t.table_name
                     AND c.constraint_type = 'PRIMARY KEY'
               WHERE t.table_schema = 'trazo_prod' AND t.table_type = 'BASE TABLE'
                 AND t.table_name NOT IN ('issue_etiquetas_respaldo_duplicados', 'issue_etiquetas_original')
                 AND c.constraint_name IS NULL) AS CHAR)
  UNION ALL
  SELECT 'H-14', 'Llaves foráneas', '9',
         CAST((SELECT COUNT(*) FROM information_schema.REFERENTIAL_CONSTRAINTS
               WHERE constraint_schema = 'trazo_prod') AS CHAR)
  UNION ALL
  SELECT 'H-15', 'Roles creados', '5',
         CAST((SELECT COUNT(*) FROM mysql.user
               WHERE user IN ('rol_app', 'rol_soporte', 'rol_analitica', 'rol_replicacion', 'rol_dba')) AS CHAR)
  UNION ALL
  SELECT 'H-17', 'Pares duplicados en issue_etiquetas', '0',
         CAST((SELECT COUNT(*) FROM (SELECT id_issue, id_etiqueta FROM trazo_prod.issue_etiquetas
               GROUP BY id_issue, id_etiqueta HAVING COUNT(*) > 1) d) AS CHAR)
  UNION ALL
  SELECT 'H-21', 'Restricciones CHECK de catálogos', '5',
         CAST((SELECT COUNT(*) FROM information_schema.CHECK_CONSTRAINTS
               WHERE constraint_schema = 'trazo_prod') AS CHAR)
  UNION ALL
  SELECT 'H-22', 'Correo único', '1',
         CAST((SELECT COUNT(*) FROM information_schema.TABLE_CONSTRAINTS
               WHERE table_schema = 'trazo_prod' AND constraint_name = 'uq_usuarios_correo') AS CHAR)
  UNION ALL
  SELECT 'H-18/19/20', 'Índices de las consultas críticas', '3',
         CAST((SELECT COUNT(DISTINCT index_name) FROM information_schema.STATISTICS
               WHERE table_schema = 'trazo_prod'
                 AND index_name IN ('idx_issues_proyecto_estado_fecha', 'idx_comentarios_issue_fecha',
                                    'idx_issues_asignado_prioridad_fecha')) AS CHAR)
  UNION ALL
  SELECT 'H-18/19/20', 'Indices redundantes eliminados', '0',
         CAST((SELECT COUNT(DISTINCT index_name) FROM information_schema.STATISTICS
               WHERE table_schema = 'trazo_prod'
                 AND index_name IN ('fk_issues_proyecto', 'fk_issues_asignado', 'fk_comentarios_issue')) AS CHAR)
  UNION ALL
  SELECT 'H-16', 'Prueba de restauracion registrada como PASA', 'PASA',
         IFNULL((SELECT resultado FROM dba_admin.cambios_aplicados
                 WHERE descripcion = 'Prueba de restauracion en trazo_restaurada'
                 ORDER BY id DESC LIMIT 1), 'no se ha hecho')
  UNION ALL
  SELECT 'H-23', 'Slow query log', '1', CAST(@@global.slow_query_log AS CHAR)
) v;

-- Planes de ejecución DESPUÉS (deben decir type = ref y usar los índices nuevos)
EXPLAIN SELECT id_issue, titulo, prioridad, creado FROM trazo_prod.issues
WHERE id_proyecto = 321 AND estado = 'abierto' ORDER BY creado DESC;
EXPLAIN SELECT c.id_usuario, c.texto, c.creado FROM trazo_prod.comentarios c
WHERE c.id_issue = 1500 ORDER BY c.creado;
EXPLAIN SELECT i.id_issue, i.titulo, i.estado, i.prioridad FROM trazo_prod.issues i
WHERE i.id_asignado = 18 AND i.estado <> 'cerrado' ORDER BY i.prioridad, i.creado;

-- Tablero de salud
SELECT * FROM dba_admin.v_salud;

-- Bitacora de cambios aplicados por los scripts de continuacion
SELECT fecha, descripcion, resultado FROM dba_admin.cambios_aplicados ORDER BY id;
