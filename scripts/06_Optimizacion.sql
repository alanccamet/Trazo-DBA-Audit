
-- =====================================================
-- TRAZO - UNIDAD 5: AFINACION Y OPTIMIZACION
-- DIAGNOSTICO INICIAL
-- =====================================================

USE trazo_prod;

-- CONSULTA A: Issues abiertos de un proyecto
EXPLAIN ANALYZE
SELECT id_issue, titulo, prioridad, creado
FROM issues
WHERE id_proyecto = 321
  AND estado = 'abierto'
ORDER BY creado DESC;


-- CONSULTA B: Comentarios de un issue
EXPLAIN ANALYZE
SELECT c.id_usuario, c.texto, c.creado
FROM comentarios c
WHERE c.id_issue = 1500
ORDER BY c.creado;


-- CONSULTA C: Issues pendientes de un usuario
EXPLAIN ANALYZE
SELECT i.id_issue, i.titulo, i.estado, i.prioridad
FROM issues i
WHERE i.id_asignado = 18
  AND i.estado <> 'cerrado'
ORDER BY i.prioridad, i.creado;


-- Revisamos los indices existentes
SHOW INDEX FROM issues;
SHOW INDEX FROM comentarios;
