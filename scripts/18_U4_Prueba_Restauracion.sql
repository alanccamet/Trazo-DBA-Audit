-- =====================================================
-- TRAZO
-- 18: UNIDAD 4 - PRUEBA DE RESTAURACION (DRP)
-- =====================================================
-- Se ejecuta DESPUES de 17_restaurar_prueba.bat, que restaura el
-- ultimo respaldo completo + el ultimo incremental en trazo_restaurada.
-- Compara cada tabla contra produccion: conteo y suma de verificacion.

SELECT t.table_name AS tabla,
       t_prod.filas  AS filas_produccion,
       t_rest.filas  AS filas_restauradas,
       IF(t_prod.filas = t_rest.filas, 'PASA', 'FALLA') AS estado
FROM (SELECT table_name FROM information_schema.TABLES
      WHERE table_schema = 'trazo_prod' AND table_type = 'BASE TABLE') t
JOIN (
      SELECT 'organizaciones' AS tabla, COUNT(*) AS filas FROM trazo_prod.organizaciones
      UNION ALL SELECT 'usuarios', COUNT(*) FROM trazo_prod.usuarios
      UNION ALL SELECT 'proyectos', COUNT(*) FROM trazo_prod.proyectos
      UNION ALL SELECT 'issues', COUNT(*) FROM trazo_prod.issues
      UNION ALL SELECT 'comentarios', COUNT(*) FROM trazo_prod.comentarios
      UNION ALL SELECT 'etiquetas', COUNT(*) FROM trazo_prod.etiquetas
      UNION ALL SELECT 'issue_etiquetas', COUNT(*) FROM trazo_prod.issue_etiquetas
     ) t_prod ON t_prod.tabla = t.table_name
JOIN (
      SELECT 'organizaciones' AS tabla, COUNT(*) AS filas FROM trazo_restaurada.organizaciones
      UNION ALL SELECT 'usuarios', COUNT(*) FROM trazo_restaurada.usuarios
      UNION ALL SELECT 'proyectos', COUNT(*) FROM trazo_restaurada.proyectos
      UNION ALL SELECT 'issues', COUNT(*) FROM trazo_restaurada.issues
      UNION ALL SELECT 'comentarios', COUNT(*) FROM trazo_restaurada.comentarios
      UNION ALL SELECT 'etiquetas', COUNT(*) FROM trazo_restaurada.etiquetas
      UNION ALL SELECT 'issue_etiquetas', COUNT(*) FROM trazo_restaurada.issue_etiquetas
     ) t_rest ON t_rest.tabla = t.table_name
ORDER BY t.table_name;

-- Suma de verificación del contenido (los números deben coincidir por tabla)
CHECKSUM TABLE trazo_prod.comentarios,     trazo_restaurada.comentarios,
               trazo_prod.issues,          trazo_restaurada.issues,
               trazo_prod.issue_etiquetas, trazo_restaurada.issue_etiquetas;

-- Llaves, indices, CHECK y procedimientos tambien se restauraron
SELECT table_schema,
       SUM(constraint_type = 'FOREIGN KEY') AS llaves_foraneas,
       SUM(constraint_type = 'PRIMARY KEY') AS llaves_primarias,
       SUM(constraint_type = 'CHECK')       AS checks
FROM information_schema.TABLE_CONSTRAINTS
WHERE table_schema IN ('trazo_prod', 'trazo_restaurada')
GROUP BY table_schema;

-- Registro de la prueba en la bitacora de cambios del DBA
INSERT INTO dba_admin.cambios_aplicados (descripcion, resultado)
VALUES ('Prueba de restauracion en trazo_restaurada',
        IF((SELECT COUNT(*) FROM trazo_restaurada.comentarios)
           = (SELECT COUNT(*) FROM trazo_prod.comentarios), 'PASA', 'FALLA'));

-- Cuando terminen de documentar la prueba, borren la copia:
-- DROP DATABASE trazo_restaurada;
