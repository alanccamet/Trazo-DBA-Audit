#!/bin/bash
# =====================================================
# TRAZO - Prueba de restauracion (DRP) en macOS
# =====================================================
# Restaura el ULTIMO respaldo completo y, si existe, el ultimo
# incremental, en una base APARTE: trazo_restaurada.
# Nunca toca trazo_prod. Mide el tiempo total (RTO medido).
# OJO: no usar trazo_antes.sql ni trazo_despues.sql aqui: esos
# archivos traen "USE trazo_prod" y sobrescribirian produccion.

export PATH="/usr/local/mysql/bin:$PATH"
DESTINO="$HOME/Desktop/Proyecto_Trazo/Respaldos"
COMPLETO=$(ls -t "$DESTINO"/trazo_prod_completo_*.sql 2>/dev/null | head -n 1)
INCREMENTAL=$(ls -t "$DESTINO"/trazo_prod_incremental_*.sql 2>/dev/null | head -n 1)

if [ -z "$COMPLETO" ]; then
  echo "No hay respaldo completo. Ejecuten primero ./respaldo_completo.sh"; exit 1
fi
if grep -q -m1 '^USE `trazo_prod`' "$COMPLETO"; then
  echo "ALTO: $COMPLETO trae USE trazo_prod; restaurarlo sobrescribiria produccion."; exit 1
fi

INICIO=$(date +%s)
echo "Inicio:      $(date '+%H:%M:%S')"
mysql --login-path=respaldo -e "DROP DATABASE IF EXISTS trazo_restaurada; CREATE DATABASE trazo_restaurada;"
echo "Restaurando: $COMPLETO"
mysql --login-path=respaldo trazo_restaurada < "$COMPLETO" || { echo "FALLO la restauracion"; exit 1; }
if [ -n "$INCREMENTAL" ] && [ "$INCREMENTAL" -nt "$COMPLETO" ]; then
  echo "Aplicando:   $INCREMENTAL"
  mysql --login-path=respaldo trazo_restaurada < "$INCREMENTAL" || { echo "FALLO el incremental"; exit 1; }
fi
FIN=$(date +%s)
echo "Fin:         $(date '+%H:%M:%S')"
echo "RTO medido:  $((FIN - INICIO)) segundos"
echo "Ahora ejecuten C06_U4_Prueba_Restauracion.sql en Workbench."
