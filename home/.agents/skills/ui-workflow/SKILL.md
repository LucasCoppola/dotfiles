---
name: ui-workflow
description: Entry point for all frontend UI work. Routes to Impeccable and Emil Kowalski's skills, which are hidden from the skill list, and runs them as one pipeline. Use when building or changing a component, screen, or flow; adding or fixing motion and interaction; when an app feels off, slow, or over-animated; for mobile web; when surveying an app for what to improve; or when reviewing UI before shipping.
---

# UI workflow

One pipeline over two toolkits. The design skills are installed but hidden from the skill list, so this skill is the only way they load: read each one's `SKILL.md` by the relative path below, in the order the pipeline names, and follow it as if it had been invoked.

**Ownership.** Impeccable owns *how it looks*: composition, visual world, hierarchy, type, color, copy, critique. Emil's skills own *how it feels*: whether and how things move, interaction, robustness under real data, library choice. The project's design docs and the user's brief outrank both.

**Design docs.** The project's product and design docs are whatever its AGENTS.md designates (for example `docs/product.md` and `docs/design-system.md`); PRODUCT.md and DESIGN.md are only the fallback when nothing is designated. Every mention of PRODUCT.md or DESIGN.md in this skill and in the loaded skills means those designated files. When docs are designated, Impeccable's `NO_PRODUCT_MD` / missing-DESIGN.md directives do not apply: read the designated docs as its context, and never run `init` or `document` or create a parallel PRODUCT.md, DESIGN.md, or design sidecar unless the user asks.

**Mode decides the motion rules.** On Operate and Read surfaces (app UI, dashboards, settings, docs) Emil's rules are binding: frequency gate, transform/opacity, UI motion under 300ms. On Persuade and Experience surfaces (landing, marketing, showcase) Impeccable's authored-moment latitude applies, and Emil's rules still govern every control and overlay on that page.

## Skills

Paths are relative to this skill's directory.

| Skill | Path | Reach for it to |
|---|---|---|
| impeccable | `../impeccable/SKILL.md` | init, document, shape, new-work, critique, audit, polish, harden, adapt, layout, typeset, colorize, clarify, generate |
| prototype | `../prototype/SKILL.md` | build 2–5 divergent variants of one component behind a picker |
| pick-ui-library | `../pick-ui-library/SKILL.md` | choose a dependency (dialog, drawer, toast, command menu, OTP, numbers, charts, DnD, virtualization) |
| animate | `../animate/SKILL.md` | build one web animation |
| choreograph | `../choreograph/SKILL.md` | coordinate several elements moving together |
| gestures | `../gestures/SKILL.md` | drag, swipe, sheets, snap points, hold |
| emil-design-eng | `../emil-design-eng/SKILL.md` | component interaction polish when no narrower skill fits |
| apple-design | `../apple-design/SKILL.md` | springs, momentum, materials, Apple-like feel |
| animation-vocabulary | `../animation-vocabulary/SKILL.md` | name an effect the user describes vaguely |
| break-ui | `../break-ui/SKILL.md` | worst-case data behind a toggle |
| animation-performance | `../animation-performance/SKILL.md` | dropped frames, jank |
| review-animations | `../review-animations/SKILL.md` | strict motion review ending in Approve or Block |
| improve-animations | `../improve-animations/SKILL.md` | audit all motion into handoff plans |
| find-animation-opportunities | `../find-animation-opportunities/SKILL.md` | propose missing motion with exact values |
| ask-sonner | `../ask-sonner/SKILL.md` | anything involving Sonner toasts |
| learn-taste | `../learn-taste/SKILL.md` | turn the user's corrections into DESIGN.md rules |

**Direct call.** When the request names one of these skills (`/skill:ui-workflow review-animations src/dialog.tsx`, "run impeccable critique on settings"), load that skill and run it alone. Skip the pipeline.

## 1. Classify

Pick exactly one track before touching code, and state it in one line with the size.

- **Tweak**: one value, one state, one copy line. Load only the owning skill, apply its rules, and finish. Sections 2–6 do not apply.
- **Focused**: one concern on one existing element (animate this popover, fix this tooltip's timing, make this sheet draggable, stress-test this table). Load the owning skill from the table and run it. If it produced or changed motion, run `review-animations` on the result (step 2.8). Then the closeout.
- **Build**: a new component, screen, or flow, or a change that spans several concerns. Go to 2.
- **Upkeep**: the app "feels off", "too slow", "too static", or the user wants a motion pass over existing UI. Go to 3.
- **Mobile**: the work is touch-first or a web app that must feel native on a phone. Go to 4.
- **Survey**: no target in mind; the user wants to know what is worth improving across the app. Go to 5.

## 2. Build

Run in order. Skip a step only when its condition is false, and say which you skipped.

1. **Context.** Run Impeccable's Setup (its `context` launcher) and read the design docs. When the project has no product doc at all and the work is a new surface, offer `impeccable init` once and continue without blocking on it.
2. **Plan**, only for a screen or flow: `impeccable shape`.
3. **Explore**, only when the direction is genuinely open (the user is unsure, or two forms are plausible: modal vs popover, list vs grid). For one component use `prototype`; for page-level visual direction with a running dev server use `impeccable generate`. **Stop for the user's pick.**
4. **Dependency**, when the piece is a standard component a library already solves: `pick-ui-library`, before writing it by hand.
5. **Build the surface** with Impeccable (new-work for a surface, the matching refine command for existing UI), reading its craft-floor before editing.
6. **Motion**, when anything moves: `animate` for one element, `choreograph` for groups, `gestures` for finger-driven, `ask-sonner` for toasts. Their frequency gate may produce zero motion; that is a valid result.
7. **Stress**: `break-ui` on the built piece. Apply fixes that have one obvious answer; carry its "Decisions for you" into the closeout.
8. **Review motion**, when step 6 produced or changed motion: `review-animations` on the diff. On Block, fix the findings and review again, at most two rounds. When a dev server runs, also run Impeccable's motion capture from its `animate` reference for pixel-level evidence.
9. **Visual pass**: `impeccable polish` on the changed surface; for a whole new screen, `impeccable critique` first.
10. **Closeout** (section 6).

**Completion criterion:** every step is done or explicitly skipped with its reason, review-animations ended in Approve (or the remaining Block findings are listed), and the closeout ran.

## 3. Upkeep

Each stage proposes; the user accepts before the next one builds. Stop after every stage that ends in a proposal.

1. `improve-animations`: audit existing motion. If there's too much motion, favor removal plans. **Stop for the user to pick plans.**
2. `find-animation-opportunities`: proposals only. **Stop for the user to accept by number.**
3. Apply approved removals directly; use `animate` (or `choreograph`) for approved additions and refinements.
4. `animation-performance` on everything that changed.
5. Optional visual pass: `impeccable audit`, then `polish`.
6. Closeout.

When the user is unsure which upkeep stage applies, ask one question: is the problem *bad*, *missing*, or *too much* motion? Start at `find-animation-opportunities` for missing motion or `improve-animations` for existing motion.

## 4. Mobile

1. `pick-ui-library` for the drawer, sheet, or carousel.
2. `gestures` for snap points, dismissal, and what must not start a drag.
3. `animation-performance` with realistic data volume.
4. `break-ui` at a narrow viewport, then `impeccable adapt` to check touch targets, hover-only affordances, and layout across viewport sizes and safe areas.
5. Closeout.

## 5. Survey

Read-only from recon to report: source files stay untouched, and the only writes are Impeccable's own `.impeccable/critique/` snapshots. It ends in a short ranked list the user picks from.

1. **Recon.** Read AGENTS.md and the design docs. List the screens with their mode (Persuade, Operate, Read) and pick the 2–3 people use most. Note three kinds of prior state: uncommitted changes in `git status` (in-flight work; report findings on those files separately), idea lists such as `todo.md` (context, never approved work), and earlier critiques or prototypes in `.impeccable/critique/`. When the product doc doesn't say who uses the app and for what, ask up to 3 questions before ranking anything.
2. **Rendering.** Decide what can be seen. When a dev server can run, check which screens render signed out. For screens behind auth, ask the user for a way in (a signed-in dev session, a fixture or preview route) or mark them code-only. Seed, reset, and migration scripts can wipe local data: run them only when the user says so.
3. **Passes.** Judge against the design docs first and the skills' rules second; a project rule that differs from a skill's default is the standard, not a finding. Run each pass in its read-only form:
   - Impeccable `detect` over the source dirs, then `audit`.
   - Impeccable `critique` on the top screens, rendered when possible. Its closing question waits for the merged report.
   - `improve-animations` at quick effort, Phases 1–3 only, with no plan files.
   - `find-animation-opportunities` on the top screens.
   - `break-ui` Phases 1 and 4 by reading code: map the dynamic fields and predict what breaks, with no dataset or toggle.
   - For phone-heavy products, inspect touch targets, hover-only affordances, and narrow viewport layout without changing source.
4. **Merge.** One list of at most 10 items, findings that several passes reached merged into one. Rank by user impact (how often the screen is used × how badly it fails) against effort. Each item names the screen, the finding, its evidence (`file:line` or a screenshot path, marked *rendered* or *code-only*), the track that would fix it (Tweak, Focused, Build, Mobile), and its size. Close with a **Cut** line naming what was dropped and why, and a **Conflicts** line for any design-doc rule the evidence argues against, framed as a question for the user.
5. **Stop.** Ask the user to pick items by number. Each picked item then runs as its own track.

**Completion criterion:** every pass ran or is listed as skipped with its reason, every item carries evidence marked rendered or code-only, and no source file changed.

## 6. Closeout

Run at the end of every Focused, Build, Upkeep, or Mobile track, and whenever the user says "wrap up" or "done".

1. Report in a few lines: track, what shipped, skipped steps and why, open decisions from break-ui or review-animations, and what needs a real device or a human eye (feel, springs, crossfades).
2. **Taste.** Run `scripts/session-digest.sh` first: compaction drops early turns from your context, and the digest restores every user message and edited file from the transcript on disk. If the digest or context shows at least one design correction (explicit correction, a repeated nudge, a rejected variant, or a user edit to a file you wrote, found by diffing the EDIT paths against what you last wrote), run `learn-taste` phases 1–5 with the digest as its Phase 1 source and stop at its report. Write only on approval. When there were no corrections, say so in one line.

## pi adaptations

These override the matching instructions inside the loaded skills.

- **Invocation names.** pi has no `/animate`-style commands. When a skill tells the user to run `/x` or `/emil:x`, tell them to ask for it, or to run `/skill:ui-workflow x`.
- **No sub-agents.** `improve-animations` runs its parallel audit as sequential passes in this context; say so in its report. Its `execute <plan>` mode has no isolated worktree here: implement the plan in this session after the user approves it, then run `review-animations` on the diff. Impeccable's reviewers use their `degraded/` inline fallbacks, disclosed as Impeccable instructs.
- **Session transcripts.** Read them through `scripts/session-digest.sh [file ...]` rather than raw: the raw JSONL is hundreds of KB. With no argument it reads the current session (`$PI_SESSION_FILE`). For `learn-taste <sessions>`, pass earlier files from `~/.pi/agent/sessions/--<cwd with / replaced by ->--/`, newest last by filename.
- **Where learn-taste writes.** In a designated design doc (see Design docs), add each rule under that doc's existing heading that matches it, and create a heading only when none fits. The rest of this item applies to a spec-format DESIGN.md.
- **DESIGN.md is shared.** Impeccable writes it in the Google DESIGN.md spec order. When `learn-taste` picks a section, map its names onto the spec headings instead of creating new ones:

  | learn-taste | DESIGN.md section |
  |---|---|
  | Surfaces | Elevation & Depth |
  | Color | Colors |
  | Typography | Typography |
  | Spacing & layout | Layout |
  | Motion | Motion |
  | Interaction | Components |
  | Copy | Voice & Content Strategy |

  Keep the spec's order: Overview, Colors, Typography, Layout, Elevation & Depth, Shapes, Motion, Voice & Content Strategy, Components, Do's and Don'ts. Easing and duration tokens live in DESIGN.md's `motion` frontmatter; when a project has none and motion gets built, propose `surface-enter` with `cubic-bezier(0.23, 1, 0.32, 1)` so both toolkits share one curve.
- **Permissions.** Picks, plan selection, and rule writes wait for the user as above. Never commit; report the changes.
