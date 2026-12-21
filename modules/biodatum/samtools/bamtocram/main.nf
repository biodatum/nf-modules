// Methods: The BAM file was converted losslessly to CRAM 3.0 against the reference FASTA with samtools 1.20 (Danecek et al. 2021, GigaScience 10:giab008;
//   doi:10.1093/gigascience/giab008). Sequence names and lengths were checked against the reference index, and the conversion was accepted only if
//   flagstat counts and an md5 of all records (optional tags sorted) were identical before and after.
// Command line:
//   samtools view -H <bam>   (@SQ names and lengths must match the .fai of the reference)
//   samtools view --threads <cpus-1> [args] -O cram,version=3.0 -T <fasta> -o <prefix>.cram --write-index <bam>
//   samtools flagstat --threads <cpus-1> <bam> > bam.flagstat
//   samtools flagstat --threads <cpus-1> --input-fmt-option reference=<fasta> <prefix>.cram > cram.flagstat
//   samtools view --threads <cpus-1> --input-fmt-option reference=<fasta> <bam|cram> | awk '<sort optional tags>' | md5sum   (the two must match)
process SAMTOOLS_BAMTOCRAM {
    tag "${meta.id}"
    label 'process_medium'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container
        ? 'https://depot.galaxyproject.org/singularity/samtools:1.20--h50ea8bc_1'
        : 'quay.io/biocontainers/samtools:1.20--h50ea8bc_1'}"

    input:
    tuple val(meta), path(bam)
    tuple val(meta2), path(fasta), path(fai)

    output:
    tuple val(meta), path("${prefix}.cram"), path("${prefix}.cram.crai"), emit: cram
    tuple val(meta), path("${prefix}.verify.txt")                       , emit: verify
    tuple val("${task.process}"), val('samtools'), eval('samtools version | sed "1!d;s/.* //"'), emit: versions_samtools, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    prefix = task.ext.prefix ?: "${meta.id}"
    // Lossless BAM -> CRAM 3.0 with verification: (1) the @SQ names and lengths must equal the reference index;
    // (2) convert and index; (3) flagstat and the alignment records of BAM and CRAM must agree. CRAM does not keep the
    // order of optional tags, so tags are sorted before comparing; if the BAM has no MD tags, MD tags derived by the decoder are ignored.
    """
    set -eo pipefail
    export LC_ALL=C

    samtools view -H ${bam} | awk 'BEGIN { FS = OFS = "\\t" } \$1 == "@SQ" { n = l = ""; for (i = 2; i <= NF; i++) { if (\$i ~ /^SN:/) n = substr(\$i, 4); if (\$i ~ /^LN:/) l = substr(\$i, 4) } print n, l }' > header.sq
    cut -f1,2 ${fai} > reference.sq
    cmp header.sq reference.sq || { echo "ERROR: the reference does not match the BAM header (@SQ names, lengths or order)" >&2; exit 2; }

    samtools view --threads ${task.cpus - 1} ${args} -O cram,version=3.0 -T ${fasta} -o ${prefix}.cram --write-index ${bam}
    test -s ${prefix}.cram.crai

    samtools flagstat --threads ${task.cpus - 1} ${bam} > bam.flagstat
    samtools flagstat --threads ${task.cpus - 1} --input-fmt-option reference=${fasta} ${prefix}.cram > cram.flagstat
    cmp bam.flagstat cram.flagstat || { echo "ERROR: flagstat differs between BAM and CRAM" >&2; exit 3; }

    # md5 of the records with sorted optional tags; \$1 = 1 drops MD tags; the number of MD tags goes to file \$2
    digest() {
        awk -v strip="\$1" -v count="\$2" 'BEGIN { FS = OFS = "\\t" }
            {
                n = 0
                for (i = 12; i <= NF; i++) {
                    t = \$i
                    if (t ~ /^MD:Z:/) { m++; if (strip) continue }
                    for (j = n; j > 0 && a[j] > t; j--) a[j + 1] = a[j]
                    a[j + 1] = t; n++
                }
                line = \$1
                for (i = 2; i <= 11; i++) line = line OFS \$i
                for (i = 1; i <= n; i++) line = line OFS a[i]
                print line
            }
            END { print m + 0 > count }' | md5sum | cut -d' ' -f1
    }
    records() { samtools view --threads ${task.cpus - 1} --input-fmt-option reference=${fasta} "\$1"; }

    bam_md5=\$(records ${bam} | digest 0 bam.md_count)
    strip=0
    if [ "\$(cat bam.md_count)" -eq 0 ]; then strip=1; fi
    cram_md5=\$(records ${prefix}.cram | digest \$strip cram.md_count)
    [ "\$bam_md5" = "\$cram_md5" ] || { echo "ERROR: alignment records differ between BAM and CRAM" >&2; exit 4; }

    {
        echo "id: ${meta.id}"
        echo "reference: ${fasta}"
        echo "flagstat_total: \$(head -n 1 bam.flagstat)"
        echo "md_tags_in_bam: \$(cat bam.md_count)"
        echo "md_tags_ignored_in_cram: \$strip"
        echo "records_md5: \$bam_md5"
        echo "verified: flagstat identical; records identical"
    } > ${prefix}.verify.txt
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.cram ${prefix}.cram.crai ${prefix}.verify.txt
    """
}
