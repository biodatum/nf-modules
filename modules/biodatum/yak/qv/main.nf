// Methods: Consensus quality (QV) of the assembly was estimated from the k-mers of independent short reads with yak 0.1 (`yak count`, then `yak qv`; Li H.,
//   github.com/lh3/yak; no journal reference). Reported QV is the value adjusted for the k-mer coverage of the read set; the assembly and the reads must
//   come from the same individual.
// Command line:
//   yak qv [args] -t <cpus> <kmers.yak> <assembly.fa> > <prefix>.qv.txt 2> <prefix>.qv.log
process YAK_QV {
    tag "${meta.id}"
    label 'process_low'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container
        ? 'https://depot.galaxyproject.org/singularity/yak:0.1--h577a1d6_6'
        : 'quay.io/biocontainers/yak:0.1--h577a1d6_6'}"

    input:
    tuple val(meta), path(fasta), path(yak)

    output:
    tuple val(meta), path("${prefix}.qv.txt"), emit: qv
    tuple val(meta), path("${prefix}.qv.log"), emit: log
    tuple val("${task.process}"), val('yak'), eval('yak version'), emit: versions_yak, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    prefix = task.ext.prefix ?: "${meta.id}"
    // yak aborts on unreadable input; show its log before failing. The grep guards against a truncated report.
    """
    set -eo pipefail
    yak qv \\
        ${args} \\
        -t ${task.cpus} \\
        ${yak} \\
        ${fasta} \\
        > ${prefix}.qv.txt \\
        2> ${prefix}.qv.log || { cat ${prefix}.qv.log >&2; exit 1; }
    grep -q '^QV' ${prefix}.qv.txt
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.qv.txt ${prefix}.qv.log
    """
}
