# MCMExplorer Speaker Notes

## Slide 1 - Title

- Introduce the project as a combined analysis pipeline and interactive dashboard.
- Emphasize that the biological focus is the MCM2-MCM7 replicative helicase complex.
- State that the cohort used here is TCGA-KIRC from the recount resource.

## Slide 2 - Biological Motivation

- Explain that MCM proteins are core DNA replication factors.
- Connect elevated MCM expression to proliferation, replication licensing, and tumor biology.
- Frame the question as both expression-level and systems-level dysregulation.

## Slide 3 - Workflow

- Walk the audience through the pipeline in order.
- Mention that the project is reproducible from raw cohort loading through exported figures and CSVs.
- Point out that the dashboard is part of the deliverable, not an afterthought.

## Slide 4 - Cohort Summary

- Note the imbalance between tumor and normal samples.
- Mention that only clearly labeled tumor and normal samples were retained.
- Clarify that outlier flagging was performed during QC.

## Slide 5 - PCA / QC

- Describe PCA as a sanity check after normalization.
- Interpret separation as evidence that tumor and normal samples differ globally in transcriptomic state.
- Mention that QC is important before trusting downstream DE results.

## Slide 6 - Differential Expression

- Focus on the four significantly upregulated genes: MCM5, MCM7, MCM2, MCM6.
- Mention that MCM3 was unchanged and MCM4 was slightly lower in tumor, which is an interesting nuance.
- Emphasize that the family is not behaving as a perfectly uniform block.

## Slide 7 - Family Fold Change

- Use this slide to slow down and interpret effect sizes rather than just p-values.
- Explain that error bars help show confidence and comparative magnitude.
- Highlight MCM5 and MCM7 as the strongest tumor-associated members.

## Slide 8 - Co-expression

- Explain that co-expression asks whether family coordination changes across tissue states.
- Call out MCM6 as especially central to the strongest pairwise shifts.
- This supports the idea that tumor remodeling affects family network structure, not just abundance.

## Slide 9 - Module Score

- Define the module score as the mean of z-normalized VST expression across the six genes.
- Point out the strong Wilcoxon significance, the shift in tumor median, and that the matched-pair test agrees.
- Explain why a summary score is useful for cohort-level comparison.

## Slide 10 - Pathways

- Separate the story into ORA and GSEA.
- ORA points to adhesion, chemotaxis, and immune response.
- GSEA suggests a contrast between immune-related tumor-associated programs and metabolic programs with negative enrichment.

## Slide 11 - Dashboard

- Show that the project includes a communication layer for exploring figures and tables.
- Mention that the dashboard is static, portable, and easy to demo locally.
- This is useful for course presentation, collaboration, and reproducibility.

## Slide 12 - Limitations

- Be explicit that this is association-based transcriptomics.
- Mention bulk RNA-seq cell mixture as a major interpretive limitation.
- State that experimental validation would be needed to test mechanism.

## Slide 13 - Conclusion

- Summarize the evidence for elevated MCM activity in tumor samples.
- Mention that this project demonstrates both a biological signal and a usable software product.
- Offer extensions such as cross-cancer comparison or survival modeling.

## Slide 14 - References

- Thank the audience.
- If asked, point them to the pipeline, dashboard, and exported outputs in the repository.
