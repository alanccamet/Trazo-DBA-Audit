-- =====================================================
-- TRAZO
-- 09: UNIDAD 1 - RESTRICCIONES PENDIENTES
-- =====================================================
-- Completa la integridad del esquema SIN repetir lo que ya
-- hicimos (llaves primarias, foraneas y duplicados).
-- Cada cambio se aplica solo si hace falta: el script se
-- puede ejecutar varias veces sin errores.

-- -----------------------------------------------------
-- 0. Base de trabajo del DBA y procedimiento auxiliar
-- -----------------------------------------------------
-- dba_admin guarda herramientas, alertas, auditoria y
-- mediciones, separadas de los datos del cliente.
CREATE DATABASE IF NOT EXISTS dba_admin;

CREATE TABLE IF NOT EXISTS dba_admin.cambios_aplicados (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    fecha       DATETIME DEFAULT CURRENT_TIMESTAMP,
    descripcion VARCHAR(200),
    resultado   VARCHAR(20)
);

-- sp_aplicar: ejecuta una instruccion solo si la condicion
-- de "pendiente" devuelve 1. Si ya estaba aplicada, no hace nada.
DROP PROCEDURE IF EXISTS dba_admin.sp_aplicar;
DELIMITER $$
CREATE PROCEDURE dba_admin.sp_aplicar(
    IN p_descripcion VARCHAR(200),
    IN p_pendiente   TEXT,      -- SELECT que devuelve 1 si falta aplicarlo
    IN p_instruccion TEXT       -- ALTER / CREATE / DROP a ejecutar
)
BEGIN
    SET @pendiente = 0;
    SET @q = CONCAT('SELECT (', p_pendiente, ') INTO @pendiente');
    PREPARE s FROM @q; EXECUTE s; DEALLOCATE PREPARE s;

    IF @pendiente = 1 THEN
        SET @q = p_instruccion;
        PREPARE s FROM @q; EXECUTE s; DEALLOCATE PREPARE s;
        INSERT INTO dba_admin.cambios_aplicados (descripcion, resultado)
        VALUES (p_descripcion, 'APLICADO');
        SELECT p_descripcion AS cambio, 'APLICADO' AS resultado;
    ELSE
        SELECT p_descripcion AS cambio, 'YA ESTABA' AS resultado;
    END IF;
END$$
DELIMITER ;

USE trazo_prod;

-- -----------------------------------------------------
-- 1. Revisiones previas (todas deben dar 0)
-- -----------------------------------------------------
SELECT 'usuarios con id_org nulo' AS revision, COUNT(*) AS problemas FROM usuarios WHERE id_org IS NULL
UNION ALL SELECT 'usuarios con correo nulo', COUNT(*) FROM usuarios WHERE correo IS NULL
UNION ALL SELECT 'correos repetidos', COUNT(*) FROM (SELECT correo FROM usuarios GROUP BY correo HAVING COUNT(*) > 1) d
UNION ALL SELECT 'proyectos con id_org nulo', COUNT(*) FROM proyectos WHERE id_org IS NULL
UNION ALL SELECT 'issues sin proyecto o autor', COUNT(*) FROM issues WHERE id_proyecto IS NULL OR id_autor IS NULL
UNION ALL SELECT 'comentarios sin issue o usuario', COUNT(*) FROM comentarios WHERE id_issue IS NULL OR id_usuario IS NULL
UNION ALL SELECT 'estados fuera de catalogo', COUNT(*) FROM issues WHERE estado NOT IN ('abierto', 'en progreso', 'cerrado')
UNION ALL SELECT 'prioridades fuera de catalogo', COUNT(*) FROM issues WHERE prioridad NOT IN ('baja', 'media', 'alta', 'crítica')
UNION ALL SELECT 'roles fuera de catalogo', COUNT(*) FROM usuarios WHERE rol NOT IN ('desarrollador', 'mantenedor', 'invitado')
UNION ALL SELECT 'planes fuera de catalogo', COUNT(*) FROM organizaciones WHERE plan NOT IN ('gratis', 'equipo', 'empresa')
UNION ALL SELECT 'visibilidades fuera de catalogo', COUNT(*) FROM proyectos WHERE visibilidad NOT IN ('privado', 'interno', 'público');

-- -----------------------------------------------------
-- 2. Columnas obligatorias (NOT NULL)
-- -----------------------------------------------------
-- Una llave foranea acepta NULL: sin NOT NULL podria existir
-- un comentario sin issue o un usuario sin organizacion.
-- issues.id_asignado se deja NULL: un issue puede no tener responsable.
CALL dba_admin.sp_aplicar('usuarios: id_org y correo NOT NULL',
  "SELECT COUNT(*) > 0 FROM information_schema.COLUMNS WHERE table_schema='trazo_prod' AND table_name='usuarios' AND column_name IN ('id_org','correo') AND is_nullable='YES'",
  "ALTER TABLE trazo_prod.usuarios MODIFY id_org INT NOT NULL, MODIFY correo VARCHAR(120) NOT NULL");

CALL dba_admin.sp_aplicar('proyectos: id_org NOT NULL',
  "SELECT COUNT(*) > 0 FROM information_schema.COLUMNS WHERE table_schema='trazo_prod' AND table_name='proyectos' AND column_name='id_org' AND is_nullable='YES'",
  "ALTER TABLE trazo_prod.proyectos MODIFY id_org INT NOT NULL");

CALL dba_admin.sp_aplicar('issues: id_proyecto e id_autor NOT NULL',
  "SELECT COUNT(*) > 0 FROM information_schema.COLUMNS WHERE table_schema='trazo_prod' AND table_name='issues' AND column_name IN ('id_proyecto','id_autor') AND is_nullable='YES'",
  "ALTER TABLE trazo_prod.issues MODIFY id_proyecto INT NOT NULL, MODIFY id_autor INT NOT NULL");

-- Ademas, id_comentario pasa a AUTO_INCREMENT: los nuevos comentarios
-- continuan en 550001 y nunca reutilizan los id perdidos.
CALL dba_admin.sp_aplicar('comentarios: id_issue e id_usuario NOT NULL',
  "SELECT COUNT(*) > 0 FROM information_schema.COLUMNS WHERE table_schema='trazo_prod' AND table_name='comentarios' AND column_name IN ('id_issue','id_usuario') AND is_nullable='YES'",
  "ALTER TABLE trazo_prod.comentarios MODIFY id_issue INT NOT NULL, MODIFY id_usuario INT NOT NULL");

-- (va en una instruccion aparte: MySQL no permite cambiar columnas con
--  llave foranea en el mismo ALTER que agrega AUTO_INCREMENT, error 1832)
CALL dba_admin.sp_aplicar('comentarios: id_comentario AUTO_INCREMENT',
  "SELECT COUNT(*) > 0 FROM information_schema.COLUMNS WHERE table_schema='trazo_prod' AND table_name='comentarios' AND column_name='id_comentario' AND extra NOT LIKE '%auto_increment%'",
  "ALTER TABLE trazo_prod.comentarios MODIFY id_comentario INT NOT NULL AUTO_INCREMENT");

-- -----------------------------------------------------
-- 3. Correo unico
-- -----------------------------------------------------
CALL dba_admin.sp_aplicar('usuarios: correo UNIQUE',
  "SELECT COUNT(*) = 0 FROM information_schema.TABLE_CONSTRAINTS WHERE table_schema='trazo_prod' AND constraint_name='uq_usuarios_correo'",
  "ALTER TABLE trazo_prod.usuarios ADD CONSTRAINT uq_usuarios_correo UNIQUE (correo)");

-- -----------------------------------------------------
-- 4. Catalogos validados con CHECK (MySQL 8.0.16+)
-- -----------------------------------------------------
-- Se usa CHECK en lugar de cambiar el tipo de columna a ENUM:
-- la aplicacion no cambia, pero ya no se aceptan valores inventados.
CALL dba_admin.sp_aplicar('issues: CHECK de estado',
  "SELECT COUNT(*) = 0 FROM information_schema.CHECK_CONSTRAINTS WHERE constraint_schema='trazo_prod' AND constraint_name='chk_issues_estado'",
  "ALTER TABLE trazo_prod.issues ADD CONSTRAINT chk_issues_estado CHECK (estado IN ('abierto','en progreso','cerrado'))");

CALL dba_admin.sp_aplicar('issues: CHECK de prioridad',
  "SELECT COUNT(*) = 0 FROM information_schema.CHECK_CONSTRAINTS WHERE constraint_schema='trazo_prod' AND constraint_name='chk_issues_prioridad'",
  "ALTER TABLE trazo_prod.issues ADD CONSTRAINT chk_issues_prioridad CHECK (prioridad IN ('baja','media','alta','crítica'))");

CALL dba_admin.sp_aplicar('usuarios: CHECK de rol',
  "SELECT COUNT(*) = 0 FROM information_schema.CHECK_CONSTRAINTS WHERE constraint_schema='trazo_prod' AND constraint_name='chk_usuarios_rol'",
  "ALTER TABLE trazo_prod.usuarios ADD CONSTRAINT chk_usuarios_rol CHECK (rol IN ('desarrollador','mantenedor','invitado'))");

CALL dba_admin.sp_aplicar('organizaciones: CHECK de plan',
  "SELECT COUNT(*) = 0 FROM information_schema.CHECK_CONSTRAINTS WHERE constraint_schema='trazo_prod' AND constraint_name='chk_org_plan'",
  "ALTER TABLE trazo_prod.organizaciones ADD CONSTRAINT chk_org_plan CHECK (plan IN ('gratis','equipo','empresa'))");

CALL dba_admin.sp_aplicar('proyectos: CHECK de visibilidad',
  "SELECT COUNT(*) = 0 FROM information_schema.CHECK_CONSTRAINTS WHERE constraint_schema='trazo_prod' AND constraint_name='chk_proy_visibilidad'",
  "ALTER TABLE trazo_prod.proyectos ADD CONSTRAINT chk_proy_visibilidad CHECK (visibilidad IN ('privado','interno','público'))");

-- -----------------------------------------------------
-- 5. Pruebas: las restricciones rechazan datos invalidos
-- -----------------------------------------------------
-- Se ejecutan dentro de un procedimiento que atrapa el error
-- esperado, para que el script no se detenga.
DROP PROCEDURE IF EXISTS dba_admin.sp_probar_rechazo;
DELIMITER $$
CREATE PROCEDURE dba_admin.sp_probar_rechazo(IN p_prueba VARCHAR(100), IN p_sql TEXT)
BEGIN
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 @codigo = MYSQL_ERRNO, @mensaje = MESSAGE_TEXT;
        SET @rechazado = 1;
    END;
    SET @rechazado = 0, @codigo = NULL, @mensaje = NULL;
    START TRANSACTION;
    SET @q = p_sql;
    PREPARE s FROM @q; EXECUTE s; DEALLOCATE PREPARE s;
    ROLLBACK;
    SELECT p_prueba AS prueba,
           IF(@rechazado = 1, 'RECHAZADO (correcto)', 'ACEPTADO (revisar)') AS resultado,
           @codigo AS error, @mensaje AS mensaje;
END$$
DELIMITER ;

CALL dba_admin.sp_probar_rechazo('Estado inventado en issues',
  "INSERT INTO trazo_prod.issues (id_proyecto, id_autor, titulo, estado, prioridad, creado) VALUES (1, 1, 'prueba', 'pendiente', 'baja', NOW())");
CALL dba_admin.sp_probar_rechazo('Correo repetido en usuarios',
  "INSERT INTO trazo_prod.usuarios (id_org, nombre, correo, rol) VALUES (1, 'Prueba', 'usuario1@correo.mx', 'invitado')");
CALL dba_admin.sp_probar_rechazo('Comentario sin issue',
  "INSERT INTO trazo_prod.comentarios (id_issue, id_usuario, texto, creado) VALUES (NULL, 1, 'prueba', NOW())");
CALL dba_admin.sp_probar_rechazo('Comentario de un issue inexistente',
  "INSERT INTO trazo_prod.comentarios (id_issue, id_usuario, texto, creado) VALUES (999999, 1, 'prueba', NOW())");

-- -----------------------------------------------------
-- 6. Resultado final por tabla
-- -----------------------------------------------------
SELECT t.table_name AS tabla,
       MAX(c.constraint_type = 'PRIMARY KEY') AS tiene_pk,
       SUM(c.constraint_type = 'FOREIGN KEY') AS llaves_foraneas,
       SUM(c.constraint_type = 'UNIQUE')      AS unicos,
       SUM(c.constraint_type = 'CHECK')       AS checks
FROM information_schema.TABLES t
LEFT JOIN information_schema.TABLE_CONSTRAINTS c
       ON c.table_schema = t.table_schema AND c.table_name = t.table_name
WHERE t.table_schema = 'trazo_prod' AND t.table_type = 'BASE TABLE'
GROUP BY t.table_name
ORDER BY t.table_name;

-- Nota: issue_etiquetas_original (300,000 filas con duplicados) se
-- conserva como respaldo de la limpieza. Cuando el profesor revise la
-- evidencia, se puede borrar con: DROP TABLE trazo_prod.issue_etiquetas_original;
