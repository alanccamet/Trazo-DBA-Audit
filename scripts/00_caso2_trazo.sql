-- ============================================================================
-- Proyecto Final · Propuesta 2 · Caso 2
-- Base de datos heredada: Trazo (plataforma de gestión de proyectos)
-- Administración de Bases de Datos · FES Acatlán, UNAM
--
-- Ejecuta este script COMPLETO en MySQL 8.0 o superior.
-- En MySQL Workbench: File > Open SQL Script, y ejecuta todo con el rayo.
-- Tiempo aproximado: 1 a 3 minutos.
-- ============================================================================

SET NAMES utf8mb4;
SET SQL_SAFE_UPDATES = 0;
SET GLOBAL event_scheduler = ON;

DROP DATABASE IF EXISTS trazo_prod;
DROP DATABASE IF EXISTS trazo_replica;
CREATE DATABASE trazo_prod;
USE trazo_prod;

-- Tabla auxiliar para generar datos de prueba (se elimina al final)
CREATE TABLE tmp_digitos (d INT);
INSERT INTO tmp_digitos VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9);
CREATE TABLE tmp_numeros (n INT PRIMARY KEY);
INSERT INTO tmp_numeros
SELECT a.d + b.d*10 + c.d*100 + d.d*1000 + e.d*10000 + f.d*100000 + 1
FROM tmp_digitos a, tmp_digitos b, tmp_digitos c, tmp_digitos d, tmp_digitos e, tmp_digitos f;

-- ----------------------------------------------------------------------------
-- Tablas
-- ----------------------------------------------------------------------------
CREATE TABLE organizaciones (
    id_org     INT AUTO_INCREMENT PRIMARY KEY,
    nombre     VARCHAR(120),
    plan       VARCHAR(20),
    alta       DATE
);

CREATE TABLE usuarios (
    id_usuario  INT AUTO_INCREMENT PRIMARY KEY,
    id_org      INT,
    nombre      VARCHAR(100),
    correo      VARCHAR(120),
    rol         VARCHAR(20),
    ultimo_acceso DATETIME
);

CREATE TABLE proyectos (
    id_proyecto INT AUTO_INCREMENT PRIMARY KEY,
    id_org      INT,
    nombre      VARCHAR(120),
    visibilidad VARCHAR(10),
    creado      DATETIME
);

CREATE TABLE issues (
    id_issue    INT AUTO_INCREMENT PRIMARY KEY,
    id_proyecto INT,
    id_autor    INT,
    id_asignado INT,
    titulo      VARCHAR(200),
    descripcion TEXT,
    estado      VARCHAR(20),
    prioridad   VARCHAR(10),
    creado      DATETIME,
    cerrado     DATETIME
);

-- Comentarios de los issues
CREATE TABLE comentarios (
    id_comentario INT,
    id_issue      INT,
    id_usuario    INT,
    texto         TEXT,
    creado        DATETIME
);

CREATE TABLE etiquetas (
    id_etiqueta INT AUTO_INCREMENT PRIMARY KEY,
    nombre      VARCHAR(40),
    color       VARCHAR(7)
);

CREATE TABLE issue_etiquetas (
    id_issue    INT,
    id_etiqueta INT
);

CREATE TABLE bitacora_respaldos (
    id         INT AUTO_INCREMENT PRIMARY KEY,
    fecha      DATETIME,
    metodo     VARCHAR(30),
    destino    VARCHAR(200),
    tamano_mb  DECIMAL(10,2),
    resultado  VARCHAR(30)
);

CREATE TABLE bitacora_replica (
    id            INT AUTO_INCREMENT PRIMARY KEY,
    fecha         DATETIME,
    filas_copiadas INT,
    resultado     VARCHAR(100)
);

-- ----------------------------------------------------------------------------
-- Datos
-- ----------------------------------------------------------------------------
INSERT INTO organizaciones (nombre, plan, alta)
SELECT CONCAT(ELT(1+MOD(n,10),'Software','Sistemas','Tecnologías','Digital','Labs','Soluciones','Data','Cloud','Apps','Dev'),
              ' ', ELT(1+MOD(n*7,12),'Azteca','Norte','Pacífico','Bajío','Sur','Centro','Maya','Sierra','Golfo','Valle','Puerto','Lago'),
              ' ', n),
       ELT(1+MOD(n,3),'gratis','equipo','empresa'),
       '2021-01-01' + INTERVAL MOD(n*97, 1700) DAY
FROM tmp_numeros WHERE n <= 60;

INSERT INTO usuarios (id_org, nombre, correo, rol, ultimo_acceso)
SELECT 1 + MOD(n, 60),
       CONCAT(ELT(1+MOD(n*7,12),'Ana','Luis','Sofía','Diego','Valeria','Jorge','Camila','Andrés','Daniela','Iván','Regina','Pablo'),
              ' ', ELT(1+MOD(n*11,10),'García','Hernández','López','Martínez','Pérez','Sánchez','Ramírez','Torres','Flores','Rivera')),
       CONCAT('usuario', n, '@correo.mx'),
       ELT(1+MOD(n,4),'desarrollador','desarrollador','mantenedor','invitado'),
       '2026-10-01' + INTERVAL MOD(n*13, 20) DAY + INTERVAL MOD(n*7, 1440) MINUTE
FROM tmp_numeros WHERE n <= 6000;

INSERT INTO proyectos (id_org, nombre, visibilidad, creado)
SELECT 1 + MOD(n, 60),
       CONCAT(ELT(1+MOD(n,8),'api','portal','app-movil','backend','facturación','inventario','reportes','pagos'), '-', n),
       ELT(1+MOD(n,3),'privado','interno','público'),
       '2022-01-01' + INTERVAL MOD(n*29, 1500) DAY
FROM tmp_numeros WHERE n <= 900;

INSERT INTO issues (id_proyecto, id_autor, id_asignado, titulo, descripcion, estado, prioridad, creado, cerrado)
SELECT 1 + MOD(n*7, 900),
       1 + MOD(n*13, 6000),
       1 + MOD(n*17, 6000),
       CONCAT(ELT(1+MOD(n,8),'Error al guardar','Mejorar rendimiento de','Agregar validación en','Falla intermitente en',
                              'Actualizar dependencias de','Rediseñar pantalla de','Documentar','Pruebas para'),
              ' ', ELT(1+MOD(n*3,6),'login','carrito','reporte mensual','API de pagos','perfil','búsqueda')),
       'Descripción detallada del issue reportado por el equipo.',
       ELT(1+MOD(n,5),'abierto','en progreso','cerrado','cerrado','cerrado'),
       ELT(1+MOD(n*3,4),'baja','media','alta','crítica'),
       '2025-01-01 08:00:00' + INTERVAL MOD(n*23, 655) DAY + INTERVAL MOD(n*7, 600) MINUTE,
       IF(MOD(n,5) >= 2, '2025-01-01 08:00:00' + INTERVAL MOD(n*23, 655) + 1 + MOD(n, 20) DAY, NULL)
FROM tmp_numeros WHERE n <= 220000;

INSERT INTO comentarios (id_comentario, id_issue, id_usuario, texto, creado)
SELECT n,
       1 + MOD(n*7, 220000),
       1 + MOD(n*19, 6000),
       ELT(1+MOD(n,6),'Lo reviso hoy.','Ya quedó en la rama de desarrollo.','No logro reproducirlo, ¿más detalle?',
                      'Listo para revisión.','Esto también afecta a producción.','Cerrando, ya se liberó.'),
       '2025-01-02 09:00:00' + INTERVAL MOD(n*31, 659) DAY + INTERVAL MOD(n*11, 600) MINUTE
FROM tmp_numeros WHERE n <= 550000;

INSERT INTO etiquetas (nombre, color) VALUES
('bug','#d73a4a'),('mejora','#a2eeef'),('documentación','#0075ca'),('urgente','#b60205'),
('frontend','#fbca04'),('backend','#5319e7'),('seguridad','#e99695'),('deuda técnica','#c5def5');

INSERT INTO issue_etiquetas (id_issue, id_etiqueta)
SELECT 1 + MOD(n, 220000), 1 + MOD(n*3, 8) FROM tmp_numeros WHERE n <= 300000;

-- Registros de respaldos (script de cron que corre cada noche)
INSERT INTO bitacora_respaldos (fecha, metodo, destino, tamano_mb, resultado)
SELECT '2026-04-01 03:00:00' + INTERVAL n-1 DAY,
       'mysqldump',
       CONCAT('/backups/trazo_', DATE_FORMAT('2026-04-01' + INTERVAL n-1 DAY, '%Y%m%d'), '.sql.gz'),
       IF(n <= 45, ROUND(380 + n*1.7, 2), 0.00),
       'OK'
FROM tmp_numeros WHERE n <= 201;

INSERT INTO bitacora_respaldos (fecha, metodo, destino, tamano_mb, resultado)
SELECT '2026-04-05 04:00:00' + INTERVAL (n-1)*7 DAY, 'snapshot de disco', '/mnt/snapshots/', NULL, 'NO CONFIGURADO'
FROM tmp_numeros WHERE n <= 29;

-- ----------------------------------------------------------------------------
-- "Réplica": base secundaria que se sincroniza con una tarea programada
-- ----------------------------------------------------------------------------
CREATE DATABASE trazo_replica;
CREATE TABLE trazo_replica.issues      AS SELECT * FROM trazo_prod.issues      WHERE creado < '2026-10-01';
CREATE TABLE trazo_replica.comentarios AS SELECT * FROM trazo_prod.comentarios WHERE creado < '2026-10-01';
CREATE TABLE trazo_replica.proyectos   AS SELECT * FROM trazo_prod.proyectos;
CREATE TABLE trazo_replica.usuarios    AS SELECT * FROM trazo_prod.usuarios;

INSERT INTO bitacora_replica (fecha, filas_copiadas, resultado)
SELECT '2026-09-01 00:30:00' + INTERVAL n-1 DAY,
       IF(n <= 30, 1800 + MOD(n*37, 400), 0),
       IF(n <= 30, 'OK', 'ERROR 1045: Access denied for user ''replicador''')
FROM tmp_numeros WHERE n <= 54;

DELIMITER $$
CREATE PROCEDURE sp_respaldo_nocturno()
BEGIN
    -- El dump se ejecuta desde cron en el servidor; aquí solo se registra
    INSERT INTO bitacora_respaldos (fecha, metodo, destino, tamano_mb, resultado)
    VALUES (NOW(), 'mysqldump', CONCAT('/backups/trazo_', DATE_FORMAT(NOW(),'%Y%m%d'), '.sql.gz'), 0, 'OK');
END$$

CREATE EVENT ev_respaldo_nocturno
ON SCHEDULE EVERY 1 DAY STARTS (CURRENT_DATE + INTERVAL 1 DAY + INTERVAL 3 HOUR)
DO CALL sp_respaldo_nocturno()$$
DELIMITER ;

-- ----------------------------------------------------------------------------
-- Incidente del 23 de octubre de 2026, 23:40 h. El administrador, creyendo
-- estar conectado a la réplica, limpió la tabla de comentarios.
-- ----------------------------------------------------------------------------
TRUNCATE TABLE trazo_prod.comentarios;

-- ----------------------------------------------------------------------------
-- Cuentas
-- ----------------------------------------------------------------------------
DROP USER IF EXISTS 'trazo'@'localhost';
CREATE USER 'trazo'@'localhost' IDENTIFIED BY '<CAMBIAR_PASSWORD>';
GRANT ALL PRIVILEGES ON *.* TO 'trazo'@'localhost' WITH GRANT OPTION;

DROP USER IF EXISTS 'replicador'@'localhost';
CREATE USER 'replicador'@'localhost' IDENTIFIED BY '<CAMBIAR_PASSWORD>';
-- (sin privilegios asignados)

DROP TABLE tmp_numeros;
DROP TABLE tmp_digitos;

SELECT 'Base trazo_prod instalada correctamente' AS mensaje;
