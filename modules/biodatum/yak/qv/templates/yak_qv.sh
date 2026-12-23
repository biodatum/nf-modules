#!/usr/bin/env bash
PREFIX="${prefix}"
THREADS=${task.cpus}
IN_ASSEMBLY="${fasta}"
IN_YAK="${yak}"
set -euo pipefail
yak qv ${args} -t "\$THREADS" "\$IN_YAK" "\$IN_ASSEMBLY" > "\${PREFIX}.qv.txt" 2> "\${PREFIX}.qv.log" || { cat "\${PREFIX}.qv.log" >&2; exit 1; }
grep -q '^QV' "\${PREFIX}.qv.txt"
