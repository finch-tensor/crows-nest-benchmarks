#!/usr/bin/env bash
#SBATCH -J crowsnest-subgraph
#SBATCH -A gts-wahrens6
#SBATCH -q inferno
#SBATCH --array=0-23
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --exclusive
#SBATCH --mem=0
#SBATCH -t 08:00:00
#SBATCH -o logs/%x_%A_%a.out
# Subgraph matching as a task array. Each dataset's queries are split into
# CHUNKS chunks; task I runs chunk I % CHUNKS of DATASETS[I / CHUNKS] on Crow's
# Nest and then on Galley.jl, one query at a time, on a node of its own. The
# array needs one task per chunk: --array=0-(datasets x CHUNKS - 1).
#
# Submit it with slurm/subgraph.sh, which sets up first and merges after.
set -euo pipefail

DATASETS=(dblp youtube)
CHUNKS=12
CONFIG=galley-cost-lp  # the paper's
RUNS=5                 # timed runs per query
TIMEOUT=600            # seconds for a query's cold first call, and for its timed calls

cd "$SLURM_SUBMIT_DIR"
module purge
export PYTHONUNBUFFERED=1 JULIA="julia +1.11"

if ((SLURM_ARRAY_TASK_COUNT != ${#DATASETS[@]} * CHUNKS)); then
    echo "--array has $SLURM_ARRAY_TASK_COUNT tasks; it needs ${#DATASETS[@]} x $CHUNKS" >&2
    exit 2
fi
dataset=${DATASETS[SLURM_ARRAY_TASK_ID / CHUNKS]}
chunk=$((SLURM_ARRAY_TASK_ID % CHUNKS))
tag=$(printf "s%02dof%d" "$chunk" "$CHUNKS")
out=graph/subgraph_matching/run_$SLURM_ARRAY_JOB_ID/shards
echo "$dataset chunk $chunk of $CHUNKS on $(hostname), harness $(git describe --always --dirty)"
scontrol show job "$SLURM_JOB_ID" | grep -o 'OverSubscribe=[A-Z]*' || true

# No memory limit (0): a query may use the whole node. Both systems get the
# same queries, runs and timeouts. A .done file marks a chunk that ran to the
# end, so that merge_subgraph can tell it from one cut off by the time limit.
both=(--dataset "$dataset" --shard "$chunk/$CHUNKS" --runs "$RUNS" --timeout "$TIMEOUT"
      --memory-limit-gb 0)
SG=finchtensorbench.benchmarks.subgraph
status=0
pixi run python -m $SG.subgraph_matching --configs "$CONFIG" "${both[@]}" \
    --output "$out/${dataset}_$tag.csv" && touch "$out/${dataset}_$tag.done" || status=1
pixi run python -m $SG.galley_jl_subgraph "${both[@]}" \
    --output "$out/${dataset}_galleyjl_$tag.csv" && touch "$out/${dataset}_galleyjl_$tag.done" || status=1
exit $status
