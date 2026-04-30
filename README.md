# MCMExplorer

MCMExplorer is a full-stack bioinformatics course project for analysis of the
MCM2-MCM7 gene family in tumor versus normal RNA-seq cohorts from the recount
resource and TCGA. The repository combines a reproducible R pipeline for
differential expression and pathway analysis with a static browser dashboard for
interactive inspection of outputs.

## Project Structure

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
└── README.md
```

## Scientific Overview

The MCM2-MCM7 complex forms the core replicative helicase that licenses and
unwinds DNA replication origins. In solid tumors, elevated expression of this
family is frequently associated with proliferative pressure, cell-cycle
reactivation, and replication stress. This workflow is structured to test that
hypothesis in a matched tumor-normal TCGA cohort by integrating:

- cohort-level quality control and normalization
- genome-wide differential expression with explicit MCM family highlighting
- family-restricted co-expression changes between tumor and normal tissue
- a six-gene MCM module score per sample
- enrichment analysis over significant and ranked transcriptome-wide changes

Expected biological behavior in proliferative tumors is coordinated upregulation
of MCM family members in tumor tissue, elevated module scores, and enrichment of
DNA replication, cell-cycle, and mitotic pathways.

## Running the Analysis Pipeline

1. Start R in the project root: `/Users/nikhilsrinivas/Documents/Playground/mcm-explorer`
2. Run the pipeline:

```r
source("analysis/pipeline.R")
```

3. Optional: render the report wrapper:

```r
rmarkdown::render("analysis/pipeline.Rmd")
```

The pipeline will install missing CRAN and Bioconductor dependencies, download a
matched TCGA cohort through the current `recount3` Bioconductor interface, and
write all figures and tables to the `outputs/` directory.

## Dashboard Usage

Open [/Users/nikhilsrinivas/Documents/Playground/mcm-explorer/dashboard/index.html](/Users/nikhilsrinivas/Documents/Playground/mcm-explorer/dashboard/index.html)
directly or serve the repository root with:

```bash
python -m http.server
```

Then navigate to `http://localhost:8000/mcm-explorer/dashboard/`.

Notes:

- In HTTP mode, the dashboard loads `../outputs/*` automatically.
- In `file://` mode, some browsers block CSV reads from disk. The dashboard
  therefore includes a `Select Outputs Folder` action that uses the File System
  Access API when available.
- The dashboard is static and does not require Node.js or a build step.

## Outputs

After a successful run, the `outputs/` directory should contain:

- `de_results.csv`
- `mcm_family_results.csv`
- `corr_tumor.csv`
- `corr_normal.csv`
- `fisher_z_results.csv`
- `module_scores.csv`
- `module_score_summary.csv`
- `gsea_results.csv`
- `metadata.csv`
- `dataset_summary.csv`
- `sessionInfo.txt`
- `pca_plot.png`
- `hierarchical_clustering.png`
- `volcano_plot.png`
- `mcm_family_fc.png`
- `corr_heatmaps.png`
- `corr_heatmap_tumor.png`
- `corr_heatmap_normal.png`
- `mcm_module_score.png`
- `pathway_dotplot.png`

## Dependencies

Primary R packages:

- `recount3`
- `DESeq2`
- `clusterProfiler`
- `org.Hs.eg.db`
- `enrichplot`
- `ggplot2`
- `pheatmap`
- `patchwork`
- `dplyr`
- `readr`
- `rmarkdown`

## Notes on Reproducibility

The pipeline sets `set.seed(42)`, exports `sessionInfo()`, and comments each
major analytical step with the biological rationale for the transformation or
statistical test. Figures are saved at 300 dpi with explicit dimensions to
support course-report and poster use.
