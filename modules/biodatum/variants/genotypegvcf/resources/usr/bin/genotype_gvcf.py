#!/usr/bin/env python
"""Genotype panel sites from a single-sample GVCF, including sites inside homozygous-reference blocks."""
import sys
import pysam

sites, gvcf, out = sys.argv[1:4]
g = pysam.VariantFile(gvcf)
with open(out, "w") as o:
    o.write("rsid\tshort_gt\tdp\tgq\n")
    for line in open(sites):
        rsid, chrom, pos, ref, alt = line.rstrip("\n").split("\t")
        pos = int(pos)
        gt, dp, gq = "no_call", "NA", "NA"
        for r in g.fetch(chrom, pos - 1, pos):
            x = r.samples[0]
            called = x["GT"]
            if None in called:
                continue
            dp = x.get("DP", x.get("MIN_DP", "NA"))
            gq = x.get("GQ", "NA")
            if all(a == 0 for a in called):
                gt = f"{ref}/{ref}"
            elif r.pos == pos:
                gt = "/".join(r.alleles[a] for a in called)
            else:
                gt = "overlapping_variant"
                continue
            if r.pos == pos:
                break
        o.write(f"{rsid}\t{gt}\t{dp}\t{gq}\n")
