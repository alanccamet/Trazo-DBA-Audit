@echo off
REM =====================================================
REM TRAZO - Prueba de restauracion (DRP) en Windows
REM =====================================================
REM Restaura el ULTIMO respaldo completo y el ULTIMO incremental en una
REM base APARTE: trazo_restaurada. Nunca toca trazo_prod.
REM OJO: no usar trazo_antes.sql, trazo_despues.sql ni 00_respaldo_antes.sql:
REM traen "USE trazo_prod" y sobrescribirian produccion.
setlocal
set "MYSQL_BIN=C:\Program Files\MySQL\MySQL Server 8.0\bin"
set "DESTINO=C:\Proyecto_Trazo\Respaldos"

set "COMPLETO="
for /f "delims=" %%f in ('dir /b /o-d "%DESTINO%\trazo_prod_completo_*.sql" 2^>nul') do if not defined COMPLETO set "COMPLETO=%DESTINO%\%%f"
set "INCREMENTAL="
for /f "delims=" %%f in ('dir /b /o-d "%DESTINO%\trazo_prod_incremental_*.sql" 2^>nul') do if not defined INCREMENTAL set "INCREMENTAL=%DESTINO%\%%f"

if not defined COMPLETO (
  echo No hay respaldo completo. Ejecuten primero respaldo_completo.bat
  pause
  exit /b 1
)
findstr /b /c:"USE `trazo_prod`" "%COMPLETO%" >nul && (
  echo ALTO: el archivo trae USE trazo_prod; restaurarlo sobrescribiria produccion.
  pause
  exit /b 1
)

echo Inicio: %TIME%
set "INICIO=%TIME%"
"%MYSQL_BIN%\mysql.exe" --login-path=respaldo -e "DROP DATABASE IF EXISTS trazo_restaurada; CREATE DATABASE trazo_restaurada;"
echo Restaurando: %COMPLETO%
"%MYSQL_BIN%\mysql.exe" --login-path=respaldo trazo_restaurada < "%COMPLETO%"
if errorlevel 1 (
  echo FALLO la restauracion del respaldo completo
  pause
  exit /b 1
)
if defined INCREMENTAL (
  echo Aplicando:   %INCREMENTAL%
  "%MYSQL_BIN%\mysql.exe" --login-path=respaldo trazo_restaurada < "%INCREMENTAL%"
)
echo.
echo Inicio: %INICIO%
echo Fin:    %TIME%
echo La diferencia entre Inicio y Fin es el RTO medido.
echo Ahora ejecuten C06_U4_Prueba_Restauracion.sql en Workbench.
endlocal
pause
