-- =====================================================
-- TRAZO
-- 12: UNIDAD 4 - REGISTRO HONESTO DE RESPALDOS
-- =====================================================
-- En Remediacion.sql desactivamos ev_respaldo_nocturno y conservamos
-- el procedimiento original como evidencia. Aqui se crea el mecanismo
-- nuevo: el archivo 13_respaldo_completo.bat le pasa a MySQL
-- el tamaño REAL del archivo y el codigo de salida de mysqldump, y
-- solo se registra 'OK' si ambos son correctos.
-- Requiere haber ejecutado 09 (crea dba_admin.sp_aplicar).

USE trazo_prod;

-- -----------------------------------------------------
-- 1. Evidencia: cuantos registros "OK" eran reales
-- -----------------------------------------------------
-- Los 201 registros OK de mysqldump NO son todos iguales:
-- 45 tienen tamaño (hasta el 15/05/2026) y 156 pesan 0 MB.
SELECT CASE WHEN tamano_mb > 0 THEN 'OK con tamaño'
            WHEN tamano_mb = 0 THEN 'OK con 0 MB (falso)'
            ELSE 'sin tamaño' END AS tipo_registro,
       metodo, resultado, COUNT(*) AS registros,
       MIN(fecha) AS desde, MAX(fecha) AS hasta
FROM bitacora_respaldos
WHERE fecha < '2026-11-01'
GROUP BY tipo_registro, metodo, resultado
ORDER BY metodo, desde;

-- -----------------------------------------------------
-- 2. Bitacora con mas detalle
-- -----------------------------------------------------
CALL dba_admin.sp_aplicar('bitacora_respaldos: columnas tipo y detalle',
  "SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE table_schema='trazo_prod' AND table_name='bitacora_respaldos' AND column_name='tipo'",
  "ALTER TABLE trazo_prod.bitacora_respaldos ADD COLUMN tipo VARCHAR(20) NULL AFTER metodo, ADD COLUMN detalle VARCHAR(255) NULL");

-- Marcar los registros historicos engañosos, sin borrarlos (son evidencia)
UPDATE bitacora_respaldos
SET detalle = 'FALSO OK: el archivo pesaba 0 bytes (detectado en auditoria)'
WHERE metodo = 'mysqldump' AND tamano_mb = 0 AND resultado = 'OK'
  AND detalle IS NULL AND id > 0;

UPDATE bitacora_respaldos
SET detalle = 'Nunca configurado: no cuenta como respaldo'
WHERE metodo = 'snapshot de disco' AND detalle IS NULL AND id > 0;

-- -----------------------------------------------------
-- 3. Procedimiento de registro honesto
-- -----------------------------------------------------
DROP PROCEDURE IF EXISTS trazo_prod.sp_registrar_respaldo;
DELIMITER $$
CREATE PROCEDURE trazo_prod.sp_registrar_respaldo(
    IN p_tipo    VARCHAR(20),    -- 'completo' o 'incremental'
    IN p_destino VARCHAR(200),   -- ruta del archivo generado
    IN p_bytes   BIGINT,         -- tamaño real del archivo
    IN p_codigo  INT,            -- codigo de salida de mysqldump (0 = exito)
    IN p_detalle VARCHAR(255)
)
BEGIN
    DECLARE v_resultado VARCHAR(30);

    IF p_codigo = 0 AND p_bytes > 0 THEN
        SET v_resultado = 'OK';
    ELSEIF p_codigo <> 0 THEN
        SET v_resultado = CONCAT('ERROR codigo ', p_codigo);
    ELSE
        SET v_resultado = 'ERROR archivo vacio';
    END IF;

    INSERT INTO trazo_prod.bitacora_respaldos
        (fecha, metodo, tipo, destino, tamano_mb, resultado, detalle)
    VALUES
        (NOW(), 'mysqldump', p_tipo, p_destino,
         IF(p_bytes > 0, GREATEST(0.01, ROUND(p_bytes / 1048576, 2)), 0),
         v_resultado, p_detalle);

    SELECT v_resultado AS resultado_registrado;
END$$
DELIMITER ;

-- -----------------------------------------------------
-- 4. Pruebas: lo que antes se registraba como OK, ahora es ERROR
-- -----------------------------------------------------
CALL trazo_prod.sp_registrar_respaldo('completo', 'PRUEBA_vacio.sql', 0, 0,
     'PRUEBA de auditoria: archivo vacio');
CALL trazo_prod.sp_registrar_respaldo('completo', 'PRUEBA_fallo.sql', 2048, 2,
     'PRUEBA de auditoria: mysqldump fallo');

-- -----------------------------------------------------
-- 5. Resultado
-- -----------------------------------------------------
SELECT event_name, status FROM information_schema.EVENTS
WHERE event_schema = 'trazo_prod';     -- el evento viejo sigue DISABLED
SELECT id, fecha, tipo, destino, tamano_mb, resultado, detalle
FROM bitacora_respaldos ORDER BY id DESC LIMIT 5;

-- Siguiente paso (doble clic en la carpeta windows):
--   13_respaldo_completo.bat      -> debe registrar OK con el tamaño real
