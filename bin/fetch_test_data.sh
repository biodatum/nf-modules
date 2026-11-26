#!/usr/bin/env bash
# Fetch the public test data that nf-core/test-datasets does not provide (currently: yleaf/predict).
#
#   bin/fetch_test_data.sh [destination]        default destination: <repository>/test_data (git-ignored)
#
# Tests look in $NFM_TESTDATA, or in <repository>/test_data if it is unset.
# Needs curl, gzip, md5sum and bcftools (>= 1.20, with remote file support).
# Downloads about 8 MB (reference) and reads one window of a remote, indexed VCF. Existing verified files are kept.
#
# Sources (public):
#   chrY.fa.gz  UCSC hg38, https://hgdownload.soe.ucsc.edu/goldenPath/hg38/chromosomes/
#   VCF         1000 Genomes 30x (NYGC) chrY raw call set, sample HG00096
#               https://ftp.1000genomes.ebi.ac.uk/vol1/ftp/data_collections/1000G_2504_high_coverage/
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
dest="${1:-$repo/test_data}/yleaf"

ref_url="https://hgdownload.soe.ucsc.edu/goldenPath/hg38/chromosomes/chrY.fa.gz"
ref_md5="d26954bb71ff5e3b8f794fa4c61bfb15"
vcf_url="https://ftp.1000genomes.ebi.ac.uk/vol1/ftp/data_collections/1000G_2504_high_coverage/working/20201028_3202_raw_GT_with_annot/20201028_CCDG_14151_B01_GRM_WGS_2020-08-05_chrY.recalibrated_variants.vcf.gz"
sample="HG00096"
region="${NFM_YLEAF_REGION:-chrY:14000000-15000000}"
# md5 of the data lines for the default region (recorded 2026-11-26); set NFM_YLEAF_MD5= when changing the region
records_md5="${NFM_YLEAF_MD5-8979c5faaa332570c04ed213d08920f1}"

mkdir -p "$dest"
tmp=$(mktemp -d "$dest/.fetch.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

check_md5() { [ "$(md5sum "$1" | cut -d' ' -f1)" = "$2" ]; }
records() { bcftools view -H "$1" | md5sum | cut -d' ' -f1; }

if [ -f "$dest/chrY.fa.gz" ] && check_md5 "$dest/chrY.fa.gz" "$ref_md5"; then
    echo "kept     $dest/chrY.fa.gz"
else
    curl --fail --silent --show-error --location --retry 5 --retry-delay 10 -o "$tmp/chrY.fa.gz" "$ref_url"
    check_md5 "$tmp/chrY.fa.gz" "$ref_md5" || { echo "ERROR: checksum mismatch for chrY.fa.gz" >&2; exit 1; }
    mv "$tmp/chrY.fa.gz" "$dest/chrY.fa.gz"
    echo "fetched  $dest/chrY.fa.gz"
fi

vcf="$dest/$sample.chrY.window.vcf.gz"
if [ -f "$vcf" ] && { [ -z "$records_md5" ] || [ "$(records "$vcf")" = "$records_md5" ]; }; then
    echo "kept     $vcf"
else
    attempt=1
    # bcftools stores the remote index in the working directory
    until (cd "$tmp" && bcftools view --no-version -r "$region" -s "$sample" -Oz -o window.vcf.gz "$vcf_url"); do
        [ "$attempt" -ge 4 ] && { echo "ERROR: could not read the remote VCF" >&2; exit 1; }
        sleep $((15 * attempt)); attempt=$((attempt + 1))
    done
    n=$(bcftools view -H "$tmp/window.vcf.gz" | wc -l)
    [ "$n" -gt 0 ] || { echo "ERROR: no records fetched" >&2; exit 1; }
    got=$(records "$tmp/window.vcf.gz")
    if [ -n "$records_md5" ] && [ "$got" != "$records_md5" ]; then
        echo "ERROR: records differ from the expected checksum (got $got)" >&2; exit 1
    fi
    bcftools index --tbi "$tmp/window.vcf.gz"
    mv "$tmp/window.vcf.gz" "$vcf"; mv "$tmp/window.vcf.gz.tbi" "$vcf.tbi"
    echo "fetched  $vcf ($n records, records md5 $got)"
fi
