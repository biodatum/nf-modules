// Haplotypes of groups of sites, counted over reads that span every site of a group (no statistical phasing).
// Input:  table TSV with a header line naming `rsid` and `haplotype_group` columns (`.` = no group; `#` comments);
//         sites TSV (rsid, chrom, pos, ref, alt); reads TSV with header (read, rsid, allele) as written by variants/count_long.
// Output: <prefix>.haplotypes.tsv: group, sites_in_position_order, reference, haplotype (`|`-separated, `none_clean` if none),
//         reads, clean_reads (reads with a listed REF or ALT at every site), spanning_reads.
// Methods: Haplotypes of grouped sites were counted directly from reads spanning all sites of a group, without statistical phasing, with a
//   custom Python script (haplotypes.py, biodatum/nf-modules) run with Python in a pysam 0.23.3 environment.
// Command line:
//   haplotypes.py <table.tsv> <sites.tsv> <reads.tsv> <prefix>.haplotypes.tsv
process VARIANTS_HAPLOTYPES {
    tag "${meta.id}"
    label 'process_single'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] ? 'https://depot.galaxyproject.org/singularity/pysam:0.23.3--py312hf5ad864_3' : 'quay.io/biocontainers/pysam:0.23.3--py312hf5ad864_3'}"

    input:
    tuple val(meta), path(panel), path(sites), path(reads)

    output:
    tuple val(meta), path("${prefix}.haplotypes.tsv"), emit: haplotypes
    tuple val("${task.process}"), val('pysam'), eval("python -c 'import pysam; print(pysam.__version__)'"), emit: versions_pysam, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    haplotypes.py ${panel} ${sites} ${reads} ${prefix}.haplotypes.tsv
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.haplotypes.tsv
    """
}
