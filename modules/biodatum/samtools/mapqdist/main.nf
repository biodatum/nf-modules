// Methods: Aligned records were counted by contig class, duplicate and supplementary flag and mapping-quality bin with samtools 1.20 (Danecek et al. 2021,
//   GigaScience 10:giab008; doi:10.1093/gigascience/giab008) and awk; unmapped records (flag 4) were excluded.
// Command line:
//   samtools view --threads <cpus-1> -F 4 [--reference <fasta>] [args] <alignment> | awk '<count by contig class, duplicate, supplementary, MAPQ bin>' | sort >> <prefix>.mapqdist.tsv
process SAMTOOLS_MAPQDIST {
    tag "${meta.id}"
    label 'process_low'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container
        ? 'https://depot.galaxyproject.org/singularity/samtools:1.20--h50ea8bc_1'
        : 'quay.io/biocontainers/samtools:1.20--h50ea8bc_1'}"

    input:
    tuple val(meta), path(input), path(index)
    tuple val(meta2), path(fasta), path(fai)
    val primary_regex

    output:
    tuple val(meta), path("${prefix}.mapqdist.tsv"), emit: tsv
    tuple val("${task.process}"), val('samtools'), eval('samtools version | sed "1!d;s/.* //"'), emit: versions_samtools, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    // contigs whose name matches this POSIX extended regular expression are counted as "primary"
    def primary = primary_regex ?: '^(chr)?([0-9]+|X|Y|M|MT)$'
    def reference = fasta ? "--reference ${fasta}" : ''
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    set -eo pipefail
    export LC_ALL=C
    printf 'contig_class\\tduplicate\\tsupplementary\\tmapq_bin\\trecords\\n' > ${prefix}.mapqdist.tsv
    samtools view \\
        --threads ${task.cpus - 1} \\
        -F 4 \\
        ${reference} \\
        ${args} \\
        ${input} \\
    | awk -v re='${primary}' 'BEGIN { FS = OFS = "\\t" }
        {
            if (!(\$3 in cls)) cls[\$3] = (\$3 ~ re) ? "primary" : "nonprimary"
            d = int(\$2 / 1024) % 2; s = int(\$2 / 2048) % 2; q = \$5 + 0
            b = (q == 0) ? "0" : (q < 10) ? "1-9" : (q < 20) ? "10-19" : (q < 40) ? "20-39" : (q < 60) ? "40-59" : "60+"
            n[cls[\$3] OFS d OFS s OFS b]++
        }
        END { for (k in n) print k, n[k] }' \\
    | sort >> ${prefix}.mapqdist.tsv
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.mapqdist.tsv
    """
}
