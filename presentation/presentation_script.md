# MCMExplorer Presentation Script

## Slide 1 - Title

Hello everyone. Today I’ll be presenting **MCMExplorer**, a bioinformatics course project focused on the **MCM2 through MCM7 gene family** in tumor versus normal RNA-seq data.

This project combines two parts. First, a reproducible **R-based analysis pipeline** that downloads and analyzes TCGA data through the recount resource. Second, a **browser-based dashboard and presentation layer** that makes the outputs easier to explore and communicate.

For this run, the study cohort is **TCGA-KIRC**, which is kidney renal clear cell carcinoma, and the main question is whether the MCM family shows evidence of tumor-associated dysregulation at the levels of expression, co-expression, and pathway context.

## Slide 2 - Biological Motivation

The reason I focused on the MCM family is that **MCM2 through MCM7 form the core replicative helicase** in eukaryotic cells. These proteins are essential for DNA replication origin licensing and for unwinding DNA during replication.

Because tumors often show increased proliferation and replication stress, genes involved in replication machinery can provide a useful readout of tumor biology.

Instead of only asking whether one MCM gene changes, this project asks whether the **family as a coordinated module** changes between tumor and normal tissue. That includes not only expression level, but also how these genes relate to each other and what broader biological programs are associated with those changes.

## Slide 3 - Study Design

This slide summarizes the workflow from start to finish.

First, I acquired **gene-level TCGA-KIRC RNA-seq data** through the **recount3** Bioconductor interface.

Next, I filtered the metadata to retain only clearly labeled **tumor** and **normal** samples, filtered low-count genes, applied **DESeq2 size-factor normalization**, and calculated **variance-stabilized counts**.

Then I performed quality control using **PCA**, clustering, and outlier flagging.

After QC, I ran **differential expression** with DESeq2, then followed that with three systems-level analyses:

1. **MCM family fold-change summarization**
2. **Tumor vs. normal co-expression analysis**
3. **Module scoring and pathway enrichment**

Finally, I exported all results into a static dashboard and presentation-ready outputs.

## Slide 4 - Dataset

For this analysis, the final phenotype-filtered cohort contained **605 samples total**, one per patient and tissue type.

That included **533 tumor samples** and **72 normal samples** from **TCGA-KIRC**. Every normal sample has a tumor sample from the same patient, so the differential expression test compares the **72 matched pairs** within each patient.

Only samples with clear tumor or normal labels were retained. That filtering step matters because ambiguous metadata can easily introduce noise or misclassification into the model.

Potential outliers were flagged during QC and recorded in the exported summary file, but the main analysis proceeded using the phenotype-filtered cohort.

## Slide 5 - Quality Control

This PCA plot provides a global quality control view of the normalized transcriptome data.

The main purpose of this step is to confirm that after normalization, the samples show interpretable large-scale structure rather than just technical noise.

What we want to see here is whether tumor and normal tissues occupy distinguishable regions of expression space. In this project, the PCA supports the idea that the two phenotypes are transcriptionally distinct, which justifies moving forward with differential analysis.

So this figure is less about a specific biological conclusion and more about confirming that the data quality and normalization are good enough to support downstream comparisons.

## Slide 6 - Differential Expression

This slide shows the volcano plot along with the MCM family summary table.

The main result here is that the family is **not uniformly dysregulated**, but several members are clearly elevated in tumor tissue.

The strongest positive signals are:

- **MCM5**, with a log2 fold change of about **1.09**
- **MCM7**, with a log2 fold change of about **0.92**
- **MCM2**, with a log2 fold change of about **0.61**
- **MCM6**, with a log2 fold change of about **0.48**

All four of those are statistically significant after multiple-testing correction.

In contrast, **MCM3** was unchanged and **MCM4** was modestly but significantly lower in tumor, with a log2 fold change of about **-0.31**.

That is an important nuance, because it suggests that while the replication machinery is involved, the family does not behave as a perfectly uniform block in this tumor type.

## Slide 7 - Family-Level Fold Change

This fold-change plot makes the MCM results easier to interpret visually.

The lollipop format emphasizes both **effect size** and **uncertainty**, because the error bars show the standard error around each estimate.

Here, we can immediately see that **MCM5** and **MCM7** have the largest tumor-associated increases, while **MCM2** and **MCM6** are more moderate but still clearly positive.

Meanwhile, **MCM3** sits at zero and **MCM4** dips slightly below it.

So this slide reinforces the same conclusion as the volcano plot, but in a cleaner family-specific format.

## Slide 8 - Co-expression

This slide moves beyond expression magnitude and asks whether the **relationships among MCM genes** differ between tumor and normal tissue.

The two heatmaps show the correlation structure separately in tumor and normal samples, and the project also uses **Fisher z-tests** to formally compare each pair.

Some of the strongest pairwise changes involve **MCM6**, especially:

- **MCM6 versus MCM4**
- **MCM6 versus MCM3**
- **MCM6 versus MCM2**

These pairs had especially small p-values in the Fisher z-test comparison, and they stay significant after correcting for testing all 15 pairs. In the other direction, **MCM2 and MCM7** are more tightly correlated in normal tissue than in tumor.

So the takeaway is that tumor-associated change is not just about higher or lower expression. The **network structure of the family is also remodeled**, and MCM6 appears especially important in those shifts.

## Slide 9 - Module Score

To summarize family-wide activity in one measure, I built an **MCM module score**.

For each sample, I z-normalized the variance-stabilized expression of each MCM gene and then took the mean across the six genes.

This gives a single number that captures whether a sample has relatively high or low overall MCM-family activity.

The result is that tumors have a clearly higher module score than normal samples.

The **normal median** is about **negative 0.504**, while the **tumor median** is about **0.031**, and the Wilcoxon p-value is **1.2 times 10 to the minus 10**. Comparing each patient's tumor with their own normal tissue gives the same answer, with a paired p-value of **1.7 times 10 to the minus 9**.

So even though not every individual MCM gene is significant, the family as a coordinated module is clearly shifted upward in tumor samples.

## Slide 10 - Pathway Enrichment

This slide provides transcriptome-wide biological context for the tumor-normal contrast.

Using **GO and KEGG over-representation analysis**, the strongest enriched themes included:

- **cell-cell adhesion**
- **taxis and chemotaxis**
- **leukocyte-mediated immunity**
- **acute inflammatory response**

Then I ran **GSEA** across the ranked gene list.

The negative enrichment side highlighted pathways such as **fatty acid catabolism** and **aerobic electron transport chain**, while the positive enrichment side highlighted **leukocyte and lymphocyte proliferation-related programs**.

So the pathway story suggests that this tumor-normal difference is not limited to replication genes. It sits within broader changes involving **immune signaling, tissue interaction, and metabolic rewiring**.

## Slide 11 - Dashboard

An important part of this project is that the output is not just a script and a pile of files.

I built a static dashboard that loads the exported CSVs and figures and presents them in a cleaner, interactive format.

The dashboard includes:

- sticky navigation
- sortable and filterable result tables
- embedded figures
- download buttons for the exported outputs

This matters because it improves **communication, reproducibility, and usability**. It makes the analysis easier to demonstrate in a class setting and easier for someone else to inspect without reading the entire pipeline first.

## Slide 12 - Limitations

There are several limitations to keep in mind.

First, this is a **retrospective transcriptomic analysis**, so it supports association rather than causation.

Second, the cohort has many more tumor samples than normal samples, which can affect balance in variance estimation and statistical power.

Third, this is **bulk RNA-seq**, which means the signal reflects a mixture of tumor, stromal, and immune cells. Some pathway results may therefore reflect shifts in cell composition rather than only tumor-intrinsic biology.

And finally, even though MCM dysregulation is consistent with proliferative tumor biology, it does not by itself prove a functional helicase dependency without additional validation.

## Slide 13 - Conclusion

Overall, this project supports a tumor-associated shift in MCM program activity in **TCGA-KIRC**.

The key findings are:

- several MCM family members are significantly upregulated in tumor tissue
- the aggregate MCM module score is significantly higher in tumors
- co-expression relationships within the family differ between tumor and normal samples
- pathway analysis places these findings in a broader context of immune, adhesion, and metabolic changes

From a software perspective, the project also delivers a complete workflow: a reproducible analysis pipeline, exported outputs, a dashboard, a slide deck, and now a speaker script.

Possible next steps would be extending this workflow to other TCGA cohorts, adding clinical covariates or survival analysis, and testing whether MCM patterns track subtype or therapeutic response.

## Slide 14 - References

These are the main references supporting the methods and data resources used in the project, including the recount ecosystem, DESeq2, and clusterProfiler.

Thank you, and I’m happy to take questions.
