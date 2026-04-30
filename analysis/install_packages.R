project_root <- if (dir.exists("analysis")) {
  normalizePath(".", mustWork = TRUE)
} else if (basename(normalizePath(".", mustWork = TRUE)) == "analysis") {
  normalizePath("..", mustWork = TRUE)
} else {
  normalizePath(".", mustWork = TRUE)
}

local_library <- file.path(project_root, ".r-library")
dir.create(local_library, showWarnings = FALSE, recursive = TRUE)
.libPaths(c(local_library, .libPaths()))

required_cran <- c(
  "BiocManager",
  "ggplot2",
  "ggrepel",
  "dplyr",
  "tidyr",
  "readr",
  "stringr",
  "purrr",
  "pheatmap",
  "patchwork",
  "tibble",
  "rmarkdown"
)

required_bioc <- c(
  "recount3",
  "DESeq2",
  "SummarizedExperiment",
  "clusterProfiler",
  "org.Hs.eg.db",
  "enrichplot"
)

install_if_missing <- function(packages, installer) {
  missing <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing) > 0) {
    installer(missing)
  }
}

install_if_missing(required_cran, function(pkgs) {
  install.packages(pkgs, repos = "https://cloud.r-project.org")
})

if (!requireNamespace("BiocManager", quietly = TRUE)) {
  install.packages("BiocManager", repos = "https://cloud.r-project.org")
}

install_if_missing(required_bioc, function(pkgs) {
  BiocManager::install(pkgs, ask = FALSE, update = FALSE)
})
