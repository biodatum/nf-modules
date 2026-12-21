// Methods: The Y-chromosome haplogroup was predicted with Yleaf 4.1.6 (Ralf et al. 2018, Mol Biol Evol 35:1291; doi:10.1093/molbev/msy032) from a BAM, CRAM or
//   VCF aligned to the stated reference build, with the base-quality, read-depth and base-majority thresholds given in the module arguments; the result is
//   reported in the YFull, ISOGG and FTDNA trees. Citations should be checked against the Yleaf repository before release.
// Command line:
//   Yleaf -bam|-cram|-vcf <input> --ref-fasta reference.full.fa -rg <build> -o <prefix> -t <cpus> --no-update-check -force [args]   (run through a copy of the package with its own config.txt)
process YLEAF_PREDICT {
    tag "${meta.id}"
    label 'process_medium'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container
        ? 'https://depot.galaxyproject.org/singularity/yleaf:4.1.6--pyhdfd78af_0'
        : 'quay.io/biocontainers/yleaf:4.1.6--pyhdfd78af_0'}"

    input:
    tuple val(meta), path(input), path(index)
    tuple val(meta2), path(fasta, stageAs: 'reference/*')
    val genome_build

    output:
    tuple val(meta), path("${prefix}/hg_prediction*.hg"), emit: prediction
    tuple val(meta), path("${prefix}")                  , emit: results
    tuple val(meta), path("${prefix}.yleaf.log")        , emit: log
    tuple val("${task.process}"), val('yleaf'), eval('python -c "import importlib.metadata as m; print(m.version(\'yleaf\'))"'), emit: versions_yleaf, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    def build = genome_build ?: 'hg38'
    def flag = input.name ==~ /.*\.(vcf|vcf\.gz|bcf)/ ? '-vcf' : input.name.endsWith('.cram') ? '-cram' : '-bam'
    def cat = fasta.name.endsWith('.gz') ? "gzip -cd ${fasta}" : "cat ${fasta}"
    prefix = task.ext.prefix ?: "${meta.id}"
    // Yleaf 4.1.6 takes the chrY sequence, which it uses in VCF mode to infer markers without a variant record, from
    // a path inside its installation (it ignores --ref-fasta there) and tries to download it if the file is missing.
    // This task therefore runs Yleaf from a local copy of the program (data folders linked) whose config.txt points to
    // the supplied reference: nothing is downloaded and the installation is not written to.
    """
    set -eo pipefail

    ${cat} > reference.full.fa
    awk '/^>/ { keep = (\$1 == ">chrY") } keep' reference.full.fa > reference.chrY.fa
    [ -s reference.chrY.fa ] || { echo "ERROR: no contig named chrY in ${fasta}" >&2; exit 2; }

    package=\$(python -c 'import os, yleaf; print(os.path.dirname(yleaf.__file__))')
    mkdir -p shadow/yleaf
    for item in "\$package"/*; do
        name=\$(basename "\$item")
        case "\$name" in
            *.py) cp "\$item" shadow/yleaf/ ;;
            config.txt|__pycache__) ;;
            *) ln -s "\$item" "shadow/yleaf/\$name" ;;
        esac
    done
    {
        echo "full ${build} genome fasta location = \$PWD/reference.full.fa"
        echo "${build == 't2t' ? 't2t' : build} chromosome Y fasta location = \$PWD/reference.chrY.fa"
    } > shadow/yleaf/config.txt
    export PYTHONPATH="\$PWD/shadow\${PYTHONPATH:+:\$PYTHONPATH}"
    export YLEAF_NO_UPDATE_CHECK=1

    python -c 'import sys; from yleaf.Yleaf import main; sys.argv[0] = "Yleaf"; main()' \\
        ${flag} ${input} \\
        --ref-fasta reference.full.fa \\
        -rg ${build} \\
        -o ${prefix} \\
        -t ${task.cpus} \\
        --no-update-check \\
        -force \\
        ${args} 2>&1 | tee ${prefix}.yleaf.log

    if grep -q 'could not load chrY FASTA' ${prefix}.yleaf.log; then
        echo "ERROR: Yleaf could not read the chrY reference" >&2; exit 3
    fi
    ls ${prefix}/hg_prediction*.hg > /dev/null
    rm -f reference.full.fa reference.full.fa.fai
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    mkdir ${prefix}
    touch ${prefix}/hg_prediction.hg ${prefix}.yleaf.log
    """
}
