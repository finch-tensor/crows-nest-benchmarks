#!/usr/bin/env bash
# Regenerate the paper's figures and numbers from this repo's results, and copy
# them into the paper's LaTeX repo.
#
#   graph/crowsnest_80b85d63/install.sh <paper repo>
#
# Inputs:
#   graph/scripts/finch_result.csv             Crow's Nest microbenchmarks
#   graph/coeff_fitted_striped/*_result.csv    Galley, Scorch, SparseAuto (same machine)
#   graph/subgraph_matching/run_17383864/      subgraph matching, both systems
#   graph/stats_comparison/accuracy.json       estimator accuracy, which the
#                                              paper's figures/plot_accuracy.py draws
set -euo pipefail
paper=$(cd "${1:?usage: $0 <paper repo>}" && pwd)
here=graph/crowsnest_80b85d63
run=graph/subgraph_matching/run_17383864
baselines=graph/coeff_fitted_striped
cd "$(dirname "$0")/../.."

pixi run python -m finchtensorbench.benchmarks.microbenchmarks.plot \
    --input "Crow's Nest=graph/scripts/finch_result.csv" \
    --input "Galley=$baselines/galley_result.csv" \
    --input "Scorch=$baselines/scorch_result.csv" \
    --input "SparseAuto=$baselines/sparseauto_result.csv" \
    --output "$here/microbenchmarks"
pixi run python -m finchtensorbench.benchmarks.subgraph.plot_subgraph_matching \
    "$run/dblp.csv" "$run/dblp_galleyjl.csv" "$run/youtube.csv" "$run/youtube_galleyjl.csv" \
    --metrics exec_median_s first_s --out "$here/subgraph.png"
python3 "$here/numbers/microbenchmark_numbers.py" > "$here/numbers/microbenchmark_numbers.log"
python3 "$here/numbers/subgraph_numbers.py"

cp "$here/microbenchmarks/all_benchmarks.png" "$paper/figures/microbenchmark_pace_cb.png"
cp "$here/subgraph.png" "$paper/figures/subgraph_pace_cb.png"
cp "$here/numbers/microbenchmark_data.tex" "$paper/numbers/microbenchmark_data.tex"
cp "$here/numbers/subgraph_numbers.tex" "$paper/numbers/subgraph_data.tex"
# The paper draws its own accuracy plot from the data, in its own style.
cp graph/stats_comparison/accuracy.json "$paper/figures/accuracy.json"
pixi run python "$paper/figures/plot_accuracy.py"
git -C "$paper" status --short
