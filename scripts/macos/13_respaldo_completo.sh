#!/bin/bash
# =====================================================
# TRAZO - Respaldo COMPLETO de trazo_prod (macOS)
# =====================================================
# Diferencias con trazo_antes.sql / trazo_despues.sql:
#  * NO usa --databases: el archivo no trae "USE trazo_prod", asi que
#    se puede restaurar en otra base (trazo_restaurada) sin tocar produccion.
#  * Registra en la bitacora el tamaño REAL y el codigo de salida.
# Requisito (una sola vez):
#   mysql_config_editor set --login-path=respaldo --user=root --password

export PATH="/usr/local/mysql/bin:$PATH"
DESTINO="$HOME/Desktop/Proyecto_Trazo/Respaldos"
mkdir -p "$DESTINO"
ARCHIVO="$DESTINO/trazo_prod_completo_$(date +%Y%m%d_%H%M).sql"

mysqldump --login-path=respaldo --single-transaction --routines --events --triggers \
  --set-gtid-purged=OFF trazo_prod > "$ARCHIVO"
CODIGO=$?
BYTES=$(wc -c < "$ARCHIVO" | tr -d ' ')

mysql --login-path=respaldo -e "CALL trazo_prod.sp_registrar_respaldo('completo', '$ARCHIVO', $BYTES, $CODIGO, 'mysqldump completo de trazo_prod');"

echo "Archivo: $ARCHIVO"
echo "Tamaño:  $(ls -lh "$ARCHIVO" | awk '{print $5}')  ($BYTES bytes)"
echo "Codigo:  $CODIGO  (0 = correcto)"
tail -n 1 "$ARCHIVO"
