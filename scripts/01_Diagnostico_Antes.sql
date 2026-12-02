USE trazo_prod;

-- Revisamos las tablas existentes
SHOW TABLES;

-- Revisamos las llaves primarias y foraneas
SELECT
    table_name,
    constraint_name,
    constraint_type
FROM information_schema.table_constraints
WHERE table_schema = 'trazo_prod'
ORDER BY table_name;

-- Comprobamos cuantos comentarios quedan
SELECT COUNT(*) AS comentarios_produccion
FROM trazo_prod.comentarios;

SELECT COUNT(*) AS comentarios_replica
FROM trazo_replica.comentarios;

-- =====================================================
-- VERIFICACION DE REGISTROS HUERFANOS
-- =====================================================

USE trazo_prod;

-- Usuarios que pertenecen a organizaciones inexistentes
SELECT COUNT(*) AS usuarios_huerfanos
FROM usuarios u
LEFT JOIN organizaciones o
    ON u.id_org = o.id_org
WHERE o.id_org IS NULL;

-- Issues que pertenecen a proyectos inexistentes
SELECT COUNT(*) AS issues_huerfanos
FROM issues i
LEFT JOIN proyectos p
    ON i.id_proyecto = p.id_proyecto
WHERE p.id_proyecto IS NULL;

-- Relaciones de etiquetas con issues inexistentes
SELECT COUNT(*) AS etiquetas_huerfanas
FROM issue_etiquetas ie
LEFT JOIN issues i
    ON ie.id_issue = i.id_issue
WHERE i.id_issue IS NULL;


-- =====================================================
-- REVISION DE REGISTROS DUPLICADOS
-- =====================================================

USE trazo_prod;

-- Revisamos si un issue tiene asignada varias veces
-- la misma etiqueta.
SELECT
    id_issue,
    id_etiqueta,
    COUNT(*) AS veces_repetido
FROM issue_etiquetas
GROUP BY id_issue, id_etiqueta
HAVING COUNT(*) > 1
LIMIT 20;

-- Revisamos si existen correos duplicados
SELECT
    correo,
    COUNT(*) AS veces_repetido
FROM usuarios
GROUP BY correo
HAVING COUNT(*) > 1;

-- Verificamos usuarios sin correo registrado
SELECT COUNT(*) AS correos_nulos
FROM usuarios
WHERE correo IS NULL;

-- Revisamos las estructuras para identificar
-- las relaciones que todavía faltan validar.

DESCRIBE issues;
DESCRIBE proyectos;
DESCRIBE comentarios;
DESCRIBE issue_etiquetas;
DESCRIBE usuarios;


-- =====================================================
-- DIAGNOSTICO DE INTEGRIDAD
-- =====================================================

USE trazo_prod;

-- 1. Contamos las asociaciones duplicadas adicionales
SELECT COALESCE(SUM(repeticiones - 1), 0) AS duplicados_extra
FROM (
    SELECT COUNT(*) AS repeticiones
    FROM issue_etiquetas
    GROUP BY id_issue, id_etiqueta
    HAVING COUNT(*) > 1
) AS duplicados;

-- 2. Proyectos sin organizacion valida
SELECT COUNT(*) AS proyectos_huerfanos
FROM proyectos p
LEFT JOIN organizaciones o
    ON p.id_org = o.id_org
WHERE p.id_org IS NOT NULL
  AND o.id_org IS NULL;

-- 3. Issues con autores inexistentes
SELECT COUNT(*) AS autores_huerfanos
FROM issues i
LEFT JOIN usuarios u
    ON i.id_autor = u.id_usuario
WHERE i.id_autor IS NOT NULL
  AND u.id_usuario IS NULL;

-- 4. Issues con usuarios asignados inexistentes
SELECT COUNT(*) AS asignados_huerfanos
FROM issues i
LEFT JOIN usuarios u
    ON i.id_asignado = u.id_usuario
WHERE i.id_asignado IS NOT NULL
  AND u.id_usuario IS NULL;

-- 5. Referencias a etiquetas inexistentes
SELECT COUNT(*) AS etiquetas_invalidas
FROM issue_etiquetas ie
LEFT JOIN etiquetas e
    ON ie.id_etiqueta = e.id_etiqueta
WHERE ie.id_etiqueta IS NOT NULL
  AND e.id_etiqueta IS NULL;

-- Verificamos valores nulos antes de crear la llave primaria
SELECT
    SUM(id_issue IS NULL) AS issues_nulos,
    SUM(id_etiqueta IS NULL) AS etiquetas_nulas
FROM issue_etiquetas;


-- =====================================================
-- TRAZO - AUDITORIA DE RESPALDOS Y REPLICACION
-- =====================================================

USE trazo_prod;

-- 1. Revisamos la estructura de las bitacoras
DESCRIBE bitacora_respaldos;
DESCRIBE bitacora_replica;

-- 2. Consultamos los ultimos respaldos registrados
SELECT *
FROM bitacora_respaldos
ORDER BY 1 DESC
LIMIT 15;

-- 3. Revisamos los registros de replicacion
SELECT *
FROM bitacora_replica
ORDER BY 1 DESC
LIMIT 15;

-- 4. Comprobamos el estado del programador de eventos
SHOW VARIABLES LIKE 'event_scheduler';

-- 5. Revisamos los eventos programados de Trazo
SHOW EVENTS FROM trazo_prod;

-- 6. Consultamos el procedimiento de respaldo
SHOW CREATE PROCEDURE trazo_prod.sp_respaldo_nocturno;

SELECT
    ROUTINE_NAME,
    ROUTINE_DEFINITION
FROM information_schema.ROUTINES
WHERE ROUTINE_SCHEMA = 'trazo_prod'
  AND ROUTINE_NAME = 'sp_respaldo_nocturno';
  
SHOW CREATE EVENT trazo_prod.ev_respaldo_nocturno;

-- 7. Revisamos las instrucciones del evento de respaldo
SELECT
    EVENT_NAME,
    EVENT_DEFINITION,
    STATUS
FROM information_schema.EVENTS
WHERE EVENT_SCHEMA = 'trazo_prod'
  AND EVENT_NAME = 'ev_respaldo_nocturno';
  
SELECT ROUTINE_DEFINITION
FROM information_schema.ROUTINES
WHERE ROUTINE_SCHEMA = 'trazo_prod'
  AND ROUTINE_NAME = 'sp_respaldo_nocturno';
  
-- Revisamos los resultados historicos de los respaldos
SELECT
    metodo,
    resultado,
    COUNT(*) AS cantidad,
    MIN(fecha) AS primer_registro,
    MAX(fecha) AS ultimo_registro
FROM trazo_prod.bitacora_respaldos
GROUP BY metodo, resultado
ORDER BY cantidad DESC;

-- Comprobamos el estado del evento antes de modificarlo
SELECT
    EVENT_NAME,
    STATUS,
    EVENT_DEFINITION
FROM information_schema.EVENTS
WHERE EVENT_SCHEMA = 'trazo_prod'
  AND EVENT_NAME = 'ev_respaldo_nocturno';