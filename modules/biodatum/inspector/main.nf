// Methods: Assembly quality was evaluated against long reads with Inspector 1.3.1 (Chen et al. 2021, Genome Biology 22:312; doi:10.1186/s13059-021-02527-4):
//   reads were mapped to the contigs, structural errors (at least 50 bp) and small-scale errors (substitutions, small indels) were called, and a read-
//   based QV was derived. The data type setting (`--datatype`) matches the read technology.
// Command line:
//   inspector.py -c <contigs> -r <reads> --datatype <datatype> [args] -t <cpus> -o <prefix>
process INSPECTOR {
    tag "${meta.id}"
    label 'process_high'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container
        ? 'https://depot.galaxyproject.org/singularity/inspector:1.3.1--hdfd78af_1'
        : 'quay.io/biocontainers/inspector:1.3.1--hdfd78af_1'}"

    input:
    tuple val(meta), path(contigs), path(reads)
    val datatype

    output:
    tuple val(meta), path("${prefix}/summary_statistics")   , emit: summary
    tuple val(meta), path("${prefix}/structural_error.bed") , emit: structural_errors
    tuple val(meta), path("${prefix}/small_scale_error.bed"), emit: small_scale_errors, optional: true
    tuple val(meta), path("${prefix}/Inspector.log")        , emit: log
    tuple val("${task.process}"), val('inspector'), eval('inspector.py --version 2>&1 | sed "s/.*_v//"'), emit: versions_inspector, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    prefix = task.ext.prefix ?: "${meta.id}"
    // Reference-free evaluation of an assembly with long reads. The read-to-contig BAM stays in the work directory.
    // The QV comes from the long reads and is not comparable with a k-mer QV from independent short reads.
    """
    set -eo pipefail

    inspector.py \\
        -c ${contigs} \\
        -r ${reads} \\
        --datatype ${datatype} \\
        ${args} \\
        -t ${task.cpus} \\
        -o ${prefix}

    test -s ${prefix}/summary_statistics
    grep -q '^QV' ${prefix}/summary_statistics || echo "WARNING: no QV in summary_statistics" >&2
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    mkdir ${prefix}
    touch ${prefix}/summary_statistics ${prefix}/structural_error.bed ${prefix}/small_scale_error.bed ${prefix}/Inspector.log
    """
}
