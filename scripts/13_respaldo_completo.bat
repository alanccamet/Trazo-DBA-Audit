@echo off
REM =====================================================
REM TRAZO - Respaldo COMPLETO de trazo_prod (Windows)
REM =====================================================
REM No usa --databases: el archivo NO trae "USE trazo_prod", asi que
REM se puede restaurar en otra base sin tocar produccion.
REM Registra en la bitacora el tamano REAL y el codigo de salida.
REM Requisito (una sola vez, en cmd dentro de la carpeta bin de MySQL):
REM   mysql_config_editor set --login-path=respaldo --user=root --password
setlocal
set "MYSQL_BIN=C:\Program Files\MySQL\MySQL Server 8.0\bin"
set "DESTINO=C:\Proyecto_Trazo\Respaldos"
if not exist "%DESTINO%" mkdir "%DESTINO%"

for /f %%i in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmm"') do set "FECHA=%%i"
set "ARCHIVO=%DESTINO%\trazo_prod_completo_%FECHA%.sql"

echo Generando respaldo completo, espere...
"%MYSQL_BIN%\mysqldump.exe" --login-path=respaldo --single-transaction --routines --events --triggers --set-gtid-purged=OFF trazo_prod > "%ARCHIVO%"
set "CODIGO=%ERRORLEVEL%"

set "BYTES=0"
for %%A in ("%ARCHIVO%") do set "BYTES=%%~zA"
set "RUTA=%ARCHIVO:\=/%"

"%MYSQL_BIN%\mysql.exe" --login-path=respaldo -e "CALL trazo_prod.sp_registrar_respaldo('completo', '%RUTA%', %BYTES%, %CODIGO%, 'mysqldump completo de trazo_prod');"

echo.
echo Archivo: %ARCHIVO%
echo Bytes:   %BYTES%
echo Codigo:  %CODIGO%  (0 = correcto)
endlocal
pause
