"""Computes every subgraph-matching number the paper quotes and writes them to
subgraph_numbers.tex, beside this script, as LaTeX macros, so the paper never
contains a hand-typed number.

Run from the repo root:
    python graph/crowsnest_80b85d63/numbers/subgraph_numbers.py

Speedup = the geometric mean, over every query both systems were given, of
Galley.jl time / Crow's Nest time (above 1: Crow's Nest is faster), a query a
system did not finish counting as the timeout. So a system is not flattered by
dropping the queries it fails.
"""
import csv
import math
import os
import re

RUN = "graph/subgraph_matching/run_17383864"
DATASETS = {"DBLP": "dblp", "YouTube": "youtube"}
# A query finished if it ran to the end: "ok", or "unchecked" when there is no
# ground truth to compare its count with.
FINISHED = ("ok", "unchecked")


def read_rows(path):
    with open(path, newline="") as f:
        return {row["query"]: row for row in csv.DictReader(f)}


def finished(row):
    return row["status"] in FINISHED and float(row["exec_median_s"] or 0) > 0


def timeout(*tables):
    # The one timeout every query ran under, which a query that did not finish costs
    limits = {float(row["timeout_s"]) for rows in tables for row in rows.values()
              if row.get("timeout_s")}
    if len(limits) != 1:
        raise ValueError(f"expected one timeout across the runs, found {sorted(limits)}")
    return limits.pop()


def penalized_speedup(galleyjl, crowsnest, penalty):
    queries = galleyjl.keys() & crowsnest.keys()

    def seconds(row):
        return float(row["exec_median_s"]) if finished(row) else penalty

    logs = [math.log(seconds(galleyjl[q]) / seconds(crowsnest[q])) for q in queries]
    return math.exp(sum(logs) / len(logs)), len(queries)


def max_vertices(*tables):
    # Query families are named <kind>_<vertices>, e.g. sparse_8
    return max(int(re.fullmatch(r"\w+_(\d+)", row["family"]).group(1))
               for rows in tables for row in rows.values())


def write_macros(path, macros):
    with open(path, "w") as f:
        for name, value in macros.items():
            f.write("\\newcommand{\\%s}{%s}\n" % (name, value))


def main():
    crowsnest = {name: read_rows(f"{RUN}/{stem}.csv") for name, stem in DATASETS.items()}
    galleyjl = {name: read_rows(f"{RUN}/{stem}_galleyjl.csv") for name, stem in DATASETS.items()}
    penalty = timeout(*crowsnest.values(), *galleyjl.values())

    macros = {}
    for name in DATASETS:
        speedup, count = penalized_speedup(galleyjl[name], crowsnest[name], penalty)
        print("%-7s penalized speedup %.3g over %d queries" % (name, speedup, count))
        macros["speedup" + name] = "%.1f" % speedup
        macros["queries" + name] = count
    total = sum(len(rows) for rows in crowsnest.values())
    if total != sum(len(rows) for rows in galleyjl.values()):
        raise ValueError("Crow's Nest and Galley.jl were given different queries")
    ours = sum(finished(row) for rows in crowsnest.values() for row in rows.values())
    theirs = sum(finished(row) for rows in galleyjl.values() for row in rows.values())
    print("Crow's Nest finished %d of %d queries, Galley.jl %d" % (ours, total, theirs))
    macros.update({
        "queriesTotal": total,
        "queriesFinished": ours,
        "queriesFailed": total - ours,
        "galleyQueriesFinished": theirs,
        "galleyQueriesFailed": total - theirs,
        "subgraphTimeout": "%g" % penalty,
        "subgraphMaxVertices": max_vertices(*crowsnest.values()),
    })
    write_macros(os.path.join(os.path.dirname(__file__), "subgraph_numbers.tex"), macros)


main()
