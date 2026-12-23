#!/usr/bin/env python3
"""
Cargador por lotes (python-oracledb thin mode) para SolarSur (Caso 16 - F2).

Lee config/.env (SOLAR_OWNER_PWD) sin almacenar secretos en código.
Inserta en lotes de 5.000 filas con COMMIT por lote, actualiza estadísticas
mediante DBMS_STATS y mide recuentos, tiempos y segmentos.
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import os
import pathlib
import time

import oracledb


def load_env_file(path: pathlib.Path) -> dict[str, str]:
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


def cargar_tabla(
    conn: oracledb.Connection,
    tabla: str,
    sql_insert: str,
    csv_path: pathlib.Path,
    converter,
    batch_size: int,
) -> tuple[int, float]:
    t0 = time.perf_counter()
    total = 0
    batch = []
    with conn.cursor() as cur, csv_path.open("r", encoding="utf-8", newline="") as f:
        reader = csv.reader(f)
        next(reader)
        for row in reader:
            batch.append(converter(row))
            if len(batch) >= batch_size:
                cur.executemany(sql_insert, batch)
                conn.commit()
                total += len(batch)
                batch.clear()
        if batch:
            cur.executemany(sql_insert, batch)
            conn.commit()
            total += len(batch)
    elapsed = time.perf_counter() - t0
    rate = total / elapsed if elapsed > 0 else 0.0
    print(f"  {tabla:<18} {total:>8} filas | {elapsed:>6.2f} s ({rate:>10.0f} filas/s)")
    return total, elapsed


def main() -> None:
    parser = argparse.ArgumentParser(description="Carga por lotes de SolarSur en Oracle 26ai (IAPDB)")
    parser.add_argument("--in-dir", type=pathlib.Path, default=pathlib.Path("datos/generados"))
    parser.add_argument("--batch-size", type=int, default=5000)
    parser.add_argument("--truncar", action="store_true", help="Vaciar tablas de negocio antes de cargar")
    parser.add_argument("--sin-stats", action="store_true", help="Omitir DBMS_STATS.GATHER_SCHEMA_STATS")
    args = parser.parse_args()

    root = pathlib.Path(__file__).resolve().parent.parent
    env = {}
    env.update(load_env_file(root / "config/.env"))
    env.update(os.environ)

    port = env.get("ORACLE_PORT", "1516")
    pdb = env.get("ORACLE_PDB", "IAPDB")
    user = env.get("SOLAR_OWNER_USER", "SOLAR_OWNER")
    pwd = env.get("SOLAR_OWNER_PWD")
    if not pwd:
        raise SystemExit("ERROR: Falta SOLAR_OWNER_PWD en config/.env o en el entorno.")

    dsn = f"127.0.0.1:{port}/{pdb}"
    print(f"=== SolarSur · Carga por lotes en {user}@{dsn} (lote={args.batch_size}) ===")

    t_global = time.perf_counter()
    with oracledb.connect(user=user, password=pwd, dsn=dsn) as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT SYS_CONTEXT('USERENV','CON_NAME'), USER FROM dual")
            con_name, sess_user = cur.fetchone()
            if con_name != "IAPDB" or sess_user != "SOLAR_OWNER":
                raise SystemExit(f"ERROR: contexto inesperado {sess_user}@{con_name}")
            print(f"Conectado correctamente: {sess_user}@{con_name}")

            if args.truncar:
                print("Limpiando datos previos con TRUNCATE (deshabilitando/rehabilitando FKs)...")
                cur.execute("""
                    SELECT table_name, constraint_name
                    FROM user_constraints
                    WHERE constraint_type = 'R' AND status = 'ENABLED'
                """)
                fks = cur.fetchall()
                for tbl, cname in fks:
                    cur.execute(f"ALTER TABLE {tbl} DISABLE CONSTRAINT {cname}")
                for tbl in ("VECTORES_AVERIA", "PARTES_AVERIA", "CONTRATOS", "RELACIONES", "USUARIO_PLANTA", "ACTIVOS"):
                    cur.execute(f"TRUNCATE TABLE {tbl}")
                for tbl, cname in fks:
                    cur.execute(f"ALTER TABLE {tbl} ENABLE CONSTRAINT {cname}")

        cargar_tabla(
            conn, "ACTIVOS",
            "INSERT INTO ACTIVOS (id_activo, codigo_activo, nombre, tipo, potencia_kw, estado) VALUES (:1,:2,:3,:4,:5,:6)",
            args.in_dir / "activos.csv",
            lambda r: (int(r[0]), r[1], r[2], r[3], float(r[4]), r[5]),
            args.batch_size,
        )
        cargar_tabla(
            conn, "RELACIONES",
            "INSERT INTO RELACIONES (id_relacion, id_origen, id_destino, tipo_relacion) VALUES (:1,:2,:3,:4)",
            args.in_dir / "relaciones.csv",
            lambda r: (int(r[0]), int(r[1]), int(r[2]), r[3]),
            args.batch_size,
        )
        cargar_tabla(
            conn, "CONTRATOS",
            "INSERT INTO CONTRATOS (id_contrato, id_planta, codigo_contrato, precio_kwh, fecha_inicio, fecha_fin, estado) VALUES (:1,:2,:3,:4,:5,:6,:7)",
            args.in_dir / "contratos.csv",
            lambda r: (int(r[0]), int(r[1]), r[2], float(r[3]), dt.date.fromisoformat(r[4]), dt.date.fromisoformat(r[5]), r[6]),
            args.batch_size,
        )
        cargar_tabla(
            conn, "PARTES_AVERIA",
            "INSERT INTO PARTES_AVERIA (id_parte, id_activo, descripcion, solucion, fecha_averia, estado) VALUES (:1,:2,:3,:4,:5,:6)",
            args.in_dir / "partes_averia.csv",
            lambda r: (int(r[0]), int(r[1]), r[2], r[3], dt.date.fromisoformat(r[4]), r[5]),
            args.batch_size,
        )
        cargar_tabla(
            conn, "USUARIO_PLANTA",
            "INSERT INTO USUARIO_PLANTA (usuario, id_planta, fecha_asignacion) VALUES (:1,:2,:3)",
            args.in_dir / "usuario_planta.csv",
            lambda r: (r[0], int(r[1]), dt.date.fromisoformat(r[2])),
            args.batch_size,
        )

        total_elapsed = time.perf_counter() - t_global
        print(f"Tiempo total de carga: {total_elapsed:.2f} s")

        if not args.sin_stats:
            t_stats = time.perf_counter()
            print("Actualizando estadísticas (DBMS_STATS.GATHER_SCHEMA_STATS)...")
            with conn.cursor() as cur:
                cur.execute(
                    "BEGIN DBMS_STATS.GATHER_SCHEMA_STATS(ownname => 'SOLAR_OWNER', cascade => TRUE); END;"
                )
            print(f"Estadísticas actualizadas en {time.perf_counter() - t_stats:.2f} s")

        print("\n=== RECUENTOS VERIFICADOS ===")
        with conn.cursor() as cur:
            for tbl in ("ACTIVOS", "RELACIONES", "CONTRATOS", "PARTES_AVERIA", "VECTORES_AVERIA", "USUARIO_PLANTA"):
                cur.execute(f"SELECT COUNT(*) FROM {tbl}")
                print(f"  {tbl:<18} {cur.fetchone()[0]:>10}")

            print("\n=== SEGMENTOS POR TABLESPACE (MB) ===")
            cur.execute("""
                SELECT tablespace_name, ROUND(SUM(bytes)/1048576, 2) AS mb
                FROM user_segments
                GROUP BY tablespace_name
                ORDER BY tablespace_name
            """)
            total_mb = 0.0
            for ts_name, mb in cur.fetchall():
                print(f"  {ts_name:<18} {mb:>8.2f} MB")
                total_mb += float(mb)
            print(f"  {'TOTAL':<18} {total_mb:>8.2f} MB")


if __name__ == "__main__":
    main()
