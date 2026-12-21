// Methods: Reads of the requested regions (and optionally the unmapped reads) were fetched directly from a remote CRAM or BAM file with samtools 1.20 (Danecek et
//   al. 2021, GigaScience 10:giab008; doi:10.1093/gigascience/giab008), using the matching reference FASTA, and written to a small indexed BAM.
// Command line:
//   samtools view -H -o header.sam '<url>'
//   samtools view --threads <cpus-1> [args] -b -T <fasta> -M -L regions.bed -o mapped.part '<url>'
//   samtools view --threads <cpus-1> [args] -b -T <fasta> -o unmapped.part '<url>' '*'   (if with_unmapped)
//   samtools cat -o <prefix>.bam mapped.part unmapped.part
//   samtools index <prefix>.bam
process SAMTOOLS_FETCHCRAMREGION {
    tag "${meta.id}"
    label 'process_low'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container
        ? 'https://depot.galaxyproject.org/singularity/samtools:1.20--h50ea8bc_1'
        : 'quay.io/biocontainers/samtools:1.20--h50ea8bc_1'}"

    input:
    tuple val(meta), val(url), val(regions)
    tuple val(meta2), path(fasta), path(fai)
    val contig_regex
    val with_unmapped
    val max_attempts

    output:
    tuple val(meta), path("${prefix}.bam"), path("${prefix}.bam.bai"), emit: bam
    tuple val(meta), path("${prefix}.fetch.log")                     , emit: log
    tuple val("${task.process}"), val('samtools'), eval('samtools version | sed "1!d;s/.* //"'), emit: versions_samtools, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    prefix = task.ext.prefix ?: "${meta.id}"
    def region_list = (regions instanceof List ? regions : (regions ?: '').toString().tokenize()).join('\n')
    def regex = contig_regex ?: ''
    def unmapped = with_unmapped ? 'true' : 'false'
    def attempts = max_attempts ?: 6
    // Fetches only the requested regions of a remote (or local) indexed BAM/CRAM. All regions are read in one
    // multi-region pass, so a record that overlaps several regions is written once. Contigs missing from the FASTA cannot
    // be decoded: a requested region on such a contig is an error, a contig selected by contig_regex is skipped and logged.
    // Region strings are 'contig' or 'contig:start-end' (1-based). Heredoc and 'set -f' keep names such as HLA-A*01:01 intact.
    """
    set -eo pipefail
    set -f
    export LC_ALL=C
    log=${prefix}.fetch.log
    : > \$log

    retry() {
        n=1
        until "\$@" 2>> \$log; do
            if [ \$n -ge ${attempts} ]; then echo "ERROR: gave up after \$n attempts" >&2; tail -n 5 \$log >&2; return 1; fi
            echo "retry \$n" >> \$log
            sleep \$(( 5 * n ))
            n=\$(( n + 1 ))
        done
    }

    cat <<'END_REGIONS' > requested.txt
    ${region_list.readLines().join('\n    ')}
    END_REGIONS

    retry samtools view -H -o header.sam '${url}'

    awk -v regex='${regex}' -v logfile="\$log" 'BEGIN { FS = OFS = "\\t" }
        FILENAME == ARGV[1] { fai[\$1] = \$2; next }
        FILENAME == ARGV[2] {
            if (\$1 != "@SQ") next
            n = ""; l = ""
            for (i = 2; i <= NF; i++) { if (\$i ~ /^SN:/) n = substr(\$i, 4); if (\$i ~ /^LN:/) l = substr(\$i, 4) }
            len[n] = l
            if (regex != "" && n ~ regex) { if (n in fai) print n, 0, l; else print "skipped (not in FASTA): " n >> logfile }
            next
        }
        {
            gsub(/^[ \\t]+|[ \\t]+\$/, "")
            if (\$0 == "") next
            name = \$0; start = 0; end = ""
            if (!(name in len) && match(name, /:[0-9]+-[0-9]+\$/)) {
                split(substr(name, RSTART + 1), p, "-"); name = substr(name, 1, RSTART - 1); start = p[1] - 1; end = p[2]
            }
            if (!(name in len)) { print "ERROR: contig not in the alignment header: " name > "/dev/stderr"; bad = 1; next }
            if (!(name in fai)) { print "ERROR: contig not in the FASTA: " name > "/dev/stderr"; bad = 1; next }
            print name, start, (end == "" ? len[name] : end)
        }
        END { exit bad }' ${fai} header.sam requested.txt > regions.bed

    if [ ! -s regions.bed ] && ! ${unmapped}; then
        echo "ERROR: no region selected (give regions, contig_regex or with_unmapped)" >&2
        exit 2
    fi
    echo "regions selected: \$(wc -l < regions.bed)" >> \$log

    if [ -s regions.bed ]; then
        retry samtools view --threads ${task.cpus - 1} ${args} -b -T ${fasta} -M -L regions.bed -o mapped.part '${url}'
    fi
    if ${unmapped}; then
        retry samtools view --threads ${task.cpus - 1} ${args} -b -T ${fasta} -o unmapped.part '${url}' '*'
    fi

    # multi-region output is coordinate sorted and unplaced reads come last, so concatenation keeps the order
    if [ -f mapped.part ] && [ -f unmapped.part ]; then
        samtools cat -o ${prefix}.bam mapped.part unmapped.part
    elif [ -f mapped.part ]; then
        mv mapped.part ${prefix}.bam
    else
        mv unmapped.part ${prefix}.bam
    fi
    samtools index ${prefix}.bam
    echo "records: \$(samtools view -c ${prefix}.bam)" >> \$log
    rm -f mapped.part unmapped.part
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.bam ${prefix}.bam.bai ${prefix}.fetch.log
    """
}
