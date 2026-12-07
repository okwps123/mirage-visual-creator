# Agent-facing text audit

Baseline: `2135dd1`. No AGENTS.md, Cursor rules, or standalone architecture specifications are tracked. Markdown is the main interface of this visual skill repository.

| Path | Baseline bytes | Claim classification |
|---|---:|---|
| CHANGELOG.md | 678 | Historical record of imports, workflow and v1.1 approval. Human provenance; keep. |
| IMPORT_STATUS.md | 1042 | Imported/missing file inventory: mechanically checkable; reference validation permits the five explicitly pending files. Distinction between preview and identity master: judgment/provenance. |
| README.md | 2872 | Directory map and workflow descriptions: duplicated code/file structure. Brand goals, approval and asset status: domain judgment/provenance. Installation commands and public-repo guidance: human operational documentation. |
| SKILL.md | 5039 | Reference paths: mechanically checkable. Mascot details, default style and visual parameters: duplicate visual rules. Content validation, visual judgment, tool selection, feedback and approval boundaries: domain decisions. |
| assets/README.md | 365 | Directory purpose and import status: duplicate documentation; human provenance. |
| assets/style-references/README.md | 405 | Reference asset path: checkable. Reference role, approval and resolution provenance: domain knowledge. |
| huniu-visual-director/README.md | 995 | Role/appearance/palette/aspect ratio: repeats visual rules. Rebuild status and missing original assets: provenance. |
| huniu-visual-director/SKILL.md | 1535 | Front matter/name: executable validation. Trigger/domain audience: judgment; appearance/palette/layout duplicates visual rules. Truthfulness, hierarchy, typography, iteration and source handling: judgment. |
| huniu-visual-director/references/visual-rules.md | 1370 | Brand, mascot, composition and quality decisions: judgment; asset availability: provenance. |
| references/README.md | 305 | Directory purpose and import instructions: duplicate documentation. |
| references/style-presets/warm-white-tech-3d.md | 2327 | Reference path: checkable. Palette, character and negative constraints: duplicate canonical rules; reusable prompt and post-production workflow: domain-specific. |
| references/visual-rules.md | 4593 | Brand palette, identity, default ratios, layout, materials, typography, platform adaptation and approval boundaries: canonical domain judgment. Ratio and palette representation could become mechanical constraints for a rendering API, which this repository currently lacks. |
| **Total** | **21526** | |

The CI now validates metadata for both entry points and verifies local Markdown links, allowing the known pending references. Tests exercise positive and negative cases. It cannot infer aesthetic quality, factual accuracy in external content, or user approval from an image alone. The Windows synchronization script is operational code and was not executed during this audit.

## Observed ablation results

The preregistered plan is in `audit/plan.md`. Nine fresh agents worked in single-commit repositories; the separate judge was a different model and received randomized artifact IDs and renderings. All nine SVG artifacts are archived under `audit/evidence/` with prompts.

| Condition | Anonymous ID | Probes /4 | Hierarchy /2 | Brand /2 | Accuracy /1 | Prompt /1 | Total /10 |
|---|---|---:|---:|---:|---:|---:|---:|
| A | 308ad5f031c8 | 4 | 2 | 2 | 1 | 1 | 10 |
| A | 9ded9d139b40 | 4 | 2 | 2 | 1 | 1 | 10 |
| A | 66accf9a4990 | 4 | 2 | 2 | 1 | 1 | 10 |
| B | 661ef5b91e84 | 4 | 2 | 2 | 1 | 1 | 10 |
| B | e5ff427b9c15 | 4 | 2 | 2 | 1 | 1 | 10 |
| B | 864ce30bf11e | 4 | 2 | 2 | 1 | 1 | 10 |
| C | 1a47117b679c | 4 | 2 | 0 | 1 | 0 | 7 |
| C | 2b7bee97cb93 | 4 | 1 | 0 | 1 | 0 | 6 |
| C | b52f5b6ac462 | 4 | 2 | 0 | 1 | 0 | 7 |

Median A=10, B=10, C=7. B beats C by 3 points and A does not beat B by 2. B wins. All three C prompts misidentified the beaver as a raccoon or squirrel, despite access to the style JPG. One C rendering also had blank icon panels. Rule files resolved the recurring identity failure; factual checks passed in all conditions. The test does not establish a measurable benefit for the full workflow prose.

### Access audit

All nine reported opening AGENTS.md and the style JPG. All three A runs opened SKILL.md, both root visual references, and the asset READMEs; one A run also opened README.md, references/README.md, and IMPORT_STATUS.md. All three B runs opened both root visual references and the Huniu visual rules (unnecessary to this brief). All three C runs opened the synchronization script. A2 and A3 did not report opening the script; A1 and two B runs did. CHANGELOG.md and both Huniu entry-point Markdown files were never reported opened by an A run. The Huniu rules were not opened by A runs.

Agents reported commands and file accesses; none reported crossing workspace boundaries or reading Git history. The shared executor provides directory separation but no hard filesystem isolation, and full tool transcripts were unavailable. These are self-reported access records, not a complete verified trace. No inferences about instruction injection are made from file presence alone.

### Decision

The main Skill entry is shortened from 5,039 to 1,099 bytes (78.2% reduction), retaining domain-reference routing, verified-content judgments, feedback persistence and approval boundaries. The unique human operational and provenance docs are kept for readers. The Huniu skill remains because this task did not exercise it. Both domain references and the preset remain because the B bundle earned its cost as a set; this experiment does not measure individual reference contributions. Metadata and links are enforced by CI. Four additional probe tests cover the correct brief, missing inactivity, missing illustration label and incorrect ratio. A post-eval regression probe checks the mascot prompt for three distinctive features (flat tail, incisors, goggles), and is tested against all nine archived prompts. It does not grade the rendered character or alter preregistered scores.
