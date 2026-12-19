# TES–NbS paper: review and a plan for pulling it together

Review of the Google Docs draft ("The effects of 1.5 to 4 degrees of global warming on the viability of plant species underpinning NbS in southern Africa") and the *Final report – SDMs 20240912 VV.docx*, cross-checked against the code and outputs in `Dropbox\Work\SEEC\Research\TES_NbS`.

> **Status update, 2026-12-04: the SDMs are being rebuilt.** This review was
> written on the assumption that the v1 SDM outputs were fixed. A line-by-line
> review then found errors in v1 that change the results
> ([`v1-bug-register.md`](v1-bug-register.md)). The two largest: change at +2,
> +3 and +4 °C compared *different climate models* (baseline of one simulation
> against the future of another), and 243 analysed species were absent
> everywhere because of a faulty MESS mask. The models are therefore being
> rebuilt as **v2**, to the specification in
> [`sdm-pipeline-design.md`](sdm-pipeline-design.md).
>
> What this changes in this document:
> - **Still valid:** the framing (§3), aims and objectives (§4), the reviewer
>   threats (§5) and analyses (§6) *as questions*, the typology issues (§7),
>   positioning (§9) and line notes (§11).
> - **Changed:** every analysis now runs on v2 outputs, not v1; several §5 and §7
>   items are now settled inside the v2 design (marked **v2:** below); the
>   sequence (§10) and the first steps (§12) are rewritten around the rebuild.
> - **v1 numbers** quoted below (species counts, Boyce distribution, pool sizes)
>   describe v1. Expect v2's to differ: fresh occurrence download, a
>   25-presence minimum, corrected native status and flags.
>
> Where this document and the design doc disagree on a modelling decision, the
> design doc wins: it records the decisions taken after this review.

Originally written on the assumption that the SDM outputs were fixed, so most recommendations below were framed as writing, re-framing, or post-processing of existing rasters. Read them now as recommendations for what to compute from v2.

---

## 1. The bottom line

You have a genuinely good dataset and one genuinely novel idea, and they are currently pointed at a question the analysis cannot quite answer.

**The good idea** is *option space*: for a given place and a given kind of NbS, how many species are there to choose from, and how much does that choice set change under warming? That framing is different from the standard "climate change will shift species ranges" paper, because the unit of concern is not the species or the ecosystem but *the practitioner's menu*. It is decision-relevant, it works naturally across a warming gradient, and it justifies comparing NbS types that are otherwise incommensurable. I have not seen it done this way for NbS. Lead with it.

**The problem** is that the paper currently promises "viability of plant species underpinning NbS" and "impacts on ecosystem services", but what it measures is the climatic suitability of a species pool, stacked. Nothing in the analysis touches viability (survival, growth, yield, water use), ecosystem services, or NbS project outcomes. A reviewer will hit this in the first paragraph of their report. The fix is not more analysis — it is to make the inferential chain explicit and to claim exactly what you measured. Done well, this reads as rigour rather than retreat.

**The second problem** is comparability. Restoration draws on 2,287 modelled species; afforestation (alien) on 34. Turnover, gain and loss proportions computed on a 34-species pool and a 2,287-species pool are not on the same scale, and the ordering you report in Figure_bars_scatter (restoration most stable, afforestation-alien least) is exactly the ordering you would expect from pool size alone. This is the single most dangerous result in the paper and it needs a null model (§5.1). The null model is written and runs on whatever presence matrices it is given, so it carries straight over to v2.

Fix those two things and add two of the analyses in §6, and this is a solid, interesting paper for a good applied journal.

---

## 2. What you actually have (asset inventory)

Worth being clear-eyed about this, because it is more than the draft currently uses. (Status column updated 2026-12-04 for the v2 rebuild.)

| Asset | Status | Used in draft? |
|---|---|---|
| 4,351 species modelled; 4,030 retained at AUC > 0.7 | v1 done; **v2 to be rebuilt** (fresh occurrences, ≥ 25 presences) | Partly (numbers wrong — see §8) |
| Binary + continuous projections at +1, +1.5, +2, +3, +4 °C | v1 done but flawed (bug register A1–A8); **v2 to be rebuilt**: 36 / 36 / 35 / 22 / 14 simulations after dropping HadGEM2-ES | Only +1 and +2 used |
| MESS layers per species per scenario | v1 baseline only, 258 species faulty; **v2: per stack × warming level** | Mentioned in methods, not used in results |
| Boyce index per species | v1 done; v2 recomputed | Mentioned, never reported |
| Occurrence counts per species | v1 done; v2 from fresh download | Not used |
| PROTA use categories mapped to TDWG level 1 (food, fuel, medicine, materials, animal food, environmental, social, bee plants, poisons) | **Done, unused** (PROTA → GBIF name mapping was backwards; fixed in v2) | No |
| POWO nativity (mainland Africa / Madagascar) | v1 done, with lookup errors; **v2: WCVP** | Yes |
| BGCI commercial timber list | Done | Yes |
| Growth-form allocation script | Exists (`Allocating_growth_forms_to_species.R`) | No |
| Gendered-use framing (Claire's work: food–female, fuel–male, etc.) | Started | No |

The TDWG use categories are the biggest unused asset. They let you build **service-specific option space** — the menu of fuelwood species, of medicinal species, of fodder species — which is far more concrete than "agroforestry species" and connects directly to the equity work in the `Petra_Holden_NbS_inequity_paper` folder. If you want one addition that makes this paper interesting rather than merely competent, that is it (§6.4).

---

## 3. Fix the framing first

Write these three sentences, put them at the end of the Introduction, and then make sure nothing anywhere in the paper over-reaches beyond them.

> We do not model the performance of NbS projects. We model the climatic suitability of the plant species from which such projects are assembled, and treat the number of suitable species in a location as the *option space* available to a practitioner choosing species for a given NbS type. Changes in option space under warming therefore indicate where the menu of candidate species is likely to narrow, widen or turn over — a necessary, but not sufficient, condition for NbS to remain implementable.

Consequences of adopting this framing, all of which improve the paper:

- **Rename the metrics in the text.** "Species richness" → "option space" or "number of climatically suitable candidate species". "Turnover" → "turnover in the candidate species pool". This removes any suggestion you are predicting community assembly.
- **The full-dispersal assumption becomes a feature, not a caveat.** Nearly every stacked-SDM paper has to apologise for assuming unlimited dispersal. Yours does not: in NbS, humans do the dispersing. Species "gained" are species that *could be planted*. Say this explicitly — it is a real conceptual advantage and reviewers will notice if you fail to claim it.
- **Losses need a matching argument, and it is weaker.** A species leaving its climatic envelope in a pixel does not mean an established stand dies; long-lived trees persist, and cultivated species are irrigated and managed. Frame losses as "species that would no longer be recommended for new plantings", not "species that will be lost". This is more defensible *and* more useful to practitioners.
- **Drop "misguided afforestation".** It appears in the report and in the project's internal language. In a paper it reads as editorialising and hands a hostile reviewer a free shot. Use "afforestation", define it neutrally (per your `NbS types or scenarios.docx` definition — creating tree cover in place of the naturally occurring ecosystem), and make the critique in the Discussion where it belongs, with citations.
- **Retitle.** "Viability" over-promises. Options:
  - *Warming narrows and reshuffles the species options for nature-based solutions in southern Africa*
  - *Climatic option space for nature-based solutions in southern Africa under 1.5–4 °C of warming*
  - *Which nature-based solutions still have species to work with? Option space under 1.5–4 °C of warming in southern Africa*

---

## 4. Aims and objectives: critique and rewrite

### What's there now

**Aim.** "Investigate the impacts of climate change on critical ecosystem services delivered by the plant species underpinning NbS that are typically implemented or widely proposed in Southern Africa."

Problems: (a) you do not measure ecosystem services anywhere; (b) "critical" is unearned; (c) "typically implemented or widely proposed" is doing a lot of unexamined work — your species lists are global commercial-timber and pan-African-useful-plant databases, not lists of what is actually planted in southern Africa. That gap needs either narrowing or acknowledging.

**Objectives.** The four current objectives are a mix of levels — two are outputs ("map communities", "identify priority areas"), one is an analysis ("identify trade-offs or synergies"), and one is a fishing expedition ("determine whether specific climatic factors or plant traits correspond with change… Specific species? Taxonomy? Growth forms? Environmental correlates?"). The last one is unanswerable as written and, in the Results, is a heading with nothing under it. Objective 2 (trade-offs) has no operational definition anywhere in the methods, and in the Results is a note to self: "Map different TYPES against one another".

Also: the aim and the objectives do not entail each other. Nothing in the four objectives tests the aim.

### Suggested replacement

**Aim**

> To determine how global warming of 1.5–4 °C alters the pool of plant species climatically suitable for the main types of nature-based solution used in southern Africa, and where those changes are large enough to constrain the choice of NbS.

**Objectives**

1. **Quantify option space and how warming changes it.** Map, for each of five NbS types, the number of climatically suitable candidate species per location under baseline (+1 °C) conditions, and quantify how that pool changes in size and composition at +1.5, +2, +3 and +4 °C — decomposing compositional turnover into persistence, loss and gain, and testing whether differences among NbS types exceed what is expected from their differences in pool size alone.

2. **Identify where options are robust, where they contract, and where they persist only through substitution.** Classify locations by the joint distribution of contemporary option space and its persistence under warming, distinguishing (i) robust option space, (ii) contracting option space (loss-dominated), and (iii) option space that persists only by substituting species not currently suitable there (gain-dominated).

3. **Characterise the decision space across NbS types.** Determine how many of the five NbS types retain viable option space in each location at each warming level, and identify where warming removes all options, where a single option remains, and where the types conflict spatially.

Notes on the rewrite:

- **Three, not five — you were right to push back.** My first version had five, and two of them did not earn the status. The old objectives 1 and 2 are one question asked at two time points, so they belong together; splitting them also hid the null-model requirement in a subordinate clause. Three objectives map onto three Results subsections and three main figures, which is the shape *Journal of Applied Ecology* and *Global Change Biology* expect. Five reads as a project report rather than a paper, and it is the most common reason an applied-ecology manuscript feels unfocused.
- **What I dropped, and where it should go.** The old objective 5 ("what predicts vulnerability") is a different unit of analysis — species-level and pixel-level regressions rather than maps — which is exactly why it bloated the paper. Two options: keep the species-level analysis (§6.3) as a short closing Results subsection framed as interpretation rather than as a stated objective, and put the pixel-level climate regression (§6.5) in the supplement; or hold the species-level analysis for a second, shorter paper, where "which kinds of species are the risky bets for NbS under warming" is a decent standalone contribution. I would do the first. Either way it should not be objective 5.
- Objective 1 now carries the null-model requirement inside the objective, so the analysis in §5.1 is not an afterthought.
- Objective 2 replaces "priority areas… most stable", which begs the question of what stability is for. The three-way classification is what a practitioner actually needs and maps directly onto your existing persistence × gain–loss bivariate figures.
- Objective 3 is what "trade-offs and synergies" should have said. Note that the honest framing here is *decision space*, not ecological trade-off — a pixel cannot be both afforested and restored, so overlap in option space is a planning conflict, not a biological one. Say that.
- **If you add the service-specific analysis (§6.4), it goes inside objective 1, not alongside it** — the same quantity computed for a different grouping of species. Adding a fourth objective for it would undo the tightening.
- **On ecosystem services — pick one of two options and commit.** The draft's aim promises "impacts on critical ecosystem services", and service language (water security, carbon sequestration, soil fertility) runs through the title framing, abstract and Introduction. No service is measured anywhere in the analysis. Reviewers check whether the stated aim is actually tested, so this has to be resolved one way or the other:
  - **Earn it.** Compute option space and its turnover separately for the TDWG use categories you already have (§6.4) — fuelwood, food, medicine, materials, fodder — as part of objective 1. That gives you results about species delivering a named benefit, and it opens the equity angle (§6.4). Even then the data are *documented uses*, not measured service delivery, so the wording should be "species underpinning these uses" rather than "impacts on ecosystem services".
  - **Or drop the claim.** Delete "ecosystem services" and "critical" from the title, abstract, aim and Introduction and replace them with the option-space language from §3. Services can still appear in the Discussion as an implication, explicitly flagged as not tested here. The same decision applies to the water-security framing (see §10).

---

## 5. The three things a reviewer will attack, and how to defend them

These are ranked by how likely they are to sink the paper. All three were originally framed as post-processing of v1; they are now computed on v2, and several fixes are built into the v2 design (marked **v2:**).

### 5.1 Pool-size confounding — **critical, must fix**

Restoration n≈2,287 (mainland), afforestation-alien n≈34. Proportional turnover, gain and loss are strongly dependent on pool size: a 34-species pool has far higher variance and different expected turnover than a 2,287-species pool, purely combinatorially. Figure_bars_scatter shows exactly the monotonic pattern (variance shrinking, turnover falling as n rises) that this predicts. As it stands, your headline comparison among NbS types is not interpretable.

**Fix — rarefaction null model.** For each NbS type with pool size *n*, draw 999 random subsets of size *n* from the full pool of 4,030 modelled species (or, better, from a pool matched on growth form and occurrence count), recompute turnover / persistence / gain / loss per pixel, and report the observed value as a standardised effect size against that null. Then the claim becomes "afforestation with alien species turns over *more than expected for a pool of that size*", which is defensible and much more interesting. Where the effect size is near zero, say so.

It is a loop over binary rasters, cheap once they exist, and remains the highest-value analysis in the paper.

**Secondary fix.** Additionally report a fixed-*n* comparison: subsample every NbS type down to n = 34 and report the distribution across draws. Cheap, and it makes the figure honest at a glance.

**This is implemented — `Code/Null_model_pool_size.R`.** Run it from the project root with `source("Code/Null_model_pool_size.R")`. It reads your existing `*_binary.tif` files once, collapses the 43 climate simulations to a modal presence per species per warming level, and caches sparse species × pixel matrices under `Output/Null_models/`; after that each randomisation is a sparse matrix product rather than raster I/O. One pass produces all three analyses:

| Function | What it gives you | Outputs |
|---|---|---|
| `null_model_A` | Size-matched randomisation: per-pixel SES and rank-based p, run twice (size-matched only, and stratified on occurrence count and range size) | `nullA_regional_*.csv`, `rasters/SES_*.tif`, `fig_nullA_ses_*.png` |
| `null_model_B` | The fixed-*n* comparison above — every type subsampled to the smallest pool from its own species list | `nullB_commonN_*.csv`, `fig_nullB_commonN_*.png` |
| `null_model_C` | Expected metric across a gradient of random pool sizes, with the five observed types overlaid | `nullC_poolsize_curve_*.csv`, `fig_nullC_poolsize_*.png` |

Settings are in the `CFG` block at the top. Set `max_species = 150` for a smoke test before committing to the full run; building the matrices for ~4,000 species is the only slow step (roughly 1–3 hours single-threaded, less with `furrr`) and it is cached, so you pay it once. `Code/Null_model_pool_size_tests.R` checks the metric engine against brute-force computation on synthetic data — run it after any edit to the metric or null-model functions. Section 11 of the script carries draft Methods text and the three ways the result can come out.

**v2:** in the rebuild the null model becomes a pipeline target reading v2's
presence matrices; the validity threshold is a proportion of the simulations
available at each level, and the model-quality filters (`min_boyce`,
`min_back`) are parameters. The v1 runs (including the full run of 2026-12-03)
are diagnostic only: they omit the 243 species with faulty MESS masks and the
~490 species that were never binarised. They are not affected by the
simulation-pairing bug, because the null model aggregates within each warming
level.

### 5.2 Niche truncation for alien species — **serious, must be addressed**

Your occurrences are drawn from the study region. For *Eucalyptus*, *Pinus*, *Acacia mearnsii* and the rest of the alien pool, southern African occurrences represent (a) a truncated slice of the species' realised climatic niche and (b) planting history and propagule pressure rather than climatic limits. A model fitted to that will produce a niche that is too narrow and misplaced, and will therefore *over*-predict both loss and gain under warming. Note that the alien types are precisely where your most extreme results sit (afforestation-alien: highest loss, highest variance).

Three defensible responses, in descending order of effort:

1. **Best, and probably feasible:** refit nothing, but download global GBIF occurrences for the alien species only (Table 1 implies on the order of 250 entries across the alien afforestation and agroforestry classes, fewer once the overlap between them is resolved) and compute, per species, the proportion of the *global* realised climatic niche captured by the southern African occurrences (e.g. in a 2-D temperature–precipitation space, or via niche-overlap indices). Report this as a per-species truncation index, flag heavily truncated species, and run the alien-type results with and without them. This is a supplementary figure and a paragraph, and it converts a fatal objection into evidence of care.
2. **Adequate:** reframe alien-type projections explicitly as "climatic analogues of the conditions under which these species are currently grown or naturalised in southern Africa" rather than as niche projections. This is defensible and arguably the more decision-relevant quantity — practitioners care where a species has demonstrably grown *here*.
3. **Minimum:** a clearly worded caveat plus a statement that alien-type results should be read as relative, not absolute.

Do 1 and 2. Do not do only 3.

**v2 (decided, design doc Q11):** option 1 is built into the pipeline. The fresh
GBIF download is global, so global records come with it. The truncation index
uses CHELSA bioclim climatologies at global and study-area records. The
NbS comparisons are re-run without the most truncated aliens. Models are still
fitted on study-area records only, because the CSAG projections cover Africa
only. The bug review also found that v1 cleaning discarded all records outside
the study rectangle, and that GBIF records almost never flag cultivation. So
the alien niches are truncated *and* dominated by wild/naturalised records,
which strengthens the case for option 2's framing.

### 5.3 Model quality and stacking — **fixable in the Methods and a supplement**

Concrete numbers from `Summary_AUC_Boyce.csv` and `Table_species_information.csv` (v1; recompute for v2):

- 4,351 species modelled; 4,030 retained at AUC > 0.7.
- Median occurrences per retained species: **41** (IQR 27–66); 61% have fewer than 50.
- Boyce index for the retained set: mean **0.52**, median 0.56. **1,614 species (40%) have Boyce < 0.5; 652 (16%) below 0.3; 84 are negative** — i.e. worse than random at predicting where presences occur.

So the AUC filter is passing a substantial number of models that Boyce says are poor. This is a well-known property of AUC on presence–background data, and a reviewer at *Diversity and Distributions* or *GCB* will say so.

Later analysis of v1 found that poor Boyce is concentrated in species with few
presences and small background samples. Species with 20–24 presences had Boyce
< 0.5 in 53 % of cases, against 16 % for the rest. **v2** raises the minimum to
25 presences and fixes the regularisation bug (v1 over-regularised two-thirds
of models), so the v2 distribution should be better. The fixes below still
apply.

**Fix (now on v2 outputs):**
- Report both metrics honestly in the Methods, with the distribution as a supplementary figure. Do not report only "AUC > 0.7".
- Add a **sensitivity analysis**: repeat the headline richness/turnover results using only species with Boyce > 0.5 (n ≈ 2,416) and show the maps and the bar-scatter are qualitatively unchanged. If they change, that is important and you need to know now.
- Add a second sensitivity analysis on occurrence count (e.g. ≥ 50 occurrences).
- **Acknowledge stacking bias.** Summing thresholded binary predictions systematically over-predicts richness (Calabrese et al. 2014 *GEB*; Guisan & Rahbek 2011; Zurell et al. 2016). Two mitigations: (i) present option space as a *relative* quantity throughout (you already scale to 0–1 per NbS type in places — do it consistently); (ii) run one sensitivity check summing continuous suitabilities rather than binaries and report the rank correlation with the binary-stacked maps. If it's > 0.9, say so and move on.
- **Report the MESS masking.** You compute MESS but never report it. Masking novel climate space is correct, but it interacts with your results in a way reviewers will spot: the masked area grows with warming level, and masked pixels cannot register gains. Report the masked fraction per NbS type per warming level, show it as a supplementary map, and state whether turnover was computed on the intersection of unmasked pixels across warming levels (it should be — otherwise the +4 °C comparison is on a different set of pixels from the +1.5 °C one).
  **v2:** in v1 the masked area did *not* grow with warming, because MESS was
  computed against the baseline only and applied to every level, while future
  projections were unclamped. So novel future climates were never masked.
  v2 clamps every projection and computes MESS per stack × warming level, which
  makes this reporting both possible and necessary.

### 5.4 Two smaller ones worth pre-empting

- **Pseudo-inference over pixels.** Means ± SD across ~10⁴–10⁵ spatially autocorrelated pixels are not standard errors and cannot support significance statements. Describe distributions; avoid any language implying tests unless you fit a model that accounts for autocorrelation. Your current figures are honest about this (grey point clouds) — keep them, and keep the text descriptive.
- **Accessibility set to zero at prediction.** This is the standard Baker et al. bias-correction trick but it means you are predicting suitability under maximally-accessible conditions everywhere. One sentence of justification plus a supplementary check (does the spatial pattern change if you instead hold accessibility at its median?) closes it.
  **v2:** 0 lies below every species' training minimum. In v1 this interacted
  with clamping applied at baseline only, creating spurious change; v2 clamps
  every projection. The background is also a bias correction (target-group,
  design doc Q10), so the methods must describe both corrections together. The
  uniform-background sensitivity test on the pilot species shows how much
  they matter.

---

## 6. Analyses to add — all computed from v2 outputs

Ranked by value added per unit effort. You need two or three of these, not all five.

### 6.1 Use the full warming gradient (highest value, lowest effort)

You have +1.5, +2, +3, +4 °C and the draft only reports +2. The dose–response is the most compelling thing you can show. Compute it from v2: in v1 the +2 to +4 °C change measures compared mismatched simulations, producing an artificial jump between +1.5 and +2 °C exactly where a dose–response figure would draw the eye (bug register A1). Two products:

- A single main-text figure: warming level (x) versus persistence / option-space change (y), one line per NbS type, ribbons for the pixel distribution. Your own "parking lot" note anticipates this and it is the right instinct.
- A statement of **thresholds**: at what warming level does each NbS type lose (say) half its contemporary option space over what fraction of the region? This is the sentence that gets the paper cited and quoted.

This also strengthens the paper against the pool-size critique, because the *slope* with warming is less sensitive to pool size than the level is.

### 6.2 Mask to where each NbS is actually possible (high value, moderate effort)

Your own notes flag this ("Mask out that agroforestry only is in croplands"). Agroforestry option space in the Namib is meaningless; afforestation option space inside protected areas or existing closed forest is meaningless. Overlay a land-cover product (ESA WorldCover, or Copernicus Global Land Cover) plus the WDPA and restrict each NbS type to its plausible implementation domain:

- Agroforestry → cropland and mosaic cropland/pasture
- Afforestation → non-forest, non-protected, non-cropland
- Restoration → all natural and semi-natural land, prioritising degraded/transformed-but-recoverable

This turns generic richness maps into decision maps and it is what distinguishes this paper from a biogeography exercise. It also sharpens Objective 3 considerably: the number of *available* NbS options per pixel is a much stronger result once the implementation domains are applied.

### 6.3 Species-level correlates of vulnerability (moderate value, low effort)

A short closing Results subsection, not a stated objective (see §4). One table, one figure. For each species, compute change in climatically suitable area between +1 °C and each warming level, then model it against: nativity, growth form (you have the allocation script), NbS membership, occurrence count, and occurrence-derived niche breadth (SD of MAT and MAP across occurrences) and range extent. Use a simple mixed model or a GAM with family as a random effect.

This produces a genuinely useful practitioner output — *narrow-niched, small-ranged, alien species are the risky bets* (or whatever the data say) — and it answers the question your current draft asks and abandons.

### 6.4 Service-specific option space (highest value for *interest*, moderate effort)

You already have PROTA uses mapped to TDWG level-1 categories, sitting unused. Redo the option-space and turnover analysis for the four or five most policy-relevant use classes — **fuelwood, food, medicine, materials, animal food** — instead of, or alongside, the coarse "agroforestry" label.

Why this matters:
- "Agroforestry species" is a weak construct (see §7); "the pool of fuelwood species available to households in this district" is not.
- It connects directly to Petra Holden's inequity work already in this project, and to Claire's gendered-use framing (food-gathering vs fuel-gathering vs cash-crop species are used by different people). *Warming narrows the fuelwood menu here and the medicinal menu there, and those are different people's menus* is a paper that gets read outside the SDM literature.
- It is the same code with a different grouping vector.

If you can only add one thing beyond the null model, add this.

### 6.5 Environmental correlates of turnover (low value, very low effort)

Supplement material supporting Objective 1, not an objective in its own right (see §4). Regress pixel-level turnover / loss on local ΔMAT, ΔMAP, ΔCDD (consecutive dry days) and baseline climate, per NbS type. Report as a supplementary figure with a spatial-block or SAR error structure. It is worth including because it supports the adaptation message ("if change is driven by rainfall rather than temperature, prioritise drought-tolerant species"), but it will not carry the paper.

---

## 7. Definitional issues in the NbS typology

Reading `Allocating_species_to_NbS_groups.R` against the two write-ups, three things need resolving before submission. These are conceptual, not computational.

**(a) The agroforestry pool is defined by PROTA membership, i.e. "useful plant of tropical Africa" — not "tree or shrub suitable for planting on farmland".** PROTA includes herbs, vegetables and non-woody species. So the agroforestry class as constructed is closer to "useful plants" than to agroforestry, which weakens both the class itself and the native/alien contrast within it. Two options: (i) apply a growth-form filter (tree/shrub only) using your existing growth-form script and re-run the grouping, and state the filter in the Methods; or (ii) rename the class honestly — "useful plants / agroforestry candidate species" — and defend the breadth. Option (i) is better and is a few hours' work.

**Decided 2026-12-04: keep PROTA membership, all growth forms — this departs
from the recommendation above.** Agroforestry systems combine woody perennials
with herbaceous crops (e.g. legumes in alley cropping and intercropping), so the
herbaceous components are part of the system, and a woody-only filter would
exclude genuine agroforestry species. The paper should:
- define the agroforestry pool as species with documented uses (PROTA) that
  can form components of agroforestry systems, woody or herbaceous, and cite a
  definition of agroforestry that includes the crop component;
- report the pool's growth-form composition (woody vs herbaceous) in Table 1
  or the supplement, using `Allocating_growth_forms_to_species.R`;
- be ready for the narrower objection that remains: PROTA lists *useful*
  plants, some of which are wild-harvested rather than cultivated. If a
  reviewer presses, the defence is that they are candidates a practitioner
  could choose to integrate, consistent with the option-space framing (§3).

**(b) The nativity definition is very coarse.** `native_afr` is TRUE if POWO lists the species as native to *any* of Southern Africa, East Tropical Africa, West-Central Tropical Africa or South Tropical Africa (TDWG level 2). So a species native only to Cameroon counts as "native" for restoration anywhere on the mainland, including Cape lowland fynbos. That is not a defensible restoration criterion and a southern African reviewer will say so immediately. POWO returns TDWG level-3 codes; re-derive nativity at country level and make restoration option space country-conditional (species counts toward restoration in pixel *p* only if native to the country containing *p*). Same data, one more filter, much stronger claim. It will reduce the restoration pool, which incidentally also helps §5.1.

**v2 (decided, design doc Q9) — this departs from the recommendation above.**
Native status comes from WCVP (offline, version-stamped), at TDWG level 3, in
place of the POWO API lookups (which also had lookup errors: bug register
A10).
- **Main analysis: regional, not country-conditional.** Native to any
  mainland level-3 unit *inside the study extent*. The rationale is the
  assumption that species can disperse across the mainland study region; it
  also avoids the inaccuracy of assigning native ranges at fine scale. It
  tightens v1 slightly: only the units actually inside the extent count, not
  four whole level-2 regions, so the Cameroon example above no longer
  qualifies.
- **Sensitivity analysis: country-conditional, as recommended above.** A
  species counts toward restoration in a pixel only within its native level-3
  units plus their neighbours.

The paper should justify the regional choice explicitly and present the
per-pixel version as the test of it, since this is the point a southern
African reviewer is most likely to raise.

**(c) NbS types are not mutually exclusive and this is never stated.** `NbS_agroforestry` and `NbS_afforestation` are set independently, so a commercial timber species that is also in PROTA appears in both. Report the overlap explicitly (a five-set UpSet plot or a simple cross-tabulation in Table 1), and say whether it matters for the comparisons in §5.1. Related: the Madagascar/mainland split in Table 1 needs explaining — as written it reads as though there are two separate analyses, and the reader cannot tell whether a species can be counted in both columns.

**v2:** species in both a restoration pool and a planting pool (225 mainland
species in v2) use the same wild model in both pools in the main analysis. A
sensitivity test refits 40 of them on wild + cultivated (iNaturalist) records,
where those add enough new cells, and recomputes the planting pools (design
doc Q8; revised 2026-12-19 from a main-analysis planting model, because
cultivated records are mostly watered garden and street trees). Table 1
should still show the overlap. Note too that
"alien" in the Madagascar planting pools is mostly *mainland natives* (40 of 65
afforestation, 106 of 116 agroforestry in v1). Madagascar is now out of scope
(§10), so Table 1 has a single mainland column.

---

## 8. Internal inconsistencies to reconcile

These are concrete and will each cost you credibility if a reviewer or co-author finds them. **v2:** every count in this table will change after the rebuild; the methods-text errors found in the v1 code review (buffer shape, background, units, and others) are listed in [`v1-bug-register.md`](v1-bug-register.md) §C. Build the species flow diagram (#1) from the v2 pipeline's own tables.

| # | Issue | Detail |
|---|---|---|
| 1 | **Species count is wrong in the draft** | The draft says "only species with >20 occurrences (4030 spp) were kept". In fact 4,351 species were modelled and **4,030 is the count after the AUC > 0.7 filter** (min AUC in `Table_species_information.csv` = 0.7002). The number of species with >20 occurrences is larger. Fix the numbers and add a flow diagram (29,099 → cleaned → >20 occ → modelled 4,351 → AUC-passed 4,030 → assigned to NbS types). |
| 2 | **Three different agroforestry source databases cited** | The report cites AgroForesTree (Orwa et al. 2009); the draft cites Useful Tree Species for Africa (Kindt et al. 2012); the code uses **PROTA**. Only one of these is what you did. |
| 3 | **Report vs draft describe different analyses** | Report: 2,960 species, GBIF only, MaxEnt, +2 °C only, no Boyce, no MESS, no covsel, no BIEN. Draft: 4,030 species, GBIF + BIEN, maxnet, +1.5–4 °C, covsel, Boyce, MESS, target-group background, 500 km buffer, spatial block CV. The report is the older analysis. Make sure no report text or figure is carried into the paper unchecked — especially the numbers in the results narrative ("turnover 10–20%", "losses ~5%, up to 13%"), which come from the earlier run. |
| 4 | **Table 1 counts do not reconcile** | Mainland 34+51+34+130+2287 = 2,536; Madagascar 65+20+112+32+848 = 1,077; total 3,613 ≠ 4,030 modelled. The difference is presumably species in neither category and/or species double-counted across columns — but the reader cannot tell. |
| 5 | **Environmental predictor count** | Draft says 26 climate + 4 soil + 1 accessibility = 31; report says 28 climate + 4 soil. Supplementary Table S1 lists only 9 "raw" variables and is incomplete. |
| 6 | **"Table 1" restoration counts vs. the code** | The code assigns restoration by POWO nativity without a use filter, so restoration = all native modelled species. State that plainly — it is a defensible choice, but currently it is implicit. |
| 7 | **Soil resolution placeholder** | "exported these layers at XX spatial resolution" — fill in. Also state the final analysis resolution explicitly (0.44°? resampled?). This matters: 0.44° is ~50 km, and species with 21 occurrences at 50 km resolution is a real limitation to name. **Checked:** the analysis grid (`rastNA.tif`, all predictor stacks) is 0.25° (10,932 land cells); soils were resampled bilinearly to it. |
| 8 | **Study region inconsistency** | Draft lists 11 countries including Madagascar and Tanzania is absent from the list, but the report's results discuss Tanzania. Reconcile. **Now:** mainland only (Madagascar out); the extent is 10–52°E, 4–36°S, which includes Tanzania, so list the mainland countries the extent actually covers. |
| 9 | **Figure labels missing** | `Figure_maps.png` has black bars where panel titles should be. Cosmetic, but every figure needs to be self-explanatory. |
| 10 | **Code hygiene** | 21 near-duplicate `TES_NbS_SDMs_CHPC*.R` scripts, two Dropbox "conflicted copy" files, `Figures_messy.R`, `Unsure_some_plotting_stuff.R`, and leftover code from another project inside `Measures_of_change.R` (the Keta hub / ssp370 blocks). The draft promises a Zenodo release. Budget two days to produce a clean, ordered, runnable repository — reviewers do look, and it is a cheap way to buy trust. **v2:** the `targets` pipeline (with `renv`) *is* the clean, runnable repository; the v1 scripts stay as provenance for the v1-vs-v2 comparison. |

---

## 9. Positioning and literature

The Introduction currently has the right instincts but reads as a set of notes: several unresolved `(ref)` markers, orphan sentences ("Other issues – spread of invasives", "Tradeoffs among different NbS – cannot restore a grassland as well as plant a forest"), and a long verbatim Seddon quote. It also does not engage with the work closest to yours, which is the single biggest gap.

**You must position against, at minimum:**

- **Kindt and colleagues at CIFOR-ICRAF** — the Agroforestry Species Switchboard, and the suitability-under-climate-change work for African agroforestry species. This is the closest existing work and it needs a paragraph explaining what you add (multiple NbS types in one framework; the native/alien contrast; the option-space and turnover framing; warming levels rather than RCP-year combinations).
- **Gaisberger et al. (2022, *Global Change Biology*)** on threats to African useful tree species — closely related and complementary.
- The **stacked-SDM methodological literature** (Calabrese et al. 2014; Guisan & Rahbek 2011; Zurell et al. 2016; D'Amen et al. 2017) — cite it in the Methods where you defend stacking, not just in the Discussion.
- The **tree-planting critique literature** you already cite (Fleischman, Briske, Bond) plus **Bond, Stevens, Midgley & Lehmann** on open ecosystems, which is the essential southern African framing for why afforestation is contested here.
- **Southern African hydrology and afforestation** (Le Maitre, Scott, Jewitt) — your abstract's water-security angle needs this or it should be dropped.
- **Global warming level framing** — Hauser et al. 2022 is cited; also position against the IPCC AR6 WGII Africa chapter.

**Two framing suggestions:**

- The southern African open-ecosystem angle is your strongest regional hook and it is currently underplayed. Grassland and savanna are not degraded forest; afforestation and even some "restoration" framings actively damage them. Your data can speak to this: if afforestation option space is high precisely where restoration option space for grassland/fynbos species is also high, that is a *conflict* map with real policy bite, and it belongs in the main text (Objective 3).
- Say what is *not* new. "SDMs project range shifts" is not new. "Southern African plants will be affected by warming" is not new. Being explicit about this in the Introduction's final paragraph makes the novelty claim credible.

**Target journals**, in the order I would try them:

1. ***Journal of Applied Ecology*** or ***Ecological Solutions and Evidence*** — best fit for the decision-support framing, and the editors will value the implementation-domain masking (§6.2).
2. ***Global Change Biology*** — if the null model (§5.1) works and the warming-gradient result is strong. Higher bar on the SDM quality issues in §5.3.
3. ***Environmental Research Letters*** or ***One Earth*** — if you add the service-specific/equity dimension (§6.4) and can write it for a policy audience.
4. ***Diversity and Distributions*** — the natural home if the paper ends up being more about the option-space *method* than the southern African result. Expect the toughest methods review.

I would aim at (1) and write for it, rather than aiming at (2) and being desk-rejected into (4).

---

## 10. A sequenced plan

Roughly ordered so that each step de-risks the next. Rewritten 2026-12-04 around
the v2 rebuild: Phase 1 is unchanged, Phase 2 is new (the rebuild), and the
analyses that were Phase 2 now run on v2 outputs.

**Phase 1 — decide what the paper is (about a week; can run alongside Phase 2's first steps)**
1. Adopt the option-space framing (§3) and the revised aims/objectives (§4). Circulate to co-authors and get agreement *before* any more analysis — this determines what you compute.
2. Resolve the typology questions in §7. **All three are now decided:** agroforestry keeps PROTA membership with all growth forms (a), nativity uses WCVP (b), and overlap is reported, with planting models on cultivated records as a sensitivity test (c; design Q8, revised 2026-12-19).
3. ~~Decide Madagascar in or out.~~ **Decided 2026-12-04: mainland only** (design doc Q12). Madagascar may become a companion analysis later. Check that co-authors agree before the pilot, because this decides which species v2 fits.

**Phase 2 — rebuild the SDMs as v2 (see `sdm-pipeline-design.md` §7)**
4. **Inputs:** fresh GBIF (global) and BIEN download with cultivated records; corrected cleaning; WCVP native status; corrected NbS flags; iNaturalist cultivated records; CHELSA for the truncation index. Needs your GBIF login in `.Renviron`.
5. **Timing:** write the per-species functions and time ~10 species chosen for size. Decides whether the laptop is enough.
6. **Pilot (~150 species):** the whole pipeline, stratified by NbS type, presences and v1 Boyce. Produces the **v1-vs-v2 comparison** (the "robust to the corrected pipeline" analysis) and the uniform-background sensitivity test.
7. **Full run** (days of compute; needs your go-ahead), then the species flow diagram and the §8 reconciliation from the v2 tables.

**Phase 3 — the analyses that make it defensible (two to three weeks, on v2)**
8. Rarefaction null model for pool size (§5.1). **First analysis on v2 outputs** — the result determines what you can claim.
9. Boyce and occurrence-count sensitivity analyses (§5.3), plus the per-pixel nativity sensitivity (§7b).
10. MESS masking audit: masked fraction per type per warming level; recompute turnover on a common unmasked pixel set (§5.3).
11. Niche-truncation index for alien species (§5.2; built into v2).

**Phase 4 — the analyses that make it interesting (two to four weeks)**
12. Full warming-gradient figure and threshold statements (§6.1).
13. Implementation-domain masking (§6.2).
14. Pick **one** of: service-specific option space (§6.4, recommended) or species-level vulnerability correlates (§6.3).

**Phase 5 — write (three to four weeks)**
15. Build the figure list first, then write to it. Suggested main-text set, keyed to the three objectives in §4:
    - **Fig. 1** Conceptual figure: option space, and the three outcomes (robust / contracting / substituting). A schematic, not data. This figure does more work than any other in getting the paper accepted.
    - **Fig. 2** *(Obj. 1)* Contemporary option space, five NbS types, implementation-domain masked.
    - **Fig. 3** *(Obj. 1)* Warming gradient: persistence and option-space change vs +1.5/+2/+3/+4 °C, by NbS type, with the null-model expectation shown.
    - **Fig. 4** *(Obj. 2)* The three-way classification mapped, at +2 °C (with +4 °C in the supplement).
    - **Fig. 5** *(Obj. 3)* Decision space: number of NbS options retained per pixel, and where options conflict.
    - **Fig. 6** Either service-specific option space (folded into Obj. 1) or the species-level vulnerability correlates from §6.3. Six main figures is already at the upper end — if the paper is running long, this is the one to move to the supplement.
16. Supplement: species flow diagram, AUC/Boyce distributions, full Table S1 of predictors, MESS masking maps, all sensitivity analyses (including v1 vs v2, background, nativity, truncation), per-species results table.
17. Mint the Zenodo DOI for the v2 pipeline (§8 #10).

**Two things to decide early with co-authors**
- ~~Is Madagascar in or out?~~ **Decided: out (mainland only).** It is biogeographically distinct, it doubled the typology bookkeeping, and it was handled inconsistently across the report, the draft and the code. The v1 data added two more reasons: the Madagascar-only species were the worst-modelled group (Boyce < 0.5 for 59 % against 21 % on the mainland), and "alien" in Madagascar's planting pools mostly meant mainland natives. The title, abstract, species counts and Table 1 should say "mainland" explicitly.
- Is water security part of the story? It is in the draft's Introduction and abstract framing, but nothing in the analysis touches hydrology. Either bring in a water-relevant analysis (e.g. option space intersected with strategic water source areas — a well-defined layer for South Africa) or remove the water framing.

---

## 11. Smaller line-level notes on the draft

- The Introduction's first three paragraphs cover NbS generally, then afforestation critique, then climate change in southern Africa — but the logical spine (NbS depend on species → species depend on climate → climate is changing → therefore the *choice set* changes) is never stated as such. Add a short paragraph making that chain explicit; it also sets up the option-space framing.
- The Seddon block quote should be paraphrased. Long verbatim quotes are unusual in this literature.
- "Evidence for species richness in supporting NbS?" — this is a real question and it needs an answer in the text, because your entire richness-as-option-space premise rests on it. The honest answer is that richness here is a measure of *choice*, not of *function*, which is a different and easier claim to defend.
- Methods, background points: "within a 500 km buffer area around occurrences… (Barve et al., 2011??)" — resolve. Also justify 500 km; it is generous for herbaceous species and will be queried.
- Methods, regularisation: you select the regularisation multiplier on AUC and then evaluate with AUC. Say explicitly that selection used cross-validated AUC on held-out spatial blocks, so it is not circular — or if it isn't, note the limitation.
- Methods: "Species were only retained… AUC>0.7" — add Boyce, per §5.3.
- Results section currently consists of objective headings with figures pasted under two of them and nothing under the other two. Once the objectives are settled (§4), write the Results as three subsections mirroring them exactly, plus the short species-level subsection from §6.3 if you keep it.
- The "Parking lot" contains several good ideas (exposure maps; future-opportunity ratio of gains to exposure; complementarity; cropland masking). The gains/exposure ratio is genuinely nice but hard to interpret at the extremes — I would fold it into the three-way classification in Objective 2 rather than present it as its own index.

---

## 12. What I'd do first

Rewritten 2026-12-04. The original first step, running the null model on v1, is
no longer the gatekeeper: its result would describe v1, whose change measures
and species set are wrong. It was run (full set, 2026-12-03) and is kept as a
diagnostic only.

1. **Rewrite the aim and objectives (§4) and circulate them** — unchanged, and
   it costs no compute.
2. **Confirm the scope decisions with co-authors** before the pilot: mainland
   only (§10) and the agroforestry pool kept at all growth forms (§7a). Every
   decision that changes what v2 models is now taken.
3. **Start the v2 inputs:** put your GBIF login in `.Renviron` and run the
   occurrence download, the slowest step to wait on. Meanwhile, build the
   per-species functions and time ~10 species (design doc §7, step 1).
4. **Run the pilot**, then the null model on the pilot's presence matrices
   (`max_species`-sized). That is the first look at whether the headline
   comparison survives on corrected models.
