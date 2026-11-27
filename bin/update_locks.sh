#!/usr/bin/env bash
# Regenerate the explicit linux-64 lock file of every module from its environment.yml.
#
#   bin/update_locks.sh [module_dir ...]       default: all modules
#
# Needs conda-lock (tested with 4.1.0) and mamba on PATH, or set CONDA_LOCK and CONDA_EXE.
# This takes the newest dependency builds available today: run the tests afterwards.
set -euo pipefail

cd "$(dirname "$0")/.."
conda_lock=${CONDA_LOCK:-conda-lock}
conda_exe=${CONDA_EXE:-mamba}
if (($#)); then dirs=("$@"); else mapfile -t dirs < <(find modules -name environment.yml -printf '%h\n' | sort); fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for dir in "${dirs[@]}"; do
    "$conda_lock" lock --conda "$conda_exe" -f "$dir/environment.yml" -p linux-64 -k explicit \
        --filename-template "$tmp/{platform}.lock"
    grep -q '^@EXPLICIT' "$tmp/linux-64.lock"
    mkdir -p "$dir/.conda-lock"
    mv "$tmp/linux-64.lock" "$dir/.conda-lock/linux_amd64.txt"
    echo "$dir: $(grep -c '^https' "$dir/.conda-lock/linux_amd64.txt") packages"
done
