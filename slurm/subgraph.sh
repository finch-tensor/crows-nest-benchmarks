#!/usr/bin/env bash
# Submit the subgraph-matching benchmark, from a login node:
#
#   bash slurm/subgraph.sh [sbatch options for both jobs, e.g. -C <feature>]
#
# Sets everything up here first (the pixi environment, Finch.jl and Galley.jl,
# by running one small query on each system), so that the array's tasks don't
# race to install them. Then submits the task array (subgraph.sbatch), and a
# merge job (subgraph_merge.sbatch) that runs once the whole array is done,
# whether or not every task succeeded. Results go in
# graph/subgraph_matching/run_<array job id>/, job logs in logs/.
set -euo pipefail
cd "$(dirname "$0")/.."
SG=finchtensorbench.benchmarks.subgraph
export JULIA="julia +1.11"

pixi install
mkdir -p logs
setup=$(mktemp -d)
echo "setting up: one query on each system (the first time, this installs Julia, Finch.jl and Galley.jl, which takes a while)"
pixi run python -m $SG.subgraph_matching --dataset dblp --configs crows-nest --limit 1 --runs 1 --no-plans \
    --output "$setup/crowsnest.csv"
pixi run python -m $SG.galley_jl_subgraph --dataset dblp --limit 1 --runs 1 \
    --output "$setup/galleyjl.csv"

array=$(sbatch --parsable "$@" slurm/subgraph.sbatch)
array=${array%%;*}  # "id;cluster" on a multi-cluster setup
run_dir=graph/subgraph_matching/run_$array
merge=$(sbatch --parsable "$@" --dependency=afterany:"$array" slurm/subgraph_merge.sbatch "$run_dir")
echo "array $array, merge ${merge%%;*}: results in $run_dir"
