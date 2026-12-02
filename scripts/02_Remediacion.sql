
-- =====================================================
-- UNIDAD 1 - REMEDIACION DE TRAZO
-- CORRECCION DE ASOCIACIONES DUPLICADAS
-- =====================================================

USE trazo_prod;

-- 1. Creamos una tabla auxiliar con la misma estructura
CREATE TABLE issue_etiquetas_limpia
LIKE issue_etiquetas;

-- 2. Insertamos solamente las combinaciones distintas
INSERT INTO issue_etiquetas_limpia (id_issue, id_etiqueta)
SELECT DISTINCT id_issue, id_etiqueta
FROM issue_etiquetas;

-- 3. Comparamos las cantidades
SELECT
    (SELECT COUNT(*) FROM issue_etiquetas)
        AS registros_originales,
    (SELECT COUNT(*) FROM issue_etiquetas_limpia)
        AS registros_limpios;

-- 4. Verificamos que no queden duplicados
SELECT COUNT(*) AS grupos_duplicados
FROM (
    SELECT id_issue, id_etiqueta
    FROM issue_etiquetas_limpia
    GROUP BY id_issue, id_etiqueta
    HAVING COUNT(*) > 1
) AS duplicados;


-- Evitamos que se repitan las asociaciones
ALTER TABLE issue_etiquetas_limpia
ADD PRIMARY KEY (id_issue, id_etiqueta);

-- Verificamos que la llave se creó correctamente
SHOW INDEX FROM issue_etiquetas_limpia;

-- Comparar la tabla original con la limpia
SELECT
    (SELECT COUNT(*) FROM issue_etiquetas)
        AS registros_originales,
    (SELECT COUNT(*) FROM issue_etiquetas_limpia)
        AS registros_limpios,
    (SELECT COUNT(*) FROM issue_etiquetas) -
    (SELECT COUNT(*) FROM issue_etiquetas_limpia)
        AS duplicados_eliminados;
        
USE trazo_prod;

-- Renombramos ambas tablas sin perder la original
RENAME TABLE
    issue_etiquetas TO issue_etiquetas_original,
    issue_etiquetas_limpia TO issue_etiquetas;

-- Verificamos los registros de ambas tablas
SELECT
    (SELECT COUNT(*) FROM issue_etiquetas_original) AS originales,
    (SELECT COUNT(*) FROM issue_etiquetas) AS corregidos;

-- Comprobamos la llave primaria
SHOW INDEX FROM issue_etiquetas;

-- Verificamos la cantidad final de registros
SELECT
    (SELECT COUNT(*) FROM issue_etiquetas_original)
        AS registros_antes,
    (SELECT COUNT(*) FROM issue_etiquetas)
        AS registros_despues;

-- Verificamos que no existan duplicados
SELECT COUNT(*) AS duplicados
FROM (
    SELECT id_issue, id_etiqueta
    FROM issue_etiquetas
    GROUP BY id_issue, id_etiqueta
    HAVING COUNT(*) > 1
) AS revision;

-- =====================================================
-- REMEDIACION - LLAVES FORANEAS
-- =====================================================

-- Durante el diagnostico encontramos que las tablas
-- no tenian llaves foraneas, por lo que MySQL no
-- garantizaba la integridad entre los registros.

-- Primero revisamos que no existieran registros
-- huerfanos en las relaciones que vamos a modificar.

-- Ahora agregamos las llaves foraneas para evitar
-- que se registren datos relacionados con entidades
-- inexistentes.

-- No utilizamos ON DELETE CASCADE para evitar que
-- al eliminar un registro se borren automaticamente
-- otros datos relacionados.


-- Relacionamos usuarios con organizaciones
ALTER TABLE usuarios
ADD CONSTRAINT fk_usuarios_org
FOREIGN KEY (id_org)
REFERENCES organizaciones(id_org);

-- Relacionamos proyectos con organizaciones
ALTER TABLE proyectos
ADD CONSTRAINT fk_proyectos_org
FOREIGN KEY (id_org)
REFERENCES organizaciones(id_org);

-- Relacionamos issues con proyectos
ALTER TABLE issues
ADD CONSTRAINT fk_issues_proyecto
FOREIGN KEY (id_proyecto)
REFERENCES proyectos(id_proyecto);

-- Relacionamos los autores con usuarios
ALTER TABLE issues
ADD CONSTRAINT fk_issues_autor
FOREIGN KEY (id_autor)
REFERENCES usuarios(id_usuario);

-- Relacionamos los responsables con usuarios
ALTER TABLE issues
ADD CONSTRAINT fk_issues_asignado
FOREIGN KEY (id_asignado)
REFERENCES usuarios(id_usuario);

-- Relacionamos las etiquetas con los issues
ALTER TABLE issue_etiquetas
ADD CONSTRAINT fk_etiquetas_issue
FOREIGN KEY (id_issue)
REFERENCES issues(id_issue);

-- Relacionamos las etiquetas con su catalogo
ALTER TABLE issue_etiquetas
ADD CONSTRAINT fk_etiquetas_catalogo
FOREIGN KEY (id_etiqueta)
REFERENCES etiquetas(id_etiqueta);

-- Comprobamos las llaves foraneas creadas
SELECT
    table_name,
    constraint_name,
    constraint_type
FROM information_schema.table_constraints
WHERE table_schema = 'trazo_prod'
  AND constraint_type = 'FOREIGN KEY'
ORDER BY table_name;

-- =====================================================
-- REMEDIACION - EVENTO DE RESPALDO
-- =====================================================

USE trazo_prod;

-- Desactivamos temporalmente el evento porque
-- registra respaldos exitosos sin verificarlos.
-- Conservamos el evento y las bitacoras originales.

ALTER EVENT ev_respaldo_nocturno DISABLE;

-- Verificamos que quedo desactivado
SELECT
    EVENT_NAME,
    STATUS
FROM information_schema.EVENTS
WHERE EVENT_SCHEMA = 'trazo_prod'
  AND EVENT_NAME = 'ev_respaldo_nocturno';