# Research: integrating Emil Kowalski's skills with Impeccable

Background for editing `SKILL.md`. Not loaded by agents. Researched 2026-11-30.

## Sources

- aiforui.dev: workflows [Build Something New](https://aiforui.dev/build-something-new.md), [Fix an Existing App](https://aiforui.dev/existing-app.md), [Build for Mobile](https://aiforui.dev/build-for-mobile.md); all 19 skill pages via [/sitemap.md](https://aiforui.dev/sitemap.md). Course lessons under `/learn` need an account and were not read.
- [github.com/emilkowalski/skills](https://github.com/emilkowalski/skills) at `cdc447a` (2026-11-29): 20 skills, including `write-swift`, which the site doesn't list.
- [Agents with Taste](https://emilkowal.ski/ui/agents-with-taste): the method behind the skills. Every taste decision has an articulable why; write it as strict rules (flowcharts, tables, "never"), not preferences.
- Impeccable 4.12.0 (`../impeccable`), and the [DESIGN.md spec](https://raw.githubusercontent.com/google-labs-code/design.md/main/docs/spec.md).

## Emil's system

`ask-emil` routes through one main flow: **explore → build → break → review → learn**.

| Stage | Skills |
|---|---|
| Explore | `prototype` (variants behind a picker, user picks, winner promoted) |
| Build | `pick-ui-library` first if a dependency fits; then `animate` (one element), `choreograph` (groups), `gestures` (finger-driven), `animate-expo` (RN), `ask-sonner` |
| Break | `break-ui` (worst-case data toggle), `mobile-native`, `animation-performance` |
| Review | `review-animations` (Before/After/Why table, then Approve or Block) |
| Learn | `learn-taste` (corrections, including silent edits, become DESIGN.md rules with their why; propose, then write on approval) |
| Upkeep | `remove-animations` → `improve-animations` (read-only plans) → `find-animation-opportunities` (read-only proposals) → `animate` → `animation-performance` |
| Reference | `emil-design-eng`, `apple-design`, `animation-vocabulary` |

Core rules shared across skills: a frequency gate (100+/day or keyboard-triggered gets no animation), a named purpose or no motion, `ease-out` for enter/exit and never `ease-in` on UI, custom curves (`cubic-bezier(0.23, 1, 0.32, 1)`), UI under 300ms (modals/drawers/sheets/toasts excepted), never `scale(0)`, transform-origin at the trigger, transitions over keyframes for interruptible UI, transform/opacity only, and reduced motion plus hover gating shipped with the animation.

User-invoked only (`disable-model-invocation`): ask-emil, learn-taste, pick-ui-library, prototype, review-animations.

## Overlap with Impeccable

| Area | Impeccable | Emil |
|---|---|---|
| Visual direction, layout, type, color, copy | owns | n/a |
| Planning UX | `shape` | n/a |
| Variants | `generate`/`live` (page-level, browser overlay) | `prototype` (component-level, picker route) |
| Motion build | `animate` (motion thesis, authored focal moment, 500–800ms allowed) | `animate`/`choreograph`/`gestures` (strict gate, <300ms UI) |
| Motion review | frame capture + reviewer (pixels) | `review-animations` (code, file:line) |
| Edge cases | `harden` (errors, i18n) | `break-ui` (data extremes) |
| Mobile | `adapt` (responsive) | `mobile-native`, `gestures` |
| Memory | `document` writes DESIGN.md from code | `learn-taste` writes rules from corrections |

Resolved conflicts (see SKILL.md):
- **Motion philosophy**: split by Impeccable's surface mode. Emil's rules bind on Operate/Read; Impeccable's latitude applies on Persuade/Experience, except for controls and overlays.
- **Easing**: both defer to existing tokens, so one `motion` token in DESIGN.md settles it.
- **DESIGN.md sections**: learn-taste's names are mapped onto the spec headings. The current spec has `## Motion` at position 7 and `motion` frontmatter tokens; Impeccable 4.12's `document` reference lists 8 sections and keeps motion in `.impeccable/design.json`.
- **`prototype` name collision**: Emil's replaced Matt Pocock's (2026-11-30). Lost: Matt's logic/state-machine HTML prototype branch. Reinstall it under another name with `npx skills add mattpocock/skills -g -s prototype --rename <name>` if needed.

## pi integration decisions

- **Context load**: each visible skill costs its description in every prompt. The design skills are hidden with `-~/.agents/skills/<name>` entries in `~/.pi/agent/settings.json` `skills`. This works only at user scope; project `.pi/settings.json` exclusions don't affect global `~/.agents/skills` (tested on pi 1.6.1). Hidden skills also lose `/skill:<name>`, so direct calls go through `/skill:ui-workflow <name> ...`.
- **Other agents** (Claude Code, Codex, …) still see every skill individually; the hiding is pi-only.
- **Automation**: `ui-workflow` is the single model-invoked entry point, and AGENTS.md points to it. It runs the pipeline automatically and stops only where the user's taste is the input: variant pick, plan selection, proposal acceptance, rule writes.
- **Compaction vs learn-taste**: compaction keeps only ~15k recent tokens, so early corrections leave the context before the wrap-up runs. The wrap-up reads `scripts/session-digest.sh` (the full on-disk JSONL from `$PI_SESSION_FILE`, about 1% of the raw size) instead of relying on context.
- **No sub-agents** in this pi setup: improve-animations' parallel audit runs sequentially, and `execute <plan>` becomes in-session implementation plus review-animations.
- **Not installed**: `ask-emil` (replaced by ui-workflow), `animate-expo`, `mobile-native`, `remove-animations`, `write-swift`. Add them with `npx skills add emilkowalski/skills -g -s <id>`, then add a hide entry and a table row in SKILL.md.

## Adding a new design skill

1. `npx skills add <repo> -g -y -s <id>`
2. Add `"-~/.agents/skills/<id>"` to `skills` in `~/.pi/agent/settings.json`.
3. Add a row to the Skills table in `SKILL.md` and, if it belongs in a track, a step.
