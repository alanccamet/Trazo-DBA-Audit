#!/bin/bash
# =====================================================
# TRAZO - Respaldo INCREMENTAL (macOS)
# =====================================================
# Respalda solo las filas de issues, comentarios y proyectos creadas
# desde el ultimo respaldo OK registrado por el mecanismo nuevo.
# Se restaura DESPUES del ultimo completo (usa REPLACE, no duplica).
# Limitacion: no captura modificaciones ni borrados; para eso
# esta el binlog (log_bin = ON).

export PATH="/usr/local/mysql/bin:$PATH"
DESTINO="$HOME/Desktop/Proyecto_Trazo/Respaldos"
mkdir -p "$DESTINO"
ARCHIVO="$DESTINO/trazo_prod_incremental_$(date +%Y%m%d_%H%M).sql"

DESDE=$(mysql --login-path=respaldo -N -e "SELECT COALESCE(MAX(fecha), '2000-01-01 00:00:00') FROM trazo_prod.bitacora_respaldos WHERE metodo = 'mysqldump' AND resultado = 'OK' AND tipo IS NOT NULL AND tamano_mb > 0")
echo "Respaldando filas creadas desde: $DESDE"

mysqldump --login-path=respaldo --single-transaction --no-create-info --replace --skip-triggers \
  --set-gtid-purged=OFF --where="creado >= '$DESDE'" trazo_prod issues comentarios proyectos > "$ARCHIVO"
CODIGO=$?
BYTES=$(wc -c < "$ARCHIVO" | tr -d ' ')

mysql --login-path=respaldo -e "CALL trazo_prod.sp_registrar_respaldo('incremental', '$ARCHIVO', $BYTES, $CODIGO, 'filas creadas desde $DESDE');"

echo "Archivo: $ARCHIVO  ($BYTES bytes)  Codigo: $CODIGO"
