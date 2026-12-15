# Multi-view label reconstruction with fragment fusion

## Prompt 1

I have several images of a museum insect specimen that is pinned with the labels on the same pin. The images are taken from several angles because the specimen will obscure some labels depending on the angle of the picture. What I want to do is to find the true text of the labels using some method to either pick the best image text or assemble the images into a single best text using several or all of the images. What strategy would you recommend? You may ask questions for clarification.

## Initial reply before answering question

This is a fun problem — multi-angle label OCR on a pinned specimen. The core challenge is exactly what you described: the specimen occludes different labels depending on the angle, and each angle has different distortion, lighting, and focus. Here's my recommended strategy:

## Phase 1 — Per-image OCR (get raw candidates)
1. **Run OCR on each image independently** (I can do this with the vision model via `analyze_image`).
2. **Normalize the output** before comparing: collapse whitespace, unify punctuation/quotes, strip trailing commas, and handle common OCR confusions (0/O, l/I, rn/m, etc.). Museum labels are often typewritten or handwritten in specific fonts, so a light normalization pass helps a lot.
3. **Record metadata per candidate**: which image, approximate position of the label (top/bottom-left, etc.), and a confidence/heuristic score (e.g., text length, fraction of "weird" characters, how centered the label is in the image).

## Phase 2 — Merge per-label (the key step)
The tricky part is knowing *which candidates belong to the same physical label*. Two approaches depending on your setup:

**Option A — Spatial clustering (best if you have rough position info):**
- If you can tell me roughly where each label sits in each image (or if the images are close-up shots of individual labels), group candidates by position.
- Within each group, pick the best candidate by score, or merge: take the text from the highest-quality image but let it fill gaps in lower-quality ones (e.g., image 1 reads "Coleoptera" but image 2 reads "Coleoptera: Cerambycidae" — merge into the longer, more complete version).

**Option B — Semantic dedup (if positions are unclear):**
- Compare all candidates pairwise by string similarity (Levenshtein / token overlap). Near-duplicates are the same label seen from different angles.
- Cluster them, then for each cluster pick the "consensus": longest text wins ties, but require that overlapping tokens agree (reject candidates that contradict a majority). This handles the case where one angle captures a line another misses.

## Phase 3 — Verification pass
- Once you have a merged text per label, do a **targeted re-read**: show the vision model the merged text *plus* the individual image OCRs and ask it to verify/correct against the images. This catches merge errors (e.g., a digit misread in one angle that got propagated).
- For museum labels specifically, flag anything that looks like a date, catalog number, or locality that conflicts between angles — those are the high-value fields and worth a manual look.

## Phase 4 — Output
- Assemble into a clean transcription, one label per block, with per-label confidence notes and a record of which image contributed each part.

---

**A few questions before I start:**

1. **How many images are we talking about?** (3–5 vs. 20 changes whether I do exhaustive pairwise merging or a simpler pick-best approach.)
2. **Are the labels handwritten/typewritten or printed?** Handwriting (especially old collector script) is much harder and changes the strategy.
3. **Do you want me to actually run this now?** You'd need to attach the images — I can OCR them one by one and then do the merge. Or if you just want the method documented as a reusable recipe/prompt, I can write that up instead.
4. **Is the goal transcription only, or do you also want structured fields** (collector, locality, date, catalog number) extracted? Structured extraction makes the cross-image verification much more reliable because you can compare field-by-field.

Which direction do you want to take it?

## Answers

1. More like 4-8 images.
2. There will be both handwritten and typewritten labels.
3. Don't run this now, I'm looking for a strategy. Either using LLMs or old fashioned image (or other) techniques.
4. Ultimately I will extract structured fields, but I have prompts and methods for that, so for now just OCR.

Great — with 4–8 images and mixed handwriting/typewritten, here's a concrete strategy I'd recommend. It's a hybrid: classical CV for candidate generation and alignment, VLMs for actual reading and adjudication.

---

## Recommended pipeline

### Step 1 — Preprocessing (classical CV, cheap and high-leverage)
Per image, per label region:
- **Crop label regions** (manually or via a text detector like CRAFT/EAST — museum labels are high-contrast rectangles on a light background, so even simple thresholding + contour finding works).
- **Deskew and perspective-correct** each crop. Since you shot multiple angles, the *same* label appears in different quadrilateral distortions across images. Perspective correction via detected corners makes later comparison much more reliable.
- **Enhance**: grayscale → CLAHE (contrast normalization) → mild denoise. For handwritten pencil/faded ink, CLAHE is the single biggest win. For sharp typewritten text, don't over-smooth — preserve stroke edges.
- Keep an **unprocessed copy** too — enhancement can destroy faint handwriting that the raw image preserves.

### Step 2 — Candidate OCR (two parallel readers)
Run **two different OCR engines** on every crop and keep both outputs:
- **A VLM** (like the Qwen/MiniCPM-V options we discussed) — better at handwriting and messy layouts; prompt it to output text verbatim with `[?]` for illegible characters rather than guessing. This is important: *instructing the model to admit uncertainty* dramatically improves downstream merging.
- **A classical/traditional OCR engine** (Tesseract with `--psm 6/7` per line, or PaddleOCR) — better at typewritten text, deterministic, and gives you **confidence scores per character/word** for free.

For typewritten labels, prefer the traditional engine's output when confident. For handwriting, prefer the VLM. Don't trust either blindly — Step 3 resolves conflicts.

### Step 3 — Correspondence: group crops of the same label
With 4–8 images you can afford **exhaustive pairwise matching**:
- **Primary: visual similarity.** Compute embeddings of the deskewed label crops (even a simple perceptual hash or a small ViT embedding works) and match across images. Same label from different angles will cluster tightly. This is more robust than trying to match text, because a bad OCR won't corrupt the geometry.
- **Secondary: fuzzy text matching.** For pairs the visual step is unsure about, compare candidate texts with normalized token similarity. Require structural agreement (same line count, similar length) — a real "same label" pair will have that even with OCR noise.
- Manual sanity check: with only 4–8 labels × 4–8 images, eyeballing the clustering matrix takes two minutes and catches anything weird.

### Step 4 — Per-label fusion
For each cluster (one physical label):
1. **Rank candidates**: prefer the crop where the label is largest (least perspective compression), best-lit, least blurred. Simple heuristics: Laplacian variance for sharpness, and crop area after perspective correction.
2. **Line-level alignment**: align the text lines across candidates (they should be 1:1 or near-1:1 after deskewing). Align at the *line* level, not the whole-block level — that way a single corrupted line doesn't poison a good label.
3. **Per-line merge with majority voting**: for each aligned line, compare tokens across candidates.
   - If ≥ half the readers agree on a token → take it.
   - If one candidate has extra text where others have `[?]` → accept the extra text (it saw what others couldn't).
   - If two readers **conflict** on a legible token → flag it, don't auto-resolve. Museum label conflicts are usually a digit or a letter in a name, and a wrong auto-pick is worse than a flag.
4. **Confidence-weighted fallback**: where voting ties, prefer the traditional engine for typewritten lines and the VLM for handwriting lines.

### Step 5 — Targeted verification pass (VLM re-read)
Take the fused text per label and do one more VLM call: show the model the **best 2–3 original crops** plus the fused text, and ask it only to **verify and correct the flagged/uncertain spans** — not re-transcribe everything. Narrow asks are far more reliable than "transcribe this again."

### Step 6 — Output
One block per label:
- Fused transcription
- Inline flags for conflicts (with what each image claimed)
- Provenance: which image/angle won each line
- Confidence per line

## Practical notes

- **Order matters**: the fusion step is where most pipelines go wrong, because people merge whole-block strings. Line-level alignment is the difference between "mostly right" and "actually usable."
- **The `[?]` convention is critical.** Without it, OCR engines hallucinate confident garbage, and majority voting becomes meaningless.
- **For handwriting specifically**, consider that the same label from two angles may have *different specular glare* hiding different words — the multi-angle setup is genuinely your biggest asset. Make sure the fusion step treats "image A saw a word image B couldn't" as a feature, not a conflict.
- **Effort estimate**: Steps 1–2 are scriptable and one-time; Step 3–4 are where you'll iterate; Step 5 is nearly free once the rest works.

If you later want this as a reusable Lemonade recipe/prompt set (VLM prompts for verbatim-with-`[?]` transcription, verification prompts, etc.), I can draft those too — just ask when you're ready.

---

## Prompt 2

Sometimes the labels are all on the same pin and they overlap, will that be a problem?

## Reply

Yes, that's a genuinely harder case than specimen occlusion, and it's worth being upfront about the physics of it: if two opaque paper labels are stacked on the same pin, the hidden portions are **not recoverable from any angle** — no amount of OCR cleverness fixes information that was never photographed. But multi-angle shooting still helps a lot, and there are specific tactics:

## Why overlap is different from specimen occlusion
- Specimen occlusion: the label is fully visible in *some* image — you just need to find it.
- Label-on-label occlusion: the buried label may only be *partially* visible in *every* image. You're no longer picking the best image; you're reconstructing from partial views.

## Tactics that help

**1. Shoot "down the stack" angles.**
The single most valuable angle is looking straight down the pin axis (from above the label stack), where labels fan out radially and each label's outer edge is visible. Side angles show you the top label well but compress the ones below into thin slivers. If you still have the specimen, even 1–2 extra shots from directly above/below the stack are worth more than any OCR improvement.

**2. Treat each label as "layers," not "positions."**
In my Step 3 correspondence logic, instead of grouping by spatial position, group by *layer identity*: the top label is consistent across all angles, but "second label" is only identifiable from angles where its edge peeks out. Practical rule: crop each visible sliver/edge separately, OCR each independently, and merge fragments that plausibly belong to the same underlying label (same font, same ink, same line-height, continuing text).

**3. Fragment-merge instead of whole-label OCR.**
For a partially buried label, expect output like `"...ptera: Ceramb..."` from one angle and `"...ra: Cerambycidae"` from another. Overlap-merge these fragments: find the shared substring and splice. This works well when the visible portions overlap between angles — another reason the fan-out angles matter.

**4. Use physical context cues.**
- Label edges visible in one image tell you a label *exists* even if no text is readable — record it as a stub rather than silently dropping it.
- Stack order (which label is on top) is usually consistent; if you establish it from one good image, it helps you interpret slivers in others.

**5. Decide your completeness policy up front.**
For museum records, a flagged partial transcription (`[partially occluded, 2 of ~4 lines legible]`) is more honest and more useful than a confident guess. Build the `[?]`/flag convention from Step 2 to distinguish "occluded here" from "illegible everywhere" — they mean very different things for your downstream field extraction.

**6. If the specimen is movable and you have permission.**
Gently fanning the labels (or removing the pin and photographing labels flat, one per image, with the specimen noted separately) is the *actual* best solution — flat, isolated labels OCR dramatically better. I know this isn't always acceptable for curated specimens, but it's worth raising if the collection allows it. Many museums digitize labels this way for exactly this reason.

## Bottom line
Overlap doesn't break the pipeline, but it changes the success criterion: instead of "find the image where the label is fully visible," it becomes "collect every legible fragment from every angle and splice them, then flag what remains unrecoverable." The images you already have may still be enough — the fan-out-angle tip (#1) is the only one that requires new photography, and it's optional.

---

mildly curious, what would you call this approach?

Fun question. It doesn't have a single standard name, but it's a recognizable pattern in the literature, and it goes by a few names depending on which community you ask:

**Descriptive names:**
- **Multi-view ensemble OCR** — the most literal description: multiple views of the same object, combined with voting/merge logic.
- **Partial-view document reconstruction** — emphasizes that you're assembling a whole from fragments no single view captured.
- **Cross-angle consensus transcription** — if you want to emphasize the majority-voting adjudication step.

**Names from related fields:**
- In the document-imaging world, the closest established term is **rectification and fusion** — the deskew/perspective-correction step is literally "rectification," and the merge is "fusion." So "rectify-then-fuse" captures Steps 1 and 4 neatly.
- In multi-OCR-engine pipelines, what we did in Step 2 is called **OCR hypothesis combination** or **classifier/recognizer fusion** — running multiple engines and arbitrating between their outputs is a classic pattern (it predates VLMs; Tesseract + CRNN ensembling worked this way in the 2010s).
- The `[?]`-and-verify pattern in Steps 2 and 5 is essentially **uncertainty-aware transcription with targeted re-reading** — the "ask again only about the uncertain spans" trick shows up in VLM literature as *selective* or *cascade* inference.

**If I had to coin one name for the whole thing**, I'd call it:

> **Multi-view label reconstruction with fragment fusion** — or for short, **"MV-LRF"**.

It captures the three things that make it distinct from plain OCR: (1) multiple views of the same physical object, (2) fragments merged rather than whole-texts voted on, and (3) explicit uncertainty instead of forced guessing.

If you ever write this up as a recipe or a blog post, "multi-view ensemble OCR with fragment fusion" would be the most searchable phrasing — those are terms people actually use when describing similar setups for historical documents, herbarium sheets, and coin inscriptions (numismatics has a surprisingly similar problem: worn coins photographed from multiple angles).
