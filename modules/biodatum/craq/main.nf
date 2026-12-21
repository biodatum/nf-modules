// Methods: Assembly errors were identified from clipping information of mapped long and short reads with CRAQ 1.0.9 (github.com/JiaoLaboratory/CRAQ), which
//   reports regional and structural error candidates and the assembly quality indices (AQI). Both long- and short-read libraries of the same individual
//   were used; no journal reference is verified here, cite the CRAQ publication named in its repository.
// Command line:
//   craq -g <assembly.fa> -sms <long_reads> -ngs <short_reads> -t <cpus> -D <prefix> [args]   (a .gz assembly is first uncompressed with gzip -cd)
process CRAQ {
    tag "${meta.id}"
    label 'process_high'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container
        ? 'https://depot.galaxyproject.org/singularity/craq:1.0.9--hdfd78af_1'
        : 'quay.io/biocontainers/craq:1.0.9--hdfd78af_1'}"

    input:
    tuple val(meta), path(fasta)
    tuple val(meta2), path(sms, stageAs: 'sms/*'), path(sms_index, stageAs: 'sms/*')
    tuple val(meta3), path(ngs, stageAs: 'ngs/*'), path(ngs_index, stageAs: 'ngs/*')

    output:
    tuple val(meta), path("${prefix}/runAQI_out/out_final.Report")     , emit: report
    tuple val(meta), path("${prefix}/runAQI_out/out_regional.Report")  , emit: regional
    tuple val(meta), path("${prefix}/runAQI_out/out_regional.AQI.bdg") , emit: aqi_bedgraph
    tuple val(meta), path("${prefix}/runAQI_out/locER_out/*.bed")      , emit: regional_errors  , optional: true
    tuple val(meta), path("${prefix}/runAQI_out/strER_out/*.bed")      , emit: structural_errors, optional: true
    tuple val("${task.process}"), val('craq'), eval('(craq -h 2>&1 || true) | sed -n "s/^CRAQ Version: *//p" | tr -d " "'), emit: versions_craq, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    def sms_input = (sms instanceof List ? sms : [sms]).join(',')
    def ngs_input = (ngs instanceof List ? ngs : [ngs]).join(',')
    def gzipped = fasta.name.endsWith('.gz')
    def assembly = gzipped ? fasta.baseName : fasta.name
    def unzip = gzipped ? "gzip -cd ${fasta} > ${assembly}" : ''
    prefix = task.ext.prefix ?: "${meta.id}"
    // Clipping-based assembly quality from long (sms) and short (ngs) reads: indexed BAM files aligned to the
    // assembly, or FASTQ (ext.args needs e.g. '-x map-ont'). CRAQ can exit with status 0 after errors, so the outputs
    // are checked. The genome-wide table in out_final.Report only includes sequences of at least 1 Mb: for fragmented
    // assemblies it has no rows (CRAQ prints "Illegal division by zero"); use the regional report then.
    """
    set -eo pipefail

    # CRAQ needs an uncompressed assembly
    ${unzip}

    craq \\
        -g ${assembly} \\
        -sms ${sms_input} \\
        -ngs ${ngs_input} \\
        -t ${task.cpus} \\
        -D ${prefix} \\
        ${args}

    test -s ${prefix}/runAQI_out/out_final.Report
    awk 'NR > 1 { found = 1 } END { exit !found }' ${prefix}/runAQI_out/out_regional.Report || { echo "ERROR: CRAQ produced no per-sequence results" >&2; exit 3; }
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    mkdir -p ${prefix}/runAQI_out/locER_out ${prefix}/runAQI_out/strER_out
    touch ${prefix}/runAQI_out/out_final.Report ${prefix}/runAQI_out/out_regional.Report ${prefix}/runAQI_out/out_regional.AQI.bdg
    """
}
