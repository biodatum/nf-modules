# nf-modules

Biodatum's Nextflow Bricks: Nextflow DSL2 modules for genomics tools that [nf-core/modules](https://github.com/nf-core/modules) does not cover, and our own single-step scripts that are useful outside the pipeline they were written for (documented input and output formats). Glue code stays in its workflow.

> **Release v0.4.0.** Every module passes `nf-core modules lint` and its tests with conda/mamba and, since 2026-12-23, with Docker (both run in CI); `test-status.json` records what else was checked. Changes since v0.3.0: `yak/qv` and `craq` are generated from the Pipeline Builder, with known-answer tests that also pass with Docker.

## Principles
- Conda first: every module carries its own `environment.yml` with exact pins. The `container` lines (public images, required by `nf-core` lint) are a convenience and have not been tested.
- One tool per module, following the nf-core module layout so that `nf-core` tools can install them.
- Fail loudly: strict shell options and output checks.
- Tested with public data only.
- **Module rule (2026-12-02): every process carries its expected command line as a comment directly above it** (`// Command line:` followed by `//   ` lines). Write the main commands as one would type them: `<placeholders>` for inputs and values, `[...]` for optional parts, `[args]` for `task.ext.args` (`[args:<default>]` if the module has one); checks, logging and version lines are left out. Update it with every change to the script, then run `bin/check_command_comments.py` (it finds missing blocks and programs or flags the module does not use; it cannot tell whether the comment is complete).
- **Methods rule (2026-12-21): the same comment block carries a `// Methods:` paragraph** that can be pasted into a methods section: tool and exact version, the settings that matter, what was done (past tense), and the citation with DOI. Biodatum's builder and learn site assemble the methods text of a pipeline from these paragraphs, so write them for a reader who has not seen the code. `workflows/bin/check_command_comments.py` warns about processes without one (`--strict` fails). Existing modules are being retrofitted.

If a module already exists in nf-core, use that one.

## Modules
| Module | Does | Tool version | Tool licence |
|---|---|---|---|
| `yak/qv` | k-mer consensus quality value of an assembly | yak 0.1 | MIT |
| `craq` | clipping-based assembly quality (AQI) | CRAQ 1.0.9 | MIT |
| `inspector` | long-read assembly evaluation | Inspector 1.3.1 | MIT |
| `flare` | local ancestry for one chromosome | FLARE 0.6.0 (jar supplied by the user), OpenJDK 23.0.2 | Apache-2.0 |
| `samtools/mapqdist` | records by contig class, flags and mapping quality | samtools 1.20 | MIT |
| `samtools/bamtocram` | lossless BAM to CRAM with record verification | samtools 1.20 | MIT |
| `samtools/cramtobam` | CRAM to indexed BAM with record count check | samtools 1.20 | MIT |
| `samtools/fetchcramregion` | regions of a remote CRAM/BAM into a small BAM | samtools 1.20 | MIT |
| `yleaf/predict` | Y-chromosome haplogroup (BAM, CRAM or VCF) | Yleaf 4.1.6 | GPL-3.0 |
| `variants/resolvesites` | positions and alleles of a list of rsIDs, taken from a local dbSNP VCF | GNU Awk 5.3.1 | GPL-3.0-or-later |
| `variants/genotypegvcf` | genotypes of listed sites from a single-sample GVCF, including homozygous-reference blocks | pysam 0.23.3 | MIT |
| `variants/countlong` | allele counts per listed site in a long-read alignment, and the allele carried by each read | pysam 0.23.3 | MIT |
| `variants/haplotypes` | haplotypes of grouped sites, counted over reads that span all sites of a group | pysam 0.23.3 | MIT |

Modules that ship a script (`variants/genotypegvcf`, `countlong`, `haplotypes`) need `nextflow.enable.moduleBinaries = true` in the pipeline config.

## Install into a pipeline
```
nf-core modules --git-remote https://github.com/biodatum/nf-modules.git install <module>
```
(Tested with the `variants/*` modules and nf-core/tools 4.2.2.)

## Generated modules
`yak/qv` and `craq` are written by the Biodatum pipeline builder from the tool definitions that its tested pipelines run (`spec/tools/` there): change them there, not here. Their scripts are in `templates/`. Their tests also pass with Docker (`--profile docker`).

## Exact environments (lock files)
Each module also has `.conda-lock/linux_amd64.txt`, an explicit list of every package (URL and MD5) solved from its `environment.yml` (linux-64 only). `main.nf` uses `environment.yml` by default. To build the locked environment:
```
mamba create -n <name> --file modules/biodatum/<module>/.conda-lock/linux_amd64.txt
```
or point the process to it in your pipeline config: `process { withName: 'YAK_QV' { conda = '<path>/.conda-lock/linux_amd64.txt' } }`.
Regenerate after changing an `environment.yml`: `bin/update_locks.sh` (conda-lock 4.1.0).

## Test
```
bin/fetch_test_data.sh      # once; needs curl and bcftools (public data for yleaf/predict, into test_data/)
nf-test test modules/biodatum --profile mamba
nf-core modules lint --all
```
Test data are public: nf-core/test-datasets at a pinned commit; the FLARE test also downloads `flare.jar` from its authors' (unversioned) URL and uses public 1000 Genomes sample identifiers as its reference panel. The Yleaf test data (UCSC chromosome Y and a window of the public 1000 Genomes sample HG00096) are fetched by `bin/fetch_test_data.sh` and are not stored in the repository; set `NFM_TESTDATA` to keep them elsewhere.

## Layout
```
modules/biodatum/<tool>/<subcommand>/   main.nf, environment.yml, meta.yml, tests/
subworkflows/biodatum/
tests/config/                           settings for nf-test
```

## Licence
The code in this repository is MIT licensed (see `LICENSE`). Each wrapped tool keeps its own licence, listed above; no tool source code or binaries are included here.
