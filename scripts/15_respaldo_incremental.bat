@echo off
REM =====================================================
REM TRAZO - Respaldo INCREMENTAL (Windows)
REM =====================================================
REM Respalda solo las filas de issues, comentarios y proyectos creadas
REM desde el ultimo respaldo OK. Se restaura DESPUES del ultimo completo
REM (usa REPLACE, no duplica). No captura modificaciones ni borrados;
REM para eso esta el binlog.
setlocal
set "MYSQL_BIN=C:\Program Files\MySQL\MySQL Server 8.0\bin"
set "DESTINO=C:\Proyecto_Trazo\Respaldos"
if not exist "%DESTINO%" mkdir "%DESTINO%"

for /f %%i in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmm"') do set "FECHA=%%i"
set "ARCHIVO=%DESTINO%\trazo_prod_incremental_%FECHA%.sql"

echo SELECT COALESCE(MAX(fecha), '2000-01-01 00:00:00') FROM trazo_prod.bitacora_respaldos WHERE metodo = 'mysqldump' AND resultado = 'OK' AND tipo IS NOT NULL AND NOT tamano_mb = 0; > "%TEMP%\trazo_desde.sql"
"%MYSQL_BIN%\mysql.exe" --login-path=respaldo -N < "%TEMP%\trazo_desde.sql" > "%TEMP%\trazo_desde.txt"
set /p DESDE=<"%TEMP%\trazo_desde.txt"
echo Respaldando filas creadas desde: %DESDE%

"%MYSQL_BIN%\mysqldump.exe" --login-path=respaldo --single-transaction --no-create-info --replace --skip-triggers --set-gtid-purged=OFF --where="creado >= '%DESDE%'" trazo_prod issues comentarios proyectos > "%ARCHIVO%"
set "CODIGO=%ERRORLEVEL%"

set "BYTES=0"
for %%A in ("%ARCHIVO%") do set "BYTES=%%~zA"
set "RUTA=%ARCHIVO:\=/%"

"%MYSQL_BIN%\mysql.exe" --login-path=respaldo -e "CALL trazo_prod.sp_registrar_respaldo('incremental', '%RUTA%', %BYTES%, %CODIGO%, 'filas creadas desde %DESDE%');"

echo.
echo Archivo: %ARCHIVO%
echo Bytes:   %BYTES%
echo Codigo:  %CODIGO%  (0 = correcto)
endlocal
pause
