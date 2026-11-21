# MCMExplorer

MCMExplorer is a bioinformatics project for analysis of the **MCM2-MCM7 gene
family** in **tumor versus normal RNA-seq data** from **TCGA-KIRC** using the
**recount3** resource. The repository combines a reproducible R pipeline with a
static results dashboard and presentation materials for course-ready scientific
communication.

## Highlights

- Matched tumor-normal transcriptomic analysis in **TCGA-KIRC**
- Reproducible **R / Bioconductor** workflow built around **DESeq2**
- Family-level analysis of **MCM2-MCM7** differential expression
- Tumor vs. normal **co-expression** comparison with Fisher z-tests
- **MCM module score** per sample using z-normalized VST expression
- **GO / KEGG enrichment** and **GSEA** for transcriptome-wide interpretation
- Static **dashboard**, **presentation deck**, and **speaker script**

## Repository Structure

```text
mcm-explorer/
├── analysis/
│   ├── install_packages.R
│   ├── pipeline.R
│   └── pipeline.Rmd
├── dashboard/
│   ├── app.js
│   ├── index.html
│   └── style.css
├── outputs/
├── presentation/
└── README.md
```

## Scientific Overview

The **MCM2-MCM7 complex** forms the core replicative helicase required for DNA
replication origin licensing and unwinding. Because tumor cells frequently show
increased proliferation and replication stress, MCM-family expression can serve
as a useful readout of cell-cycle dysregulation.

This project tests whether tumor tissue shows:

- increased MCM-family expression
- altered MCM-family co-expression structure
- elevated aggregate MCM module activity
- broader pathway shifts consistent with tumor-associated biology

## Main Results From the Included Run

Analysis of **605 TCGA-KIRC samples** (one per patient and tissue type):

- **533 tumor**
- **72 normal**, each matched to a tumor from the same patient

Differential expression is tested within those **72 matched pairs**.

Key findings:

- **MCM5, MCM7, MCM2, and MCM6** were significantly upregulated in tumor;
  **MCM4** was modestly lower (log2FC -0.31) and **MCM3** was unchanged
- the **MCM module score** was significantly higher in tumor samples, including
  within matched pairs (paired Wilcoxon p = 1.7e-9)
- several MCM gene-pair correlations differed between tumor and normal tissue
  (Fisher z-test, BH-adjusted)
- enrichment results highlighted immune activation and chemotaxis (up) and
  fatty acid oxidation and TCA cycle (down)

## Running the Analysis

From the project root:

```r
source("analysis/pipeline.R")
```

Optional report rendering:

```r
rmarkdown::render("analysis/pipeline.Rmd")
```

The pipeline:

- installs missing CRAN and Bioconductor dependencies
- downloads TCGA-KIRC data through `recount3` (cached in `data/`) and converts
  its base-pair coverage to read counts with `compute_read_counts()`
- keeps one sample per patient and tissue type
- performs normalization, QC, paired DE analysis (`~ patient + phenotype`), co-expression analysis, module
  scoring, and enrichment analysis
- writes figures and tables to `outputs/`

## Dashboard

The dashboard lives in [dashboard/index.html](dashboard/index.html).

To serve locally:

```bash
python3 -m http.server 8000
```

Then open:

```text
http://127.0.0.1:8000/dashboard/
```

Features:

- sticky section navigation
- sortable and filterable result tables
- embedded analysis figures
- per-section result downloads
- local-file compatibility fallback

## Presentation Materials

The repository includes:

- browser presentation in [presentation/index.html](presentation/index.html)
- PowerPoint deck, generated with `python presentation/generate_pptx.py`
- speaker notes in `presentation/speaker_notes.md`
- full talk track in `presentation/presentation_script.md`

## Outputs

Representative outputs include:

- `de_results.csv`
- `mcm_family_results.csv`
- `corr_tumor.csv`
- `corr_normal.csv`
- `fisher_z_results.csv`
- `module_scores.csv`
- `module_score_summary.csv`
- `gsea_results.csv`
- `go_enrichment_results.csv`
- `kegg_enrichment_results.csv`
- `pca_plot.png`
- `volcano_plot.png`
- `mcm_family_fc.png`
- `corr_heatmap_tumor.png`
- `corr_heatmap_normal.png`
- `mcm_module_score.png`
- `pathway_dotplot.png`

## Core Dependencies

- `recount3`
- `DESeq2`
- `clusterProfiler`
- `org.Hs.eg.db`
- `enrichplot`
- `ggplot2`
- `pheatmap`
- `dplyr`
- `readr`
- `rmarkdown`

## Reproducibility

The pipeline:

- sets `set.seed(42)`
- exports `sessionInfo()`
- documents the biological rationale for each major analysis block
- saves publication-quality figures at explicit dimensions and 300 dpi

## License

This repository is released under the **MIT License**. See [LICENSE](LICENSE).
