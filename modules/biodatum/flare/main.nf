// Methods: Local ancestry was inferred for each chromosome with FLARE 0.6.0 (Browning et al. 2023, Am J Hum Genet 110:326; doi:10.1016/j.ajhg.2022.12.010) from
//   phased genotypes of the study sample, a phased reference panel with known population labels and a genetic map (PLINK format). Run on OpenJDK 23.0.2
//   with the memory and thread settings of the module.
// Command line:
//   java -Xmx<mem>g -jar <flare.jar> ref=<ref> ref-panel=<ref_panel> gt=<query> map=<plink_map> [gt-samples=<file>] nthreads=<cpus> out=<prefix> [args]
process FLARE {
    tag "${meta.id}"
    label 'process_medium'

    // the program is the 'flare_jar' input, so conda or the container only has to provide Java
    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container
        ? 'docker://eclipse-temurin:23.0.2_7-jre'
        : 'docker.io/library/eclipse-temurin:23.0.2_7-jre'}"

    input:
    tuple val(meta), path(query, stageAs: 'query/*'), path(ref, stageAs: 'ref/*'), path(ref_panel), path(plink_map), path(query_samples)
    path flare_jar

    output:
    tuple val(meta), path("${prefix}.anc.vcf.gz")   , emit: ancestry
    tuple val(meta), path("${prefix}.global.anc.gz"), emit: global_ancestry
    tuple val(meta), path("${prefix}.model")        , emit: model
    tuple val(meta), path("${prefix}.log")          , emit: log
    tuple val("${task.process}"), val('flare'), eval('(java -jar *.jar 2>&1 || true) | grep -m 1 -o "version [0-9.]*" | sed "s/version //"'), emit: versions_flare, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    def samples = query_samples ? "gt-samples=${query_samples}" : ''
    def memory = task.memory ? "-Xmx${Math.max(1, (task.memory.toGiga() * 0.8) as int)}g" : ''
    prefix = task.ext.prefix ?: "${meta.id}"
    // One chromosome per task: phased query and reference VCFs, a two-column reference panel file and a PLINK genetic map.
    // Set 'seed=<n>' and other FLARE options in ext.args.
    """
    set -eo pipefail

    java ${memory} -jar ${flare_jar} \\
        ref=${ref} \\
        ref-panel=${ref_panel} \\
        gt=${query} \\
        map=${plink_map} \\
        ${samples} \\
        nthreads=${task.cpus} \\
        out=${prefix} \\
        ${args}

    test -s ${prefix}.anc.vcf.gz
    test -s ${prefix}.global.anc.gz
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    echo "" | gzip > ${prefix}.anc.vcf.gz
    echo "" | gzip > ${prefix}.global.anc.gz
    touch ${prefix}.model ${prefix}.log
    """
}
