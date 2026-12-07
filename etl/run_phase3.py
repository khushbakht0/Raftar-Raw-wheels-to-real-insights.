import os
import re
import csv
import json
import statistics
import psycopg2

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SQL = os.path.join(ROOT, "sql")
OUT = os.path.join(ROOT, "docs", "phase3_results")
DB = os.getenv("PGDATABASE", "raftar_dw")
CONN = dict(host=os.getenv("PGHOST", "localhost"), port=os.getenv("PGPORT", "5432"),
            user=os.getenv("PGUSER", "postgres"), password=os.getenv("PGPASSWORD", ""))
RUNS = 7


def read(name):
    return open(os.path.join(SQL, name), encoding="utf-8").read()


def split_queries(text, letter):
    parts = re.split(rf"\n(?=-- {letter}\d+ )", text)
    return [(p.split()[1], p.split("\n")[0][3:].strip(), p.strip()) for p in parts if re.match(rf"-- {letter}\d+ ", p.strip())]


def plan(cur, q):
    cur.execute("EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) " + q)
    return cur.fetchone()[0][0]


def nodes(node, acc):
    acc.append(node["Node Type"] + (f" on {node['Index Name']}" if "Index Name" in node else ""))
    for ch in node.get("Plans", []):
        nodes(ch, acc)
    return acc


def measure(cur, queries):
    res = {}
    for tag, title, q in queries:
        plan(cur, q)
        runs = [plan(cur, q) for _ in range(RUNS)]
        times = [r["Execution Time"] for r in runs]
        last = runs[-1]
        cur.execute("EXPLAIN (ANALYZE) " + q)
        text = "\n".join(r[0] for r in cur.fetchall())
        res[tag] = {"title": title, "exec_ms": round(statistics.median(times), 2), "plan_ms": round(last["Planning Time"], 2),
                    "cost": last["Plan"]["Total Cost"], "nodes": nodes(last["Plan"], []), "plan_text": text,
                    "rows": last["Plan"].get("Actual Rows")}
    return res


def main():
    os.makedirs(OUT, exist_ok=True)
    conn = psycopg2.connect(dbname=DB, **CONN)
    conn.autocommit = True
    cur = conn.cursor()
    cur.execute(read("11_reporting_views_phase3.sql"))
    print("views created")

    for kind, fname in [("analytical", "09_analytical_queries.sql"), ("olap", "10_olap_queries.sql")]:
        letter = "A" if kind == "analytical" else "O"
        for tag, title, q in split_queries(read(fname), letter):
            cur.execute(q)
            rows = cur.fetchall()
            with open(os.path.join(OUT, f"{tag}.csv"), "w", newline="", encoding="utf-8") as f:
                w = csv.writer(f)
                w.writerow([d[0] for d in cur.description])
                w.writerows(rows)
            print(f"{tag}: {len(rows)} rows")

    queries = split_queries(read("14_benchmark_queries.sql"), "B")
    cur.execute(read("12_drop_indexes.sql"))
    before = measure(cur, queries)
    cur.execute(read("13_indexes.sql"))
    after = measure(cur, queries)
    cur.execute("SELECT indexname, pg_size_pretty(pg_relation_size(schemaname || '.' || indexname)) FROM pg_indexes "
                "WHERE schemaname = 'project_dw' AND indexname LIKE 'idx_%' ORDER BY indexname")
    sizes = cur.fetchall()
    cur.execute("SELECT pg_size_pretty(pg_relation_size('project_dw.fact_listing_observation'))")
    fact_size = cur.fetchone()[0]
    json.dump({"before": before, "after": after, "index_sizes": sizes, "fact_size": fact_size, "runs": RUNS},
              open(os.path.join(OUT, "indexing.json"), "w"), indent=1)
    for tag in before:
        b, a = before[tag], after[tag]
        print(f"{tag}: {b['exec_ms']} ms -> {a['exec_ms']} ms | cost {b['cost']:.0f} -> {a['cost']:.0f} | {b['nodes'][:3]} -> {a['nodes'][:3]}")


if __name__ == "__main__":
    main()

