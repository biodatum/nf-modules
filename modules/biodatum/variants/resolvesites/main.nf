// Positions and alleles of a list of rsIDs, taken from a local dbSNP VCF (no external lookup). Fails if an rsID is not found.
// Input:  tab-separated table with a header line naming an `rsid` column (other columns are ignored; lines starting with `#` are comments);
//         uncompressed dbSNP VCF with the rsIDs in the ID column.
// Output: <prefix>.sites.tsv without header: rsid, chrom, pos (1-based), ref, alt (comma-separated if several); contig names as in the VCF.
// Methods: Positions and alleles of the variants were obtained by matching their rsIDs against the ID column of a local dbSNP VCF with
//   GNU Awk 5.3.1 (state the dbSNP build and genome assembly used).
// Command line:
//   awk '<match ID column against the rsid column>' <table.tsv> <dbsnp.vcf> > <prefix>.sites.tsv
process VARIANTS_RESOLVESITES {
    tag "${meta.id}"
    label 'process_single'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] ? 'https://depot.galaxyproject.org/singularity/gawk:5.3.1' : 'quay.io/biocontainers/gawk:5.3.1'}"

    input:
    tuple val(meta), path(panel)
    path(dbsnp)

    output:
    tuple val(meta), path("${prefix}.sites.tsv"), emit: sites
    tuple val("${task.process}"), val('gawk'), eval("awk -Wversion | sed '1!d; s/.*Awk //; s/,.*//'"), emit: versions_gawk, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    set -eo pipefail
    awk -F'\\t' '/^#/{next} !c{for(i=1;i<=NF;i++) if(\$i=="rsid") c=i; if(!c){print "no rsid column" > "/dev/stderr"; exit 1}; next} {print \$c}' ${panel} | sort -u > rsids.txt
    awk -F'\\t' -v OFS='\\t' 'NR==FNR{w[\$1]=1; next} !/^#/ && (\$3 in w){print \$3,\$1,\$2,\$4,\$5}' rsids.txt ${dbsnp} > ${prefix}.sites.tsv
    n_panel=\$(wc -l < rsids.txt)
    n_found=\$(cut -f1 ${prefix}.sites.tsv | sort -u | wc -l)
    [ "\$n_panel" -eq "\$n_found" ] || { echo "dbSNP has \$n_found of \$n_panel panel rsIDs" >&2; exit 1; }
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.sites.tsv
    """
}
