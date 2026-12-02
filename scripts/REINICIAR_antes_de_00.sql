-- ============================================================================
-- REINICIAR_antes_de_00.sql  ·  SOLO si quieren empezar de cero
-- Deshace lo que crean los scripts 01-20 para poder volver a ejecutar
-- 00_caso2_trazo.sql. Sin esto, la reinstalación falla con
-- "ERROR 3989: Schema 'trazo_replica' is in read only mode".
-- Orden: REINICIAR_antes_de_00.sql -> 00_caso2_trazo.sql -> 01 ... 20
-- ============================================================================
-- Quitar el modo solo lectura de la réplica (el CREATE evita error si no existe;
-- caso2_trazo.sql la borra y la vuelve a crear de todos modos)
CREATE DATABASE IF NOT EXISTS trazo_replica;
ALTER SCHEMA trazo_replica READ ONLY = 0;

DROP EVENT IF EXISTS dba_admin.ev_revisar_salud;
DROP EVENT IF EXISTS dba_admin.ev_sincronizar_replica;
DROP DATABASE IF EXISTS dba_admin;
DROP DATABASE IF EXISTS trazo_restaurada;

DROP USER IF EXISTS 'soporte_trazo'@'localhost', 'analitica_trazo'@'localhost', 'dba_trazo'@'localhost';
DROP ROLE IF EXISTS 'rol_app', 'rol_soporte', 'rol_analitica', 'rol_replicacion', 'rol_dba';

RESET PERSIST IF EXISTS innodb_buffer_pool_size;
RESET PERSIST IF EXISTS slow_query_log;
RESET PERSIST IF EXISTS long_query_time;
RESET PERSIST IF EXISTS binlog_expire_logs_seconds;

SELECT 'Listo: ahora ejecuten 00_caso2_trazo.sql' AS mensaje;
