# nf-modules

Biodatum's Nextflow Bricks: Nextflow DSL2 modules for genomics tools that [nf-core/modules](https://github.com/nf-core/modules) does not cover.

> **Status: in preparation.** No module is released yet.

## Principles
- Conda first: every module carries its own `environment.yml` with exact pins. A container line is added only where a public image exists.
- One tool per module, following the nf-core module layout so that `nf-core` tools can install them.
- Fail loudly: strict shell options and output checks.
- Tested with public data only.

If a module already exists in nf-core, use that one.

## Planned for v0.1
| Module | Tool | Tool licence |
|---|---|---|
| `yleaf/predict` | Yleaf | GPL-3.0 |
| `flare` | FLARE | Apache-2.0 |
| `craq` | CRAQ | MIT |
| `inspector` | Inspector | MIT |
| `yak/qv` | yak | MIT |
| `samtools/mapqdist`, `samtools/bamtocram`, `samtools/cramtobam`, `samtools/fetchcramregion` | samtools | MIT |

## Layout
```
modules/biodatum/<tool>/<subcommand>/   main.nf, environment.yml, meta.yml, tests/
subworkflows/biodatum/
tests/config/                           settings for nf-test
```

## Licence
The code in this repository is MIT licensed (see `LICENSE`). Each wrapped tool keeps its own licence, listed above; no tool source code or binaries are included here.
