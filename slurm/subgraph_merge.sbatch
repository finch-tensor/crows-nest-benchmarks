#!/usr/bin/env bash
#SBATCH -J crowsnest-subgraph-merge
#SBATCH -A gts-wahrens6-pose
#SBATCH -q inferno
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --exclusive
#SBATCH --mem=0
#SBATCH -t 00:30:00
#SBATCH -o logs/%x_%j.out
# Merge the chunks of a subgraph.sbatch run, compare Crow's Nest with Galley.jl
# on each dataset, and plot. slurm/subgraph.sh submits this after the array;
# to run it by hand:
#
#   sbatch slurm/subgraph_merge.sbatch graph/subgraph_matching/run_<array job id>
#
# Fails if any chunk is missing or was cut short (after merging what there is).
set -euo pipefail
run_dir=${1:?usage: sbatch slurm/subgraph_merge.sbatch graph/subgraph_matching/run_<array job id>}
cd "$SLURM_SUBMIT_DIR"
module purge
shopt -s nullglob
SG=finchtensorbench.benchmarks.subgraph

status=0
pixi run python -m $SG.merge_subgraph "$run_dir" || status=1
csvs=()
for crowsnest in "$run_dir"/*.csv; do
    [[ $crowsnest == *_galleyjl.csv ]] && continue
    galley=${crowsnest%.csv}_galleyjl.csv
    csvs+=("$crowsnest")
    if [[ -f $galley ]]; then
        csvs+=("$galley")
        pixi run python -m $SG.compare_subgraph "$crowsnest" "$galley" --baseline galley.jl \
            | tee "${crowsnest%.csv}_comparison.txt" || status=1
    fi
done
if ((${#csvs[@]})); then
    pixi run python -m $SG.plot_subgraph_matching "${csvs[@]}" --out "$run_dir/boxplot.png" || status=1
fi
exit $status
