from __future__ import annotations

import csv
import sys
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[1]
LIB_DIR = PROJECT_ROOT / ".pptx-lib"
if str(LIB_DIR) not in sys.path:
    sys.path.insert(0, str(LIB_DIR))

from PIL import Image
from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_AUTO_SHAPE_TYPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.util import Inches, Pt


OUTPUTS = PROJECT_ROOT / "outputs"
PRESENTATION_DIR = PROJECT_ROOT / "presentation"
OUTPUT_FILE = PRESENTATION_DIR / "MCMExplorer_Presentation.pptx"

BG = RGBColor(7, 16, 24)
PANEL = RGBColor(13, 20, 30)
PANEL_SOFT = RGBColor(18, 29, 43)
ACCENT = RGBColor(0, 245, 212)
TEXT = RGBColor(232, 241, 245)
MUTED = RGBColor(148, 169, 187)
WHITE = RGBColor(255, 255, 255)


def read_csv(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as handle:
        return list(csv.DictReader(handle))


dataset_summary = read_csv(OUTPUTS / "dataset_summary.csv")[0]
mcm_rows = read_csv(OUTPUTS / "mcm_family_results.csv")
module_summary = read_csv(OUTPUTS / "module_score_summary.csv")
fisher_rows = read_csv(OUTPUTS / "fisher_z_results.csv")
gsea_rows = read_csv(OUTPUTS / "gsea_results.csv")
go_rows = read_csv(OUTPUTS / "go_enrichment_results.csv")


def fmt(value: str, digits: int = 2) -> str:
    try:
        number = float(value)
    except ValueError:
        return value
    if abs(number) >= 1000 or (abs(number) > 0 and abs(number) < 0.001):
        return f"{number:.2e}"
    return f"{number:.{digits}f}"


def top_fisher() -> list[dict[str, str]]:
    return sorted(fisher_rows, key=lambda row: float(row["p_value"]))[:5]


def gsea_highlights() -> tuple[list[str], list[str]]:
    neg = [row["Description"] for row in gsea_rows if float(row["NES"]) < 0][:3]
    pos = [row["Description"] for row in gsea_rows if float(row["NES"]) > 0][:3]
    return neg, pos


neg_gsea, pos_gsea = gsea_highlights()


def set_slide_bg(slide):
    fill = slide.background.fill
    fill.solid()
    fill.fore_color.rgb = BG


def add_textbox(slide, left, top, width, height, text="", font_size=20, color=TEXT,
                bold=False, font_name="IBM Plex Sans", mono=False, align=PP_ALIGN.LEFT):
    box = slide.shapes.add_textbox(left, top, width, height)
    frame = box.text_frame
    frame.word_wrap = True
    frame.vertical_anchor = MSO_ANCHOR.TOP
    p = frame.paragraphs[0]
    p.alignment = align
    run = p.add_run()
    run.text = text
    font = run.font
    font.size = Pt(font_size)
    font.color.rgb = color
    font.bold = bold
    font.name = "JetBrains Mono" if mono else font_name
    return box


def add_panel(slide, left, top, width, height, color=PANEL_SOFT):
    shape = slide.shapes.add_shape(MSO_AUTO_SHAPE_TYPE.RECTANGLE, left, top, width, height)
    fill = shape.fill
    fill.solid()
    fill.fore_color.rgb = color
    shape.line.color.rgb = ACCENT
    shape.line.width = Pt(1)
    return shape


def add_title(slide, eyebrow, title):
    add_textbox(slide, Inches(0.6), Inches(0.35), Inches(5.5), Inches(0.4), eyebrow,
                font_size=11, color=ACCENT, mono=True)
    add_textbox(slide, Inches(0.6), Inches(0.75), Inches(10.8), Inches(1.0), title,
                font_size=24, color=TEXT, bold=True, mono=True)


def add_bullets(slide, left, top, width, height, bullets, font_size=18):
    box = slide.shapes.add_textbox(left, top, width, height)
    frame = box.text_frame
    frame.word_wrap = True
    for idx, bullet in enumerate(bullets):
      p = frame.paragraphs[0] if idx == 0 else frame.add_paragraph()
      p.text = bullet
      p.level = 0
      p.font.size = Pt(font_size)
      p.font.color.rgb = TEXT
      p.space_after = Pt(8)
    return box


def add_picture_fit(slide, path: Path, left, top, width, height):
    with Image.open(path) as image:
        img_w, img_h = image.size
    box_ratio = width / height
    img_ratio = img_w / img_h
    if img_ratio > box_ratio:
        pic_width = width
        pic_height = width / img_ratio
        pic_left = left
        pic_top = top + (height - pic_height) / 2
    else:
        pic_height = height
        pic_width = height * img_ratio
        pic_left = left + (width - pic_width) / 2
        pic_top = top
    return slide.shapes.add_picture(str(path), pic_left, pic_top, pic_width, pic_height)


def add_table(slide, left, top, width, height, headers, rows, font_size=14):
    table = slide.shapes.add_table(len(rows) + 1, len(headers), left, top, width, height).table
    for idx, header in enumerate(headers):
        cell = table.cell(0, idx)
        cell.text = header
        cell.fill.solid()
        cell.fill.fore_color.rgb = PANEL
        for p in cell.text_frame.paragraphs:
            for run in p.runs:
                run.font.bold = True
                run.font.color.rgb = ACCENT
                run.font.size = Pt(font_size)
                run.font.name = "JetBrains Mono"
    for r, row in enumerate(rows, start=1):
        for c, value in enumerate(row):
            cell = table.cell(r, c)
            cell.text = value
            cell.fill.solid()
            cell.fill.fore_color.rgb = PANEL_SOFT
            for p in cell.text_frame.paragraphs:
                for run in p.runs:
                    run.font.color.rgb = TEXT
                    run.font.size = Pt(font_size)
    return table


prs = Presentation()
prs.slide_width = Inches(13.333)
prs.slide_height = Inches(7.5)
blank = prs.slide_layouts[6]


def new_slide():
    slide = prs.slides.add_slide(blank)
    set_slide_bg(slide)
    return slide


slide = new_slide()
add_textbox(slide, Inches(0.6), Inches(0.45), Inches(5.4), Inches(0.35),
            "TAMS / UNT Bioinformatics Course Project", font_size=11, color=ACCENT, mono=True)
add_textbox(slide, Inches(0.6), Inches(1.0), Inches(8.8), Inches(1.7),
            "MCMExplorer\nTumor vs. Normal Analysis of the MCM2-MCM7 Gene Family",
            font_size=26, color=TEXT, bold=True, mono=True)
add_textbox(slide, Inches(0.6), Inches(2.7), Inches(7.0), Inches(1.0),
            "A reproducible RNA-seq workflow and results dashboard for TCGA-KIRC using recount3, DESeq2, and pathway enrichment analysis.",
            font_size=20, color=MUTED)
panel = add_panel(slide, Inches(8.35), Inches(1.0), Inches(4.2), Inches(4.5))
add_textbox(slide, Inches(8.65), Inches(1.3), Inches(3.6), Inches(0.4), "Study Snapshot",
            font_size=18, color=TEXT, bold=True, mono=True)
snapshot_lines = [
    f"Project: {dataset_summary['project_id']}",
    f"Samples: {dataset_summary['n_samples']}",
    f"Tumor: {dataset_summary['n_tumor']}",
    f"Normal: {dataset_summary['n_normal']}",
    "Genes of interest: MCM2-MCM7",
    "Deliverables: pipeline, outputs, dashboard, presentation",
]
add_bullets(slide, Inches(8.65), Inches(1.8), Inches(3.4), Inches(3.3), snapshot_lines, font_size=16)

slide = new_slide()
add_title(slide, "Biological Motivation", "Why the MCM family matters")
add_bullets(slide, Inches(0.7), Inches(1.6), Inches(6.2), Inches(4.8), [
    "MCM2-MCM7 forms the core replicative helicase required for DNA replication origin licensing and unwinding.",
    "Tumor cells often reactivate proliferation and replication-stress programs, making MCM expression biologically informative.",
    "Family-wide behavior can reveal coordinated cell-cycle biology more clearly than single-gene analysis alone.",
    "This project asks whether tumor tissue shows increased MCM activity and altered MCM network structure relative to normal tissue.",
], font_size=19)
add_panel(slide, Inches(7.2), Inches(1.8), Inches(5.3), Inches(3.2))
add_textbox(slide, Inches(7.5), Inches(2.1), Inches(4.6), Inches(0.4), "Central Hypothesis",
            font_size=18, color=TEXT, bold=True, mono=True)
add_bullets(slide, Inches(7.5), Inches(2.6), Inches(4.5), Inches(2.0), [
    "Tumor samples will show higher MCM expression and module scores.",
    "Co-expression patterns will differ between tumor and normal tissue.",
    "Transcriptome-wide pathway shifts will provide biological context for the MCM signal.",
], font_size=16)

slide = new_slide()
add_title(slide, "Study Design", "Data source and analysis workflow")
workflow_items = [
    ("1. Data acquisition", "TCGA-KIRC gene-level counts from recount3"),
    ("2. Preprocessing", "Phenotype filtering, low-count filtering, size factors, VST"),
    ("3. QC", "PCA, clustering, outlier flagging, covariate review"),
    ("4. Differential expression", "DESeq2 tumor vs. normal model"),
    ("5. Systems-level analyses", "Co-expression, module score, GO/KEGG ORA, GO GSEA"),
    ("6. Results interface", "Static dashboard for exploration and downloads"),
]
positions = [(0.8, 1.7), (4.5, 1.7), (8.2, 1.7), (0.8, 4.2), (4.5, 4.2), (8.2, 4.2)]
for (title, subtitle), (x, y) in zip(workflow_items, positions):
    add_panel(slide, Inches(x), Inches(y), Inches(3.1), Inches(1.7))
    add_textbox(slide, Inches(x + 0.15), Inches(y + 0.15), Inches(2.7), Inches(0.45), title,
                font_size=15, color=TEXT, bold=True, mono=True)
    add_textbox(slide, Inches(x + 0.15), Inches(y + 0.65), Inches(2.7), Inches(0.85), subtitle,
                font_size=13, color=MUTED)

slide = new_slide()
add_title(slide, "Dataset", "Cohort summary")
metrics = [
    ("Total samples", dataset_summary["n_samples"]),
    ("Tumor", dataset_summary["n_tumor"]),
    ("Normal", dataset_summary["n_normal"]),
    ("Project", dataset_summary["project_id"]),
]
for idx, (label, value) in enumerate(metrics):
    left = Inches(0.9 + idx * 3.0)
    add_panel(slide, left, Inches(1.8), Inches(2.5), Inches(1.6))
    add_textbox(slide, left + Inches(0.15), Inches(2.05), Inches(2.1), Inches(0.35), label,
                font_size=14, color=MUTED)
    add_textbox(slide, left + Inches(0.15), Inches(2.45), Inches(2.1), Inches(0.5), value,
                font_size=24, color=TEXT, bold=True, mono=True)
add_panel(slide, Inches(0.9), Inches(4.0), Inches(11.4), Inches(1.65))
add_bullets(slide, Inches(1.15), Inches(4.3), Inches(10.8), Inches(1.1), [
    "Retained only clearly annotated tumor and normal samples.",
    "Potential outliers were flagged during QC; phenotype-filtered samples were carried into the main model.",
    f"QC summary exported to dataset_summary.csv, with possible outlier IDs recorded for follow-up."
], font_size=16)

slide = new_slide()
add_title(slide, "Quality Control", "Global expression structure separates phenotypes")
add_picture_fit(slide, OUTPUTS / "pca_plot.png", Inches(0.9), Inches(1.55), Inches(11.5), Inches(4.8))
add_textbox(slide, Inches(0.95), Inches(6.45), Inches(11.1), Inches(0.55),
            "PCA of variance-stabilized counts provides a transcriptome-wide QC check after normalization and helps confirm that tumor and normal tissues occupy distinct expression space.",
            font_size=16, color=MUTED)

slide = new_slide()
add_title(slide, "Differential Expression", "MCM family dysregulation is selective rather than uniform")
add_picture_fit(slide, OUTPUTS / "volcano_plot.png", Inches(0.6), Inches(1.55), Inches(6.4), Inches(4.9))
table_rows = [[row["gene"], fmt(row["log2FC"]), fmt(row["padj"], 3)] for row in mcm_rows]
add_table(slide, Inches(7.3), Inches(1.8), Inches(5.2), Inches(2.7),
          ["Gene", "log2FC", "padj"], table_rows, font_size=13)
add_panel(slide, Inches(7.3), Inches(4.9), Inches(5.2), Inches(1.2))
add_textbox(slide, Inches(7.55), Inches(5.15), Inches(4.7), Inches(0.7),
            "MCM5, MCM7, MCM2, and MCM6 are significantly upregulated in tumor, MCM4 is modestly but significantly lower, and MCM3 is unchanged.",
            font_size=15, color=TEXT)

slide = new_slide()
add_title(slide, "Family-Level View", "Fold-change visualization clarifies effect size and uncertainty")
add_picture_fit(slide, OUTPUTS / "mcm_family_fc.png", Inches(1.4), Inches(1.55), Inches(10.5), Inches(4.8))
add_textbox(slide, Inches(1.0), Inches(6.3), Inches(11.3), Inches(0.6),
            "The lollipop plot summarizes MCM family log2 fold changes with standard errors, making the strongest tumor-associated members easy to compare directly.",
            font_size=16, color=MUTED)

slide = new_slide()
add_title(slide, "Co-expression", "Correlation structure shifts between tumor and normal tissue")
add_picture_fit(slide, OUTPUTS / "corr_heatmap_tumor.png", Inches(0.7), Inches(1.6), Inches(5.8), Inches(3.9))
add_picture_fit(slide, OUTPUTS / "corr_heatmap_normal.png", Inches(6.85), Inches(1.6), Inches(5.8), Inches(3.9))
top_pairs = [[row["pair"], fmt(row["z_stat"]), fmt(row["p_value"], 3)] for row in top_fisher()]
add_table(slide, Inches(1.6), Inches(5.75), Inches(10.1), Inches(1.2),
          ["Pair", "z", "p"], top_pairs, font_size=11)

slide = new_slide()
add_title(slide, "Module Score", "Tumors show higher aggregate MCM activity")
add_picture_fit(slide, OUTPUTS / "mcm_module_score.png", Inches(0.8), Inches(1.65), Inches(6.4), Inches(4.7))
add_panel(slide, Inches(7.7), Inches(1.95), Inches(4.2), Inches(3.0))
add_textbox(slide, Inches(8.0), Inches(2.2), Inches(3.4), Inches(0.4), "Summary",
            font_size=18, color=TEXT, bold=True, mono=True)
summary_lines = [
    f"Normal median: {fmt(module_summary[0]['median_module_score'], 3)}",
    f"Tumor median: {fmt(module_summary[1]['median_module_score'], 3)}",
    f"Wilcoxon p-value: {fmt(module_summary[0]['wilcoxon_p_value'], 2)}",
    f"Paired p ({module_summary[0]['n_pairs']} pairs): {fmt(module_summary[0]['paired_wilcoxon_p_value'], 2)}",
]
add_bullets(slide, Inches(8.0), Inches(2.7), Inches(3.3), Inches(1.5), summary_lines, font_size=16)
add_textbox(slide, Inches(7.95), Inches(4.35), Inches(3.4), Inches(0.9),
            "The six-gene z-scored module score compresses family-level expression into one interpretable measure and shows significantly higher tumor activity.",
            font_size=15, color=MUTED)

slide = new_slide()
add_title(slide, "Pathway Enrichment", "Transcriptome-wide shifts provide biological context")
add_picture_fit(slide, OUTPUTS / "pathway_dotplot.png", Inches(0.65), Inches(1.55), Inches(6.2), Inches(4.9))
add_panel(slide, Inches(7.15), Inches(1.7), Inches(5.3), Inches(2.0))
add_textbox(slide, Inches(7.4), Inches(1.95), Inches(4.6), Inches(0.35), "GO over-representation highlights",
            font_size=16, color=TEXT, bold=True, mono=True)
add_bullets(slide, Inches(7.4), Inches(2.35), Inches(4.5), Inches(1.1),
            [row["Description"] for row in go_rows[:4]], font_size=14)
add_panel(slide, Inches(7.15), Inches(4.0), Inches(5.3), Inches(2.1))
add_textbox(slide, Inches(7.4), Inches(4.25), Inches(4.6), Inches(0.35), "GSEA pattern highlights",
            font_size=16, color=TEXT, bold=True, mono=True)
add_bullets(slide, Inches(7.4), Inches(4.65), Inches(4.5), Inches(1.2),
            [f"Negative NES: {term}" for term in neg_gsea] + [f"Positive NES: {term}" for term in pos_gsea[:2]],
            font_size=13)

slide = new_slide()
add_title(slide, "Application Layer", "The dashboard turns outputs into an explorable results interface")
add_bullets(slide, Inches(0.9), Inches(1.7), Inches(6.4), Inches(4.5), [
    "Single-page dashboard with sticky navigation and section-based downloads.",
    "Sortable, filterable tables for MCM results, Fisher z-tests, and pathway outputs.",
    "Static architecture means the app runs locally without a build step.",
    "The dashboard improves communication, reproducibility, and course presentation value.",
], font_size=19)
add_panel(slide, Inches(7.5), Inches(1.85), Inches(4.3), Inches(2.8))
add_textbox(slide, Inches(7.8), Inches(2.15), Inches(3.5), Inches(0.45), "Why this matters",
            font_size=18, color=TEXT, bold=True, mono=True)
add_textbox(slide, Inches(7.8), Inches(2.7), Inches(3.45), Inches(1.4),
            "This project is not just an analysis script. It is a usable software artifact that makes the findings easier to inspect and present.",
            font_size=16, color=MUTED)

slide = new_slide()
add_title(slide, "Limitations", "What this study does and does not establish")
add_bullets(slide, Inches(0.9), Inches(1.7), Inches(11.2), Inches(4.8), [
    "This is a retrospective transcriptomic analysis, so it supports association rather than causation.",
    "Normal samples are fewer than tumor samples, which can affect power symmetry and variance behavior.",
    "Bulk RNA-seq blends tumor, stromal, and immune compartments, so some pathway signals may reflect composition shifts.",
    "MCM dysregulation does not by itself establish direct helicase dependency without orthogonal validation.",
], font_size=20)

slide = new_slide()
add_title(slide, "Conclusion", "MCMExplorer supports a tumor-associated shift in MCM program activity in TCGA-KIRC")
add_bullets(slide, Inches(0.8), Inches(1.65), Inches(6.3), Inches(4.7), [
    "Several MCM family members are significantly upregulated in tumor tissue.",
    "The combined MCM module score is significantly elevated in tumors.",
    "Co-expression relationships are remodeled between tumor and normal groups.",
    "Enrichment results point to immune and adhesion changes alongside metabolic differences.",
], font_size=18)
add_panel(slide, Inches(7.45), Inches(1.9), Inches(4.4), Inches(2.8))
add_textbox(slide, Inches(7.75), Inches(2.2), Inches(3.5), Inches(0.4), "Next steps",
            font_size=18, color=TEXT, bold=True, mono=True)
add_bullets(slide, Inches(7.75), Inches(2.7), Inches(3.4), Inches(1.5), [
    "Extend to additional TCGA cohorts.",
    "Add survival or clinical covariate modeling.",
    "Test whether MCM patterns track subtype or therapeutic vulnerability.",
], font_size=15)

slide = new_slide()
add_title(slide, "References", "Methods and resource citations")
add_bullets(slide, Inches(0.85), Inches(1.7), Inches(11.3), Inches(4.8), [
    "Wilks C, Zheng SC, Chen FY, et al. recount3: summaries and queries for large-scale RNA-seq expression and splicing. Genome Biology. 2021.",
    "Love MI, Huber W, Anders S. Moderated estimation of fold change and dispersion for RNA-seq data with DESeq2. Genome Biology. 2014.",
    "Yu G, Wang LG, Han Y, He QY. clusterProfiler: an R package for comparing biological themes among gene clusters. OMICS. 2012.",
    "All code, outputs, dashboard assets, and this presentation are included in the MCMExplorer project.",
], font_size=18)
add_textbox(slide, Inches(0.85), Inches(6.35), Inches(4.0), Inches(0.4), "Thank you.", font_size=20, color=ACCENT, mono=True)

prs.save(OUTPUT_FILE)
print(f"Wrote {OUTPUT_FILE}")
