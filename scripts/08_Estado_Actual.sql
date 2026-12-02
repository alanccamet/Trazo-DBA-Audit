-- =====================================================
-- TRAZO
-- 08: ESTADO ACTUAL (SOLO LECTURA)
-- =====================================================
-- No modifica nada. Revisa que ya está hecho y que falta
-- antes de ejecutar los scripts 09 a 20.
-- HECHO = ya aplicado   PENDIENTE = lo hace un script C0x

SELECT revision, resultado,
       IF(cumple, 'HECHO', 'PENDIENTE') AS estado,
       script_que_lo_atiende
FROM (
  SELECT 'Comentarios recuperados en produccion' AS revision,
         CAST((SELECT COUNT(*) FROM trazo_prod.comentarios) AS CHAR) AS resultado,
         (SELECT COUNT(*) FROM trazo_prod.comentarios) >= 531638 AS cumple,
         '03_Recuperacion.sql' AS script_que_lo_atiende
  UNION ALL
  SELECT 'Llaves foraneas en trazo_prod',
         CAST((SELECT COUNT(*) FROM information_schema.REFERENTIAL_CONSTRAINTS
               WHERE constraint_schema = 'trazo_prod') AS CHAR),
         (SELECT COUNT(*) FROM information_schema.REFERENTIAL_CONSTRAINTS
          WHERE constraint_schema = 'trazo_prod') >= 9,
         'Remediacion.sql / 03_Recuperacion.sql'
  UNION ALL
  SELECT 'Duplicados en issue_etiquetas',
         CAST((SELECT COUNT(*) FROM (SELECT 1 FROM trazo_prod.issue_etiquetas
               GROUP BY id_issue, id_etiqueta HAVING COUNT(*) > 1) d) AS CHAR),
         (SELECT COUNT(*) FROM (SELECT 1 FROM trazo_prod.issue_etiquetas
          GROUP BY id_issue, id_etiqueta HAVING COUNT(*) > 1) d) = 0,
         '02_Remediacion.sql'
  UNION ALL
  SELECT 'Evento de respaldo falso desactivado',
         IFNULL((SELECT status FROM information_schema.EVENTS
                 WHERE event_schema = 'trazo_prod' AND event_name = 'ev_respaldo_nocturno'), 'NO EXISTE'),
         IFNULL((SELECT status FROM information_schema.EVENTS
                 WHERE event_schema = 'trazo_prod' AND event_name = 'ev_respaldo_nocturno'), 'NO EXISTE') <> 'ENABLED',
         '02_Remediacion.sql'
  UNION ALL
  SELECT 'Cuenta trazo sin privilegios globales',
         (SELECT CONCAT('DROP=', drop_priv, ' SUPER=', super_priv, ' GRANT=', grant_priv)
          FROM mysql.user WHERE user = 'trazo' AND host = 'localhost'),
         (SELECT drop_priv = 'N' AND super_priv = 'N' AND grant_priv = 'N'
          FROM mysql.user WHERE user = 'trazo' AND host = 'localhost'),
         '05_Remediacion_Seguridad.sql'
  UNION ALL
  SELECT 'Indices compuestos de las 3 consultas',
         CAST((SELECT COUNT(DISTINCT index_name) FROM information_schema.STATISTICS
               WHERE table_schema = 'trazo_prod' AND index_name IN
               ('idx_issues_proyecto_estado_fecha', 'idx_comentarios_issue_fecha',
                'idx_issues_asignado_prioridad_fecha')) AS CHAR),
         (SELECT COUNT(DISTINCT index_name) FROM information_schema.STATISTICS
          WHERE table_schema = 'trazo_prod' AND index_name IN
          ('idx_issues_proyecto_estado_fecha', 'idx_comentarios_issue_fecha',
           'idx_issues_asignado_prioridad_fecha')) = 3,
         '07_Indices_y_Permisos_Replicador.sql'
  -- ---------------- pendientes
  UNION ALL
  SELECT 'Columnas obligatorias NOT NULL en llaves',
         CAST((SELECT COUNT(*) FROM information_schema.COLUMNS
               WHERE table_schema = 'trazo_prod' AND is_nullable = 'YES'
                 AND CONCAT(table_name, '.', column_name) IN
                 ('usuarios.id_org', 'proyectos.id_org', 'issues.id_proyecto', 'issues.id_autor',
                  'comentarios.id_issue', 'comentarios.id_usuario', 'usuarios.correo')) AS CHAR),
         (SELECT COUNT(*) FROM information_schema.COLUMNS
          WHERE table_schema = 'trazo_prod' AND is_nullable = 'YES'
            AND CONCAT(table_name, '.', column_name) IN
            ('usuarios.id_org', 'proyectos.id_org', 'issues.id_proyecto', 'issues.id_autor',
             'comentarios.id_issue', 'comentarios.id_usuario', 'usuarios.correo')) = 0,
         '09'
  UNION ALL
  SELECT 'Correo UNIQUE',
         CAST((SELECT COUNT(*) FROM information_schema.TABLE_CONSTRAINTS
               WHERE table_schema = 'trazo_prod' AND table_name = 'usuarios'
                 AND constraint_type = 'UNIQUE') AS CHAR),
         (SELECT COUNT(*) FROM information_schema.TABLE_CONSTRAINTS
          WHERE table_schema = 'trazo_prod' AND table_name = 'usuarios'
            AND constraint_type = 'UNIQUE') > 0,
         '09'
  UNION ALL
  SELECT 'Restricciones CHECK de catalogos',
         CAST((SELECT COUNT(*) FROM information_schema.CHECK_CONSTRAINTS
               WHERE constraint_schema = 'trazo_prod') AS CHAR),
         (SELECT COUNT(*) FROM information_schema.CHECK_CONSTRAINTS
          WHERE constraint_schema = 'trazo_prod') >= 5,
         '09'
  UNION ALL
  SELECT 'Roles por funcion',
         CAST((SELECT COUNT(*) FROM mysql.user WHERE user IN
               ('rol_app', 'rol_soporte', 'rol_analitica', 'rol_replicacion', 'rol_dba')) AS CHAR),
         (SELECT COUNT(*) FROM mysql.user WHERE user IN
          ('rol_app', 'rol_soporte', 'rol_analitica', 'rol_replicacion', 'rol_dba')) = 5,
         '11'
  UNION ALL
  SELECT 'Replica en solo lectura',
         IFNULL((SELECT options FROM information_schema.SCHEMATA_EXTENSIONS
                 WHERE schema_name = 'trazo_replica'), 'sin opciones'),
         IFNULL((SELECT options FROM information_schema.SCHEMATA_EXTENSIONS
                 WHERE schema_name = 'trazo_replica'), '') LIKE '%READ ONLY=1%',
         '11'
  UNION ALL
  SELECT 'Ultima sincronizacion de la replica',
         (SELECT resultado FROM trazo_prod.bitacora_replica ORDER BY fecha DESC, id DESC LIMIT 1),
         (SELECT resultado FROM trazo_prod.bitacora_replica ORDER BY fecha DESC, id DESC LIMIT 1) = 'OK',
         '11'
  UNION ALL
  SELECT 'Registro honesto de respaldos (sp_registrar_respaldo)',
         CAST((SELECT COUNT(*) FROM information_schema.ROUTINES
               WHERE routine_schema = 'trazo_prod' AND routine_name = 'sp_registrar_respaldo') AS CHAR),
         (SELECT COUNT(*) FROM information_schema.ROUTINES
          WHERE routine_schema = 'trazo_prod' AND routine_name = 'sp_registrar_respaldo') = 1,
         '12'
  UNION ALL
  SELECT 'Monitoreo automatico (evento de salud)',
         CAST((SELECT COUNT(*) FROM information_schema.EVENTS
               WHERE event_schema = 'dba_admin' AND event_name = 'ev_revisar_salud') AS CHAR),
         (SELECT COUNT(*) FROM information_schema.EVENTS
          WHERE event_schema = 'dba_admin' AND event_name = 'ev_revisar_salud') = 1,
         '16'
  UNION ALL
  SELECT 'Auditoria de borrados (triggers)',
         CAST((SELECT COUNT(*) FROM information_schema.TRIGGERS
               WHERE trigger_schema = 'trazo_prod') AS CHAR),
         (SELECT COUNT(*) FROM information_schema.TRIGGERS
          WHERE trigger_schema = 'trazo_prod') >= 2,
         '16'
  UNION ALL
  SELECT 'Prueba de restauracion (base trazo_restaurada)',
         IF(EXISTS (SELECT 1 FROM information_schema.SCHEMATA
                    WHERE schema_name = 'trazo_restaurada'), 'existe', 'no existe'),
         EXISTS (SELECT 1 FROM information_schema.SCHEMATA WHERE schema_name = 'trazo_restaurada'),
         '17_restaurar_prueba + 18'
  UNION ALL
  SELECT 'Slow query log activo',
         CAST(@@global.slow_query_log AS CHAR),
         @@global.slow_query_log = 1,
         '19'
) r;

-- Version del servidor (los scripts requieren 8.0.30 o superior; ustedes tienen 8.4)
SELECT VERSION() AS version_mysql;
