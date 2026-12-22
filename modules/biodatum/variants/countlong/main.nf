// Allele counts per listed site in a long-read alignment, and the allele each read carries. Indel sites are approximate.
// Input:  sites TSV without header (rsid, chrom, pos, ref, alt); BAM with `.bai`, or CRAM with `.crai` and its reference FASTA ([] for BAM).
// Output: <prefix>.long.tsv: rsid, long_ref, long_alt, long_other (read counts); <prefix>.reads.tsv: read, rsid, allele (`-` for a deletion).
// Methods: Alleles were counted at the listed sites in long-read alignments (mapping quality >= 20, the default) with a custom Python script
//   (count_long.py, biodatum/nf-modules) using pysam 0.23.3 (https://github.com/pysam-developers/pysam), built on HTSlib (Bonfield et al. 2021, GigaScience 10:giab007; doi:10.1093/gigascience/giab007).
// Command line:
//   count_long.py <sites.tsv> <sample.bam|cram> <ref.fa|none> [args:20] <prefix>.long.tsv <prefix>.reads.tsv
process VARIANTS_COUNTLONG {
    tag "${meta.id}"
    label 'process_single'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] ? 'https://depot.galaxyproject.org/singularity/pysam:0.23.3--py312hf5ad864_3' : 'quay.io/biocontainers/pysam:0.23.3--py312hf5ad864_3'}"

    input:
    tuple val(meta), path(sites)
    tuple path(aln), path(index)
    path(fasta)

    output:
    tuple val(meta), path("${prefix}.long.tsv"), emit: counts
    tuple val(meta), path("${prefix}.reads.tsv"), emit: reads
    tuple val("${task.process}"), val('pysam'), eval("python -c 'import pysam; print(pysam.__version__)'"), emit: versions_pysam, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    count_long.py ${sites} ${aln} ${fasta ?: 'none'} ${task.ext.args ?: '20'} ${prefix}.long.tsv ${prefix}.reads.tsv
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.long.tsv
    touch ${prefix}.reads.tsv
    """
}
