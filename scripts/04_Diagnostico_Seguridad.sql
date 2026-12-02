
-- =====================================================
-- TRAZO - UNIDAD 3: MONITOREO Y SEGURIDAD
-- DIAGNOSTICO Y VERIFICACION
-- =====================================================

-- 1. Revisamos los privilegios de los usuarios
SHOW GRANTS FOR 'trazo'@'localhost';
SHOW GRANTS FOR 'replicador'@'localhost';

-- Identificamos al usuario conectado
SELECT CURRENT_USER();

-- Revisamos la configuracion del replicador
SELECT User, Host, account_locked, plugin
FROM mysql.user
WHERE User = 'replicador';


-- =====================================================
-- 2. DIAGNOSTICO DE REPLICACION
-- =====================================================

-- Comprobamos si existe replicacion nativa
SHOW REPLICA STATUS;

-- Revisamos los errores historicos de sincronizacion
SELECT
    fecha,
    filas_copiadas,
    resultado
FROM trazo_prod.bitacora_replica
WHERE resultado <> 'OK'
ORDER BY fecha DESC
LIMIT 20;


-- =====================================================
-- 3. MONITOREO DE RESPALDOS
-- =====================================================

-- Identificamos respaldos fallidos o sospechosos
SELECT
    fecha,
    metodo,
    tamano_mb,
    resultado,
    CASE
        WHEN resultado <> 'OK'
          OR tamano_mb IS NULL
          OR tamano_mb = 0
        THEN 'ALERTA'
        ELSE 'CORRECTO'
    END AS estado_monitoreo
FROM trazo_prod.bitacora_respaldos
ORDER BY fecha DESC
LIMIT 20;


-- =====================================================
-- 4. MONITOREO DE REPLICACION
-- =====================================================

-- Identificamos errores registrados en la bitacora
SELECT
    fecha,
    filas_copiadas,
    resultado,
    CASE
        WHEN resultado <> 'OK' THEN 'ALERTA'
        WHEN filas_copiadas = 0 THEN 'REVISAR'
        ELSE 'CORRECTO'
    END AS estado_monitoreo
FROM trazo_prod.bitacora_replica
ORDER BY fecha DESC
LIMIT 20;


-- =====================================================
-- 5. DIAGNOSTICO DE AUDITORIA
-- =====================================================

-- Estado del registro general
SHOW VARIABLES LIKE 'general_log';

-- Destino de los registros generales
SHOW VARIABLES LIKE 'log_output';

-- Estado del registro binario
SHOW VARIABLES LIKE 'log_bin';

-- Ubicacion del archivo de registro general
SHOW VARIABLES LIKE 'general_log_file';
