#!/usr/bin/env bash
#SBATCH -J crowsnest-subgraph
#SBATCH -A gts-wahrens6-pose
#SBATCH -q inferno
#SBATCH --array=0-23
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --exclusive
#SBATCH --mem=0
#SBATCH -t 08:00:00
#SBATCH -o logs/%x_%A_%a.out
# Subgraph matching as a task array; submit it with slurm/subgraph.sh. Task I
# runs chunk I % CHUNKS of DATASETS[I / CHUNKS] on Crow's Nest, then Galley.jl,
# one query at a time on a whole node, with no memory limit. --array must be
# 0-(datasets x CHUNKS - 1).
set -euo pipefail

DATASETS=(dblp youtube)
CHUNKS=12
CONFIG=crows-nest
RUNS=5
TIMEOUT=600

cd "$SLURM_SUBMIT_DIR"
module purge
export PYTHONUNBUFFERED=1 JULIA="julia +1.11"

dataset=${DATASETS[SLURM_ARRAY_TASK_ID / CHUNKS]}
chunk=$((SLURM_ARRAY_TASK_ID % CHUNKS))
out=graph/subgraph_matching/run_$SLURM_ARRAY_JOB_ID/shards/$dataset
tag=$(printf "s%02dof%d" "$chunk" "$CHUNKS")
echo "$dataset chunk $chunk/$CHUNKS on $(hostname), harness $(git describe --always --dirty)"

# A .done file marks a chunk that finished, for merge_subgraph.
args=(--dataset "$dataset" --shard "$chunk/$CHUNKS" --runs "$RUNS" --timeout "$TIMEOUT" --memory-limit-gb 0)
SG=finchtensorbench.benchmarks.subgraph
status=0
pixi run python -m $SG.subgraph_matching --configs "$CONFIG" "${args[@]}" --output "${out}_$tag.csv" \
    && touch "${out}_$tag.done" || status=1
pixi run python -m $SG.galley_jl_subgraph "${args[@]}" --output "${out}_galleyjl_$tag.csv" \
    && touch "${out}_galleyjl_$tag.done" || status=1
exit $status
