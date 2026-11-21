suppressPackageStartupMessages({
  path_candidates <- c(
    file.path("analysis", "install_packages.R"),
    "install_packages.R"
  )
  helper_path <- path_candidates[file.exists(path_candidates)][1]
  if (is.na(helper_path)) {
    stop("Could not locate analysis/install_packages.R")
  }
  source(helper_path)
  library(recount3)
  library(DESeq2)
  library(SummarizedExperiment)
  library(clusterProfiler)
  library(org.Hs.eg.db)
  library(enrichplot)
  library(ggplot2)
  library(ggrepel)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(stringr)
  library(purrr)
  library(pheatmap)
  library(patchwork)
  library(tibble)
})

set.seed(42)

project_root <- if (dir.exists("analysis") && dir.exists("dashboard")) {
  normalizePath(".", mustWork = TRUE)
} else if (basename(normalizePath(".", mustWork = TRUE)) == "analysis") {
  normalizePath("..", mustWork = TRUE)
} else {
  normalizePath(".", mustWork = TRUE)
}

output_dir <- file.path(project_root, "outputs")
data_dir <- file.path(project_root, "data")
dir.create(output_dir, showWarnings = FALSE, recursive = TRUE)
dir.create(data_dir, showWarnings = FALSE, recursive = TRUE)

project_id <- "TCGA-KIRC"
recount3_project <- "KIRC"
mcm_genes <- paste0("MCM", 2:7)

save_plot <- function(filename, plot_obj, width = 8, height = 6, dpi = 300) {
  ggsave(
    filename = file.path(output_dir, filename),
    plot = plot_obj,
    width = width,
    height = height,
    dpi = dpi,
    bg = "white"
  )
}

fisher_z_compare <- function(r1, n1, r2, n2) {
  safe_clip <- function(x) pmin(pmax(x, -0.999999), 0.999999)
  r1 <- safe_clip(r1)
  r2 <- safe_clip(r2)
  z1 <- atanh(r1)
  z2 <- atanh(r2)
  se <- sqrt((1 / (n1 - 3)) + (1 / (n2 - 3)))
  z_stat <- (z1 - z2) / se
  p_value <- 2 * pnorm(-abs(z_stat))
  tibble(z_stat = z_stat, p_value = p_value)
}

extract_recount_metadata <- function(se_obj) {
  md <- as.data.frame(colData(se_obj))
  get_md_col <- function(name) {
    if (name %in% colnames(md)) as.character(md[[name]]) else rep(NA_character_, nrow(md))
  }
  md <- md |>
    mutate(
      sample_id = colnames(se_obj),
      sample_type_raw = coalesce(
        get_md_col("tcga.gdc_cases.samples.sample_type"),
        get_md_col("tcga.cgc_sample_sample_type"),
        get_md_col("tcga.sample_type"),
        get_md_col("recount_pred.curated.tissue"),
        get_md_col("gdc_cases.samples.sample_type"),
        get_md_col("gdc_cases.project.name"),
        get_md_col("characteristics")
      ),
      phenotype = case_when(
        str_detect(str_to_lower(sample_type_raw), "solid tissue normal|normal") ~ "Normal",
        str_detect(str_to_lower(sample_type_raw), "primary tumor|tumou?r|metastatic") ~ "Tumor",
        TRUE ~ NA_character_
      ),
      barcode = coalesce(get_md_col("tcga.tcga_barcode"), sample_id),
      patient_id = coalesce(get_md_col("tcga.gdc_cases.submitter_id"), substr(barcode, 1, 12)),
      sex = coalesce(
        get_md_col("tcga.gdc_cases.demographic.gender"),
        get_md_col("tcga.cgc_case_gender"),
        get_md_col("tcga.gender"),
        get_md_col("gdc_cases.demographic.gender"),
        get_md_col("recount_pred.sex"),
        NA_character_
      ),
      batch = coalesce(
        get_md_col("tcga.cgc_case_batch_number"),
        get_md_col("tcga.gdc_cases.samples.portions.analytes.aliquots.submitter_id"),
        get_md_col("tcga.tcga_barcode"),
        get_md_col("gdc_cases.samples.portions.analytes.aliquots.submitter_id"),
        get_md_col("gdc_cases.project.project_id"),
        NA_character_
      )
    )
  md
}

make_pca_plot <- function(vst_mat, metadata_df) {
  pcs <- prcomp(t(vst_mat), scale. = FALSE)
  percent_var <- round(100 * (pcs$sdev^2 / sum(pcs$sdev^2))[1:2], 1)
  pca_df <- as_tibble(pcs$x[, 1:2], rownames = "sample_id") |>
    left_join(metadata_df, by = "sample_id")

  ggplot(pca_df, aes(PC1, PC2, color = phenotype)) +
    geom_point(size = 3, alpha = 0.9) +
    scale_color_manual(values = c(Tumor = "#d62728", Normal = "#1f77b4")) +
    labs(
      title = paste("PCA of VST Expression:", project_id),
      x = paste0("PC1 (", percent_var[1], "%)"),
      y = paste0("PC2 (", percent_var[2], "%)")
    ) +
    theme_minimal(base_size = 12)
}

make_cluster_plot <- function(vst_mat, metadata_df) {
  dist_mat <- dist(t(vst_mat))
  hc <- hclust(dist_mat, method = "ward.D2")
  png(file.path(output_dir, "hierarchical_clustering.png"), width = 2400, height = 1800, res = 300)
  plot(
    hc,
    labels = metadata_df$phenotype[match(hc$labels, metadata_df$sample_id)],
    main = paste("Hierarchical Clustering:", project_id),
    xlab = "",
    sub = ""
  )
  dev.off()
  invisible(hc)
}

message("Downloading recount resource data for ", project_id, " via recount3...")

# Biological rationale:
# TCGA projects with both solid tissue normal and tumor specimens enable direct
# contrasts that are more interpretable for dysregulated replication programs.
# recount3 is the current Bioconductor interface for this resource family and
# exposes TCGA cohorts by cancer type. We keep only samples confidently
# annotated as Tumor or Normal and exclude samples with ambiguous phenotype
# labels from downstream modeling.
human_projects <- recount3::available_projects()
project_info <- subset(
  human_projects,
  project == recount3_project & file_source == "tcga" & project_type == "data_sources"
)

if (nrow(project_info) == 0) {
  stop("Could not locate the requested TCGA project in recount3.")
}

# Cache the multi-GB download so reruns do not fetch it again (data/ is gitignored).
rse_cache <- file.path(data_dir, paste0("rse_gene_", recount3_project, ".rds"))
if (file.exists(rse_cache)) {
  rse_gene <- readRDS(rse_cache)
} else {
  rse_gene <- recount3::create_rse(project_info)
  saveRDS(rse_gene, rse_cache)
}

# Statistical rationale:
# TCGA contains repeat aliquots of the same patient's tissue (and a few aliquots
# sequenced twice). Keeping them would count one patient as several independent
# samples, so we keep one sample per patient and phenotype, preferring the
# lowest barcode (vial A / first portion).
metadata <- extract_recount_metadata(rse_gene) |>
  filter(!is.na(phenotype)) |>
  arrange(patient_id, phenotype, barcode) |>
  distinct(patient_id, phenotype, .keep_all = TRUE) |>
  mutate(
    phenotype = factor(phenotype, levels = c("Normal", "Tumor")),
    sex = factor(if_else(is.na(sex) | sex == "", "Unknown", sex)),
    batch = factor(if_else(is.na(batch) | batch == "", "Unknown", batch))
  )

rse_gene <- rse_gene[, metadata$sample_id]

# Patients with both a tumor and a normal sample (after de-duplication).
paired_patients <- metadata |>
  count(patient_id) |>
  filter(n == 2) |>
  pull(patient_id)

# recount3 stores base-pair coverage, not read counts; DESeq2 needs read counts.
# compute_read_counts() divides by each sample's average mapped read length.
counts_mat <- recount3::compute_read_counts(rse_gene, round = TRUE)
gene_info <- as.data.frame(rowData(rse_gene))
get_gene_col <- function(name) {
  if (name %in% colnames(gene_info)) gene_info[[name]] else rep(NA_character_, nrow(gene_info))
}
gene_symbols <- coalesce(
  get_gene_col("gene_name"),
  get_gene_col("gene_id"),
  rownames(gene_info)
)
rownames(counts_mat) <- make.unique(gene_symbols)

# Biological rationale:
# Genes with negligible counts across the cohort typically represent technical
# noise rather than stable transcriptional programs. Following the DESeq2
# vignette, a gene must reach 10 reads in at least as many samples as the
# smallest group (the normals).
smallest_group <- min(table(metadata$phenotype))
keep_genes <- rowSums(counts_mat >= 10) >= smallest_group
counts_filt <- counts_mat[keep_genes, ]

# This all-sample object feeds VST, QC, co-expression and the module score.
dds <- DESeqDataSetFromMatrix(
  countData = counts_filt,
  colData = metadata,
  design = ~ phenotype
)

dds <- estimateSizeFactors(dds)
norm_counts <- counts(dds, normalized = TRUE)
vst_obj <- vst(dds, blind = FALSE)
vst_mat <- assay(vst_obj)

pca_plot <- make_pca_plot(vst_mat, metadata)
save_plot("pca_plot.png", pca_plot, width = 8, height = 6)
hc <- make_cluster_plot(vst_mat, metadata)

outlier_threshold <- 3

sample_dist_matrix <- as.matrix(dist(t(vst_mat)))
mean_sample_distance <- rowMeans(sample_dist_matrix)
distance_z <- as.numeric(scale(mean_sample_distance))
names(distance_z) <- names(mean_sample_distance)
outlier_ids <- names(distance_z)[distance_z > outlier_threshold]

qc_summary <- tibble(
  project_id = project_id,
  n_samples = ncol(vst_mat),
  n_tumor = sum(metadata$phenotype == "Tumor"),
  n_normal = sum(metadata$phenotype == "Normal"),
  n_patients = n_distinct(metadata$patient_id),
  n_pairs = length(paired_patients),
  possible_outliers = if (length(outlier_ids)) paste(unique(outlier_ids), collapse = "; ") else "None detected"
)

write_csv(metadata, file.path(output_dir, "metadata.csv"))
write_csv(qc_summary, file.path(output_dir, "dataset_summary.csv"))

# Statistical rationale:
# Every normal sample has a tumor sample from the same patient. Testing within
# patients (~ patient_id + phenotype) removes between-patient variation and
# absorbs case-level batch, which is otherwise partly confounded with
# phenotype (normals come from only a few batches).
paired_md <- metadata |>
  filter(patient_id %in% paired_patients) |>
  mutate(patient_id = factor(patient_id))

dds_paired <- DESeqDataSetFromMatrix(
  countData = counts_filt[, paired_md$sample_id],
  colData = paired_md,
  design = ~ patient_id + phenotype
)
dds_paired <- DESeq(dds_paired)
res <- results(dds_paired, contrast = c("phenotype", "Tumor", "Normal")) |>
  as.data.frame() |>
  rownames_to_column("gene") |>
  as_tibble() |>
  mutate(is_mcm = gene %in% mcm_genes)

write_csv(res, file.path(output_dir, "de_results.csv"))

volcano_plot <- res |>
  mutate(
    neg_log10_padj = -log10(padj),
    highlight = if_else(is_mcm, "MCM2-7", "Background")
  ) |>
  arrange(is_mcm) |>  # draw MCM points last so the background does not hide them
  ggplot(aes(log2FoldChange, neg_log10_padj)) +
  geom_point(aes(color = highlight), alpha = 0.6, size = 1.8, na.rm = TRUE) +
  geom_text_repel(
    data = ~ dplyr::filter(.x, is_mcm),
    aes(label = gene),
    size = 3.2,
    max.overlaps = Inf,
    na.rm = TRUE
  ) +
  scale_color_manual(values = c(`MCM2-7` = "#e63946", Background = "#8d99ae")) +
  labs(
    title = paste("Differential Expression:", project_id),
    x = "log2 Fold Change (Tumor vs Normal)",
    y = expression(-log[10]("adjusted p-value"))
  ) +
  theme_minimal(base_size = 12)
save_plot("volcano_plot.png", volcano_plot, width = 9, height = 6)

mcm_results <- res |>
  filter(gene %in% mcm_genes) |>
  transmute(
    gene,
    log2FC = log2FoldChange,
    SE = lfcSE,
    padj,
    significant = if_else(!is.na(padj) & padj < 0.05, "Yes", "No")
  ) |>
  arrange(desc(log2FC))

write_csv(mcm_results, file.path(output_dir, "mcm_family_results.csv"))

mcm_fc_plot <- mcm_results |>
  ggplot(aes(x = reorder(gene, log2FC), y = log2FC, color = significant)) +
  geom_segment(aes(xend = gene, y = 0, yend = log2FC), linewidth = 1.1) +
  geom_point(size = 3.5) +
  geom_errorbar(aes(ymin = log2FC - SE, ymax = log2FC + SE), width = 0.15) +
  coord_flip() +
  scale_color_manual(values = c(Yes = "#d62828", No = "#457b9d")) +
  labs(
    title = "MCM Family Differential Expression",
    x = "Gene",
    y = "log2 Fold Change +/- SE"
  ) +
  theme_minimal(base_size = 12)
save_plot("mcm_family_fc.png", mcm_fc_plot, width = 7, height = 4.5)

mcm_vst <- vst_mat[rownames(vst_mat) %in% mcm_genes, , drop = FALSE]
tumor_ids <- metadata$sample_id[metadata$phenotype == "Tumor"]
normal_ids <- metadata$sample_id[metadata$phenotype == "Normal"]

corr_tumor <- cor(t(mcm_vst[, tumor_ids, drop = FALSE]), method = "pearson", use = "pairwise.complete.obs")
corr_normal <- cor(t(mcm_vst[, normal_ids, drop = FALSE]), method = "pearson", use = "pairwise.complete.obs")

write_csv(as.data.frame(corr_tumor) |> rownames_to_column("gene"), file.path(output_dir, "corr_tumor.csv"))
write_csv(as.data.frame(corr_normal) |> rownames_to_column("gene"), file.path(output_dir, "corr_normal.csv"))

pairs_tbl <- combn(rownames(mcm_vst), 2, simplify = FALSE) |>
  map_dfr(function(pair) {
    tumor_r <- corr_tumor[pair[1], pair[2]]
    normal_r <- corr_normal[pair[1], pair[2]]
    fisher_stats <- fisher_z_compare(tumor_r, length(tumor_ids), normal_r, length(normal_ids))
    tibble(
      pair = paste(pair, collapse = " vs "),
      r_tumor = tumor_r,
      r_normal = normal_r,
      z_stat = fisher_stats$z_stat,
      p_value = fisher_stats$p_value
    )
  }) |>
  mutate(p_adj = p.adjust(p_value, method = "BH"))  # 15 pairs tested at once

write_csv(pairs_tbl, file.path(output_dir, "fisher_z_results.csv"))

tumor_heatmap <- pheatmap(
  corr_tumor,
  main = "Tumor MCM Correlation",
  color = colorRampPalette(c("#1d3557", "#f1faee", "#e63946"))(100),
  silent = TRUE
)
normal_heatmap <- pheatmap(
  corr_normal,
  main = "Normal MCM Correlation",
  color = colorRampPalette(c("#1d3557", "#f1faee", "#457b9d"))(100),
  silent = TRUE
)

png(file.path(output_dir, "corr_heatmaps.png"), width = 3600, height = 1800, res = 300)
grid::grid.newpage()
grid::pushViewport(grid::viewport(layout = grid::grid.layout(1, 2)))
print(tumor_heatmap$gtable, vp = grid::viewport(layout.pos.row = 1, layout.pos.col = 1))
print(normal_heatmap$gtable, vp = grid::viewport(layout.pos.row = 1, layout.pos.col = 2))
dev.off()

png(file.path(output_dir, "corr_heatmap_tumor.png"), width = 1800, height = 1800, res = 300)
grid::grid.draw(tumor_heatmap$gtable)
dev.off()

png(file.path(output_dir, "corr_heatmap_normal.png"), width = 1800, height = 1800, res = 300)
grid::grid.draw(normal_heatmap$gtable)
dev.off()

# Biological rationale:
# A module score summarizes coordinated family-wide expression, which is useful
# for contrasting proliferative tone between tumor and normal tissues.
mcm_z <- t(scale(t(mcm_vst)))
module_scores <- tibble(
  sample_id = colnames(mcm_z),
  module_score = colMeans(mcm_z, na.rm = TRUE)
) |>
  left_join(metadata, by = "sample_id")

module_wilcox <- wilcox.test(module_score ~ phenotype, data = module_scores)

# Within-patient comparison on the matched pairs (signed-rank test).
paired_scores <- module_scores |>
  filter(patient_id %in% paired_patients) |>
  select(patient_id, phenotype, module_score) |>
  pivot_wider(names_from = phenotype, values_from = module_score)
module_paired_wilcox <- wilcox.test(paired_scores$Tumor, paired_scores$Normal, paired = TRUE)

module_summary <- module_scores |>
  group_by(phenotype) |>
  summarise(
    n = n(),
    median_module_score = median(module_score, na.rm = TRUE),
    .groups = "drop"
  ) |>
  mutate(
    wilcoxon_p_value = module_wilcox$p.value,
    paired_wilcoxon_p_value = module_paired_wilcox$p.value,
    n_pairs = nrow(paired_scores)
  )

write_csv(module_scores, file.path(output_dir, "module_scores.csv"))
write_csv(module_summary, file.path(output_dir, "module_score_summary.csv"))

module_plot <- ggplot(module_scores, aes(phenotype, module_score, fill = phenotype)) +
  geom_boxplot(width = 0.55, alpha = 0.85, outlier.shape = NA) +
  geom_jitter(width = 0.12, size = 1.6, alpha = 0.6) +
  scale_fill_manual(values = c(Normal = "#1f77b4", Tumor = "#d62728")) +
  annotate(
    "text",
    x = 1.5,
    y = max(module_scores$module_score, na.rm = TRUE) + 0.2,
    label = paste0("Wilcoxon p = ", signif(module_wilcox$p.value, 3))
  ) +
  labs(
    title = "MCM Module Score by Phenotype",
    x = NULL,
    y = "Mean z-scored VST expression"
  ) +
  theme_minimal(base_size = 12) +
  theme(legend.position = "none")
save_plot("mcm_module_score.png", module_plot, width = 6, height = 5)

sig_genes <- res |>
  filter(!is.na(padj), padj < 0.05, abs(log2FoldChange) > 1)

# Over-representation must be judged against the genes that could have been
# called significant (expressed and tested), not the whole genome.
universe_map <- suppressWarnings(
  bitr(
    res$gene[!is.na(res$padj)],
    fromType = "SYMBOL",
    toType = "ENTREZID",
    OrgDb = org.Hs.eg.db
  )
)

entrez_map <- if (nrow(sig_genes) > 0) {
  suppressWarnings(
    bitr(
      sig_genes$gene,
      fromType = "SYMBOL",
      toType = "ENTREZID",
      OrgDb = org.Hs.eg.db
    )
  )
} else {
  tibble(SYMBOL = character(), ENTREZID = character())
}

go_enrich <- if (nrow(entrez_map) > 0) {
  enrichGO(
    gene = entrez_map$ENTREZID,
    universe = universe_map$ENTREZID,
    OrgDb = org.Hs.eg.db,
    keyType = "ENTREZID",
    ont = "BP",
    pAdjustMethod = "BH",
    readable = TRUE
  )
} else {
  NULL
}

kegg_enrich <- if (nrow(entrez_map) > 0) {
  enrichKEGG(
    gene = entrez_map$ENTREZID,
    universe = universe_map$ENTREZID,
    organism = "hsa",
    pAdjustMethod = "BH"
  )
} else {
  NULL
}

gene_map <- suppressWarnings(
  bitr(
    unique(res$gene),
    fromType = "SYMBOL",
    toType = "ENTREZID",
    OrgDb = org.Hs.eg.db
  )
)

ranked_list <- res |>
  filter(!is.na(stat)) |>
  distinct(gene, .keep_all = TRUE) |>
  inner_join(gene_map, by = c("gene" = "SYMBOL")) |>
  arrange(desc(stat))

gene_list <- ranked_list$stat
names(gene_list) <- ranked_list$ENTREZID

gsea_go <- if (length(gene_list) > 0) {
  gseGO(
    geneList = gene_list,
    OrgDb = org.Hs.eg.db,
    ont = "BP",
    keyType = "ENTREZID",
    pAdjustMethod = "BH",
    verbose = FALSE
  )
} else {
  NULL
}

write_csv(
  if (!is.null(go_enrich)) as_tibble(as.data.frame(go_enrich)) else tibble(),
  file.path(output_dir, "go_enrichment_results.csv")
)
write_csv(
  if (!is.null(kegg_enrich)) as_tibble(as.data.frame(kegg_enrich)) else tibble(),
  file.path(output_dir, "kegg_enrichment_results.csv")
)
write_csv(
  if (!is.null(gsea_go)) as_tibble(as.data.frame(gsea_go)) else tibble(),
  file.path(output_dir, "gsea_results.csv")
)

pathway_plot <- if (!is.null(go_enrich) && nrow(as.data.frame(go_enrich)) > 0) {
  dotplot(go_enrich, showCategory = 20) +
    ggtitle("Top GO Biological Process Enrichment")
} else {
  ggplot() +
    annotate("text", x = 1, y = 1, label = "No enriched GO terms detected") +
    theme_void() +
    ggtitle("Top GO Biological Process Enrichment")
}
save_plot("pathway_dotplot.png", pathway_plot, width = 9, height = 7)

session_lines <- capture.output(sessionInfo())
writeLines(session_lines, con = file.path(output_dir, "sessionInfo.txt"))

message("Pipeline complete. Outputs written to ./outputs")
