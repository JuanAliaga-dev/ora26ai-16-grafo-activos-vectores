#!/usr/bin/env python3
"""Verificaciones de reproducibilidad (R04) y calidad en Oracle (E02)."""

from __future__ import annotations

import argparse
import json
import os
import pathlib
import oracledb


def load_env(path: pathlib.Path) -> dict[str, str]:
    data: dict[str, str] = {}
    if not path.exists():
        return data
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        data[k.strip()] = v.strip().strip('"').strip("'")
    return data


def check_repro(manifest_b: pathlib.Path) -> None:
    m1 = json.loads(pathlib.Path("datos/generados/manifest.json").read_text(encoding="utf-8"))["checksums"]
    m2 = json.loads(manifest_b.read_text(encoding="utf-8"))["checksums"]
    assert m1.keys() == m2.keys(), "Conjunto de archivos distinto"
    diffs = 0
    print(f"{'ARCHIVO':<32} {'ESTADO':<8} SHA-256")
    print("-" * 108)
    for name in sorted(m1):
        ok = m1[name] == m2[name]
        if not ok:
            diffs += 1
        print(f"{name:<32} {'OK' if ok else 'DIFF':<8} {m1[name]}")
    if diffs:
        raise SystemExit(f"\nRESULTADO R04: FAIL ({diffs} archivos difieren)")
    print(f"\nRESULTADO R04: PASS ({len(m1)}/{len(m1)} archivos con hash SHA-256 identico)")


def check_db() -> None:
    root = pathlib.Path(__file__).resolve().parent.parent
    env = load_env(root / "config/.env")
    env.update(os.environ)
    dsn = f"127.0.0.1:{env.get('ORACLE_PORT', '1516')}/{env.get('ORACLE_PDB', 'IAPDB')}"
    pwd = env.get("SOLAR_OWNER_PWD")
    if not pwd:
        raise SystemExit("ERROR: Falta SOLAR_OWNER_PWD")

    with oracledb.connect(user="SOLAR_OWNER", password=pwd, dsn=dsn) as conn, conn.cursor() as cur:
        print("--- Tablas, tablespaces y estadisticas ---")
        cur.execute("""
            SELECT table_name, tablespace_name, row_movement, num_rows,
                   TO_CHAR(last_analyzed, 'YYYY-MM-DD HH24:MI:SS')
            FROM user_tables ORDER BY table_name
        """)
        for r in cur.fetchall():
            print(f"  {r[0]:<18} {r[1]:<12} row_mov={r[2]:<8} num_rows={str(r[3]):>8} analyzed={r[4]}")

        print("\n--- Indices existentes (linea base F5: solo PK/UK + LOB VECTOR) ---")
        cur.execute("SELECT index_name, table_name, uniqueness, tablespace_name FROM user_indexes ORDER BY table_name, index_name")
        for r in cur.fetchall():
            print(f"  {r[0]:<26} {r[1]:<16} {r[2]:<9} {r[3]}")

        print("\n--- Restricciones activas (ENABLED) por tipo ---")
        cur.execute("SELECT constraint_type, COUNT(*) FROM user_constraints WHERE status = 'ENABLED' GROUP BY constraint_type ORDER BY constraint_type")
        for r in cur.fetchall():
            print(f"  tipo={r[0]}  total={r[1]}")

        print("\n--- Distribucion de activos por tipo ---")
        cur.execute("""
            SELECT tipo, COUNT(*), ROUND(SUM(potencia_kw), 2)
            FROM ACTIVOS GROUP BY tipo
            ORDER BY CASE tipo WHEN 'PLANTA' THEN 1 WHEN 'INVERSOR' THEN 2 WHEN 'STRING' THEN 3 ELSE 4 END
        """)
        for r in cur.fetchall():
            print(f"  {r[0]:<10} {r[1]:>8} activos | {r[2]:>12.2f} kW")

        cur.execute("SELECT COUNT(*) FROM ACTIVOS WHERE tipo = 'PANEL' AND codigo_activo LIKE 'PNL-001-%'")
        plt001 = cur.fetchone()[0]
        print(f"\n--- Escenario limite PLT-001: {plt001} paneles (objetivo: 5000) ---")
        assert plt001 == 5000, f"PLT-001 tiene {plt001} paneles"

        print("\n--- Anomalias sembradas: huerfanos ---")
        cur.execute("""
            SELECT a.tipo, COUNT(*) FROM ACTIVOS a
            WHERE a.tipo <> 'PLANTA'
              AND NOT EXISTS (SELECT 1 FROM RELACIONES r WHERE r.id_destino = a.id_activo)
            GROUP BY a.tipo ORDER BY a.tipo
        """)
        huerf = cur.fetchall()
        for r in huerf:
            print(f"  {r[0]:<10} {r[1]} huerfanos")
        assert sum(r[1] for r in huerf) == 7, "Recuento de huerfanos inesperado"

        print("\n--- Anomalias sembradas: aristas de ciclo no jerarquicas ---")
        cur.execute("""
            SELECT r.tipo_relacion, ao.tipo, ad.tipo, COUNT(*)
            FROM RELACIONES r
            JOIN ACTIVOS ao ON ao.id_activo = r.id_origen
            JOIN ACTIVOS ad ON ad.id_activo = r.id_destino
            WHERE NOT (
                (r.tipo_relacion = 'PLANTA_INVERSOR' AND ao.tipo = 'PLANTA'   AND ad.tipo = 'INVERSOR') OR
                (r.tipo_relacion = 'INVERSOR_STRING' AND ao.tipo = 'INVERSOR' AND ad.tipo = 'STRING')   OR
                (r.tipo_relacion = 'STRING_PANEL'    AND ao.tipo = 'STRING'   AND ad.tipo = 'PANEL')
            )
            GROUP BY r.tipo_relacion, ao.tipo, ad.tipo ORDER BY r.tipo_relacion
        """)
        ciclos = cur.fetchall()
        for r in ciclos:
            print(f"  {r[0]:<16} {r[1]} -> {r[2]} ({r[3]} aristas)")
        assert sum(r[3] for r in ciclos) == 4, "Recuento de aristas de ciclo inesperado"

        print("\n--- Espacio por segmento (limite proyecto: < 1024 MB) ---")
        cur.execute("SELECT segment_name, segment_type, tablespace_name, ROUND(bytes/1048576, 2) FROM user_segments ORDER BY bytes DESC")
        total_mb = 0.0
        for r in cur.fetchall():
            print(f"  {r[0]:<26} {r[1]:<14} {r[2]:<12} {r[3]:>7.2f} MB")
            total_mb += float(r[3])
        print(f"  TOTAL SEGMENTOS: {total_mb:.2f} MB")
        assert total_mb < 1024.0, f"Excede 1 GB: {total_mb} MB"


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--repro", type=pathlib.Path)
    p.add_argument("--db", action="store_true")
    a = p.parse_args()
    if a.repro:
        check_repro(a.repro)
    if a.db:
        check_db()


if __name__ == "__main__":
    main()
