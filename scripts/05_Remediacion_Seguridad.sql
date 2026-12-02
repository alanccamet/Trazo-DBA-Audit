-- =====================================================
-- REMEDIACION - PERMISOS DEL USUARIO TRAZO
-- =====================================================

-- Quitamos los privilegios administrativos
REVOKE ALL PRIVILEGES, GRANT OPTION
FROM 'trazo'@'localhost';

-- Permitimos las operaciones normales de la aplicacion
-- solamente sobre la base de produccion
GRANT SELECT, INSERT, UPDATE, DELETE
ON trazo_prod.*
TO 'trazo'@'localhost';

-- Verificamos los permisos finales
SHOW GRANTS FOR 'trazo'@'localhost';