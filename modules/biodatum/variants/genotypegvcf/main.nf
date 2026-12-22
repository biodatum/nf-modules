// Genotypes of listed sites from a single-sample GVCF, so that homozygous-reference sites are covered.
// Input:  sites TSV without header (rsid, chrom, pos, ref, alt), as written by variants/resolve_sites; GATK GVCF with `.tbi`.
// Output: <prefix>.short.tsv: rsid, short_gt (e.g. A/G; `no_call` or `overlapping_variant`), dp, gq (NA if absent).
// Methods: Genotypes at the listed sites were read from a single-sample GVCF, including reference blocks, with a custom Python script
//   (genotype_gvcf.py, biodatum/nf-modules) using pysam 0.23.3 (https://github.com/pysam-developers/pysam), built on HTSlib (Bonfield et al. 2021, GigaScience 10:giab007; doi:10.1093/gigascience/giab007).
// Command line:
//   genotype_gvcf.py <sites.tsv> <sample.g.vcf.gz> <prefix>.short.tsv
process VARIANTS_GENOTYPEGVCF {
    tag "${meta.id}"
    label 'process_single'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] ? 'https://depot.galaxyproject.org/singularity/pysam:0.23.3--py312hf5ad864_3' : 'quay.io/biocontainers/pysam:0.23.3--py312hf5ad864_3'}"

    input:
    tuple val(meta), path(sites)
    tuple path(gvcf), path(tbi)

    output:
    tuple val(meta), path("${prefix}.short.tsv"), emit: genotypes
    tuple val("${task.process}"), val('pysam'), eval("python -c 'import pysam; print(pysam.__version__)'"), emit: versions_pysam, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    genotype_gvcf.py ${sites} ${gvcf} ${prefix}.short.tsv
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.short.tsv
    """
}
