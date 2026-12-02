-- =====================================================
-- TRAZO - 14: COMENTARIO DE PRUEBA PARA EL RESPALDO INCREMENTAL
-- =====================================================
-- Se ejecuta DESPUES de 13_respaldo_completo y ANTES de
-- 15_respaldo_incremental. Crea un comentario nuevo para comprobar
-- que el incremental respalda solo lo creado despues del completo.

INSERT INTO trazo_prod.comentarios (id_issue, id_usuario, texto, creado)
VALUES (1500, 18, 'Comentario de prueba para el respaldo incremental', NOW());

SELECT id_comentario, id_issue, texto, creado
FROM trazo_prod.comentarios
ORDER BY id_comentario DESC
LIMIT 1;
