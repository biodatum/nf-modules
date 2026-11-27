#!/usr/bin/env bash
# Fail if a module has no lock file, or if a version pinned in its environment.yml is not the locked one.
set -euo pipefail

cd "$(dirname "$0")/.."
status=0
while read -r env; do
    lock="$(dirname "$env")/.conda-lock/linux_amd64.txt"
    if [[ ! -f $lock ]]; then echo "missing: $lock"; status=1; continue; fi
    while read -r spec; do
        channel=${spec%%::*}; pkg=${spec#*::}; name=${pkg%%=*}; version=${pkg#*=}
        if ! grep -qE "/$channel/(linux-64|noarch)/$name-${version//./\\.}-[^-/]+\.(conda|tar\.bz2)#" "$lock"; then
            echo "not locked: $spec ($lock)"; status=1
        fi
    done < <(sed -nE 's/^ *- *([a-z0-9-]+::[^ ]+=[^ ]+) *$/\1/p' "$env")
done < <(find modules -name environment.yml | sort)
((status)) || echo "lock files match the environment.yml pins"
exit $status
