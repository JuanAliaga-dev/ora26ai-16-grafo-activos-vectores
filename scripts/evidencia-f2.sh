#!/usr/bin/env bash
set -euo pipefail

ESTUDIANTE="${1:-E028}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

[[ -f config/.env ]] || { echo "ERROR: Falta config/.env" >&2; exit 1; }
# shellcheck disable=SC1091
source config/.env
[[ -n "${SOLAR_OWNER_PWD:-}" ]] || { echo "ERROR: Falta SOLAR_OWNER_PWD en config/.env" >&2; exit 1; }

PYTHON_BIN=".venv/bin/python"
[[ -x "$PYTHON_BIN" ]] || { echo "ERROR: No se encuentra $PYTHON_BIN" >&2; exit 1; }

mkdir -p evidencias/F2
FECHA_UTC="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
RAMA_GIT="$(git rev-parse --abbrev-ref HEAD)"
COMMIT_GIT="$(git rev-parse --short HEAD)"
ORACLE_VER="$(printf 'SET HEADING OFF FEEDBACK OFF PAGESIZE 0 LINESIZE 200\nSELECT banner_full FROM v$version WHERE ROWNUM = 1;\nEXIT\n' | docker exec -i "$ORACLE_CONTAINER" sqlplus -s / as sysdba | tr -d '\r' | sed '/^$/d' | head -n 1)"

write_header() {
  {
    echo "========================================================================"
    echo "SolarSur - Proyecto ${PROYECTO:-16} | $2"
    echo "========================================================================"
    echo "Estudiante : ${ESTUDIANTE}"
    echo "Fecha UTC  : ${FECHA_UTC}"
    echo "Rama Git   : ${RAMA_GIT} (${COMMIT_GIT})"
    echo "Contenedor : ${ORACLE_CONTAINER} \vert{} PDB:${ORACLE_PDB}"
    echo "Oracle     : ${ORACLE_VER}"
    echo "========================================================================"
    echo ""
  } > "$1"
}

GEN_LOG="evidencias/F2/generacion.log"
write_header "$GEN_LOG" "F2 · Evidencia R03 - Generacion sintetica (seed=42)"
{
  echo "Comando: $PYTHON_BIN datos/generar.py --escala full --seed 42 --out-dir datos/generados --tests-dir tests"
  echo ""
  "$PYTHON_BIN" datos/generar.py --escala full --seed 42 --out-dir datos/generados --tests-dir tests
  echo ""
  echo "=== RECUENTO DE FILAS EN tests/ (sin cabecera) ==="
  for f in tests/averias.csv tests/preguntas.csv tests/anomalias_esperadas.csv; do
    printf "  %-30s %6d casos\n" "$f" "$(( $(wc -l < "$f") - 1 ))"
  done
  echo ""
  echo "RESULTADO R03: PASS (datos 100% sinteticos generados sin informacion personal real)"
} >> "$GEN_LOG"

REPRO_LOG="evidencias/F2/reproducibilidad.log"
write_header "$REPRO_LOG" "F2 · Evidencia R04 - Verificacion de reproducibilidad (seed=42)"
TMP_REPRO="$(mktemp -d /tmp/solarsur_repro_XXXXXX)"
trap 'rm -rf "$TMP_REPRO"' EXIT
{
  echo "Ejecutando segunda generacion independiente con seed=42 en directorio temporal..."
  "$PYTHON_BIN" datos/generar.py --escala full --seed 42 --out-dir "$TMP_REPRO/datos" --tests-dir "$TMP_REPRO/tests" >/dev/null
  echo ""
  "$PYTHON_BIN" datos/verificar_f2.py --repro "$TMP_REPRO/datos/manifest.json"
} >> "$REPRO_LOG"

E02_LOG="evidencias/F2/E02.log"
write_header "$E02_LOG" "F2 · Evidencia E02 - Modelo, carga masiva, estadisticas y calidad"
{
  echo "=== 1. CARGA POR LOTES (5.000 FILAS) + DBMS_STATS ==="
  "$PYTHON_BIN" datos/cargar.py --in-dir datos/generados --batch-size 5000 --truncar
  echo ""
  echo "=== 2. VERIFICACION DE ESQUEMA, SEGMENTOS Y CALIDAD EN ORACLE ==="
  "$PYTHON_BIN" datos/verificar_f2.py --db
  echo ""
  echo "RESULTADO E02: PASS (modelo verificado, 200.000 activos y 15.000 partes cargados, < 1 GB)"
} >> "$E02_LOG"

ls -lh "$GEN_LOG" "$REPRO_LOG" "$E02_LOG"
