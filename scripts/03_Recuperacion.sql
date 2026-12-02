
-- =====================================================
-- TRAZO - RECUPERACION DE COMENTARIOS
-- =====================================================

-- Antes de restaurar los comentarios, revisamos
-- que la replica tenga datos validos y consistentes.

-- 1. Comparamos la cantidad de comentarios
SELECT
    (SELECT COUNT(*) FROM trazo_prod.comentarios)
        AS comentarios_produccion,
    (SELECT COUNT(*) FROM trazo_replica.comentarios)
        AS comentarios_replica;

-- 2. Buscamos IDs de comentarios duplicados
SELECT
    id_comentario,
    COUNT(*) AS repeticiones
FROM trazo_replica.comentarios
GROUP BY id_comentario
HAVING COUNT(*) > 1
LIMIT 20;

-- 3. Buscamos comentarios con issues inexistentes
SELECT COUNT(*) AS comentarios_huerfanos
FROM trazo_replica.comentarios c
LEFT JOIN trazo_prod.issues i
    ON c.id_issue = i.id_issue
WHERE c.id_issue IS NOT NULL
  AND i.id_issue IS NULL;

-- 4. Revisamos comentarios con valores nulos
SELECT
    SUM(id_comentario IS NULL) AS ids_nulos,
    SUM(id_issue IS NULL) AS issues_nulos,
    SUM(id_usuario IS NULL) AS usuarios_nulos
FROM trazo_replica.comentarios;

-- 5. Revisamos comentarios asociados a usuarios inexistentes
SELECT COUNT(*) AS usuarios_huerfanos
FROM trazo_replica.comentarios c
LEFT JOIN trazo_prod.usuarios u
    ON c.id_usuario = u.id_usuario
WHERE u.id_usuario IS NULL;


-- =====================================================
-- RECUPERACION DE COMENTARIOS
-- =====================================================

USE trazo_prod;

-- Confirmamos que produccion sigue vacia
SELECT COUNT(*) AS comentarios_antes
FROM comentarios;

-- Recuperamos los comentarios desde la replica
INSERT INTO trazo_prod.comentarios
    (id_comentario, id_issue, id_usuario, texto, creado)
SELECT
    id_comentario, id_issue, id_usuario, texto, creado
FROM trazo_replica.comentarios;

-- Verificamos los registros recuperados
SELECT COUNT(*) AS comentarios_recuperados
FROM trazo_prod.comentarios;


-- =====================================================
-- REMEDIACION - INTEGRIDAD DE COMENTARIOS
-- =====================================================

USE trazo_prod;

-- Verificamos la cantidad recuperada
SELECT COUNT(*) AS total_comentarios
FROM comentarios;

-- Buscamos IDs duplicados
SELECT id_comentario, COUNT(*) AS repeticiones
FROM comentarios
GROUP BY id_comentario
HAVING COUNT(*) > 1
LIMIT 10;

-- Revisamos valores nulos
SELECT
    SUM(id_comentario IS NULL) AS ids_nulos,
    SUM(id_issue IS NULL) AS issues_nulos,
    SUM(id_usuario IS NULL) AS usuarios_nulos
FROM comentarios;

-- Revisamos referencias a issues inexistentes
SELECT COUNT(*) AS issues_huerfanos
FROM comentarios c
LEFT JOIN issues i ON c.id_issue = i.id_issue
WHERE c.id_issue IS NOT NULL
  AND i.id_issue IS NULL;

-- Revisamos referencias a usuarios inexistentes
SELECT COUNT(*) AS usuarios_huerfanos
FROM comentarios c
LEFT JOIN usuarios u ON c.id_usuario = u.id_usuario
WHERE c.id_usuario IS NOT NULL
  AND u.id_usuario IS NULL;



-- Agregamos una llave primaria para identificar
-- cada comentario de forma unica.
ALTER TABLE comentarios
ADD PRIMARY KEY (id_comentario);

-- Relacionamos cada comentario con su issue.
ALTER TABLE comentarios
ADD CONSTRAINT fk_comentarios_issue
FOREIGN KEY (id_issue)
REFERENCES issues(id_issue);

-- Relacionamos cada comentario con su usuario.
ALTER TABLE comentarios
ADD CONSTRAINT fk_comentarios_usuario
FOREIGN KEY (id_usuario)
REFERENCES usuarios(id_usuario);

-- Comprobamos las restricciones creadas.
SELECT
    table_name,
    constraint_name,
    constraint_type
FROM information_schema.table_constraints
WHERE table_schema = 'trazo_prod'
  AND table_name = 'comentarios';

-- =====================================================
-- ANALISIS DE COMENTARIOS PERDIDOS
-- =====================================================

-- Cantidad y porcentaje recuperado
SELECT
    550000 AS comentarios_originales,
    COUNT(*) AS comentarios_recuperados,
    550000 - COUNT(*) AS comentarios_faltantes,
    ROUND(COUNT(*) * 100.0 / 550000, 2) AS porcentaje_recuperado
FROM trazo_prod.comentarios;

-- Periodo de los comentarios recuperados
SELECT
    MIN(creado) AS primer_comentario,
    MAX(creado) AS ultimo_comentario
FROM trazo_prod.comentarios;

-- Distribucion mensual de comentarios recuperados
SELECT
    DATE_FORMAT(creado, '%Y-%m') AS mes,
    COUNT(*) AS cantidad
FROM trazo_prod.comentarios
GROUP BY DATE_FORMAT(creado, '%Y-%m')
ORDER BY mes;

-- =====================================================
-- PERIODO EXACTO DE LOS COMENTARIOS FALTANTES
-- =====================================================

WITH digitos AS (
    SELECT 0 AS d UNION ALL SELECT 1 UNION ALL SELECT 2
    UNION ALL SELECT 3 UNION ALL SELECT 4
    UNION ALL SELECT 5 UNION ALL SELECT 6
    UNION ALL SELECT 7 UNION ALL SELECT 8
    UNION ALL SELECT 9
),
ids AS (
    SELECT
        a.d + b.d*10 + c.d*100 + d.d*1000
        + e.d*10000 + f.d*100000 + 1 AS id
    FROM digitos a
    CROSS JOIN digitos b
    CROSS JOIN digitos c
    CROSS JOIN digitos d
    CROSS JOIN digitos e
    CROSS JOIN digitos f
),
faltantes AS (
    SELECT
        '2025-01-02 09:00:00'
        + INTERVAL MOD(ids.id*31, 659) DAY
        + INTERVAL MOD(ids.id*11, 600) MINUTE AS fecha
    FROM ids
    LEFT JOIN trazo_prod.comentarios c
        ON ids.id = c.id_comentario
    WHERE ids.id BETWEEN 1 AND 550000
      AND c.id_comentario IS NULL
)
SELECT
    COUNT(*) AS comentarios_faltantes,
    MIN(fecha) AS primer_comentario_faltante,
    MAX(fecha) AS ultimo_comentario_faltante
FROM faltantes;

