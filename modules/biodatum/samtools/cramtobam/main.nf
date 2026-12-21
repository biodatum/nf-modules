// Methods: The CRAM file was converted to an indexed BAM against the reference FASTA with samtools 1.20 (Danecek et al. 2021, GigaScience 10:giab008;
//   doi:10.1093/gigascience/giab008); the record counts of input and output were compared.
// Command line:
//   samtools view --threads <cpus-1> --input-fmt-option reference=<fasta> [args] -b -o <prefix>.bam <cram>
//   samtools index -@ <cpus-1> <prefix>.bam
//   samtools view -c --threads <cpus-1> <bam|cram>   (record counts must match, if check_counts)
process SAMTOOLS_CRAMTOBAM {
    tag "${meta.id}"
    label 'process_medium'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container
        ? 'https://depot.galaxyproject.org/singularity/samtools:1.20--h50ea8bc_1'
        : 'quay.io/biocontainers/samtools:1.20--h50ea8bc_1'}"

    input:
    tuple val(meta), path(cram), path(crai)
    tuple val(meta2), path(fasta), path(fai)
    val check_counts

    output:
    tuple val(meta), path("${prefix}.bam"), path("${prefix}.bam.bai"), emit: bam
    tuple val("${task.process}"), val('samtools'), eval('samtools version | sed "1!d;s/.* //"'), emit: versions_samtools, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    prefix = task.ext.prefix ?: "${meta.id}"
    // Writes an indexed BAM for tools that cannot read CRAM, and checks that no record was lost.
    // Set check_counts = false when ext.args filters records.
    def check = check_counts ? 'true' : 'false'
    """
    set -eo pipefail

    samtools view --threads ${task.cpus - 1} --input-fmt-option reference=${fasta} ${args} -b -o ${prefix}.bam ${cram}
    samtools index -@ ${task.cpus - 1} ${prefix}.bam

    if ${check}; then
        n_cram=\$(samtools view -c --threads ${task.cpus - 1} --input-fmt-option reference=${fasta} ${cram})
        n_bam=\$(samtools view -c --threads ${task.cpus - 1} ${prefix}.bam)
        [ "\$n_cram" = "\$n_bam" ] || { echo "ERROR: record count differs, CRAM \$n_cram vs BAM \$n_bam" >&2; exit 3; }
    fi
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.bam ${prefix}.bam.bai
    """
}
