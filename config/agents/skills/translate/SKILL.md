---
name: translate
description: Translate, localize, or sync technical documentation, READMEs, code comments, docstrings, and UI/i18n resource files (JSON, YAML, PO/gettext, `.strings`, `.xcstrings`, ARB, Markdown, MDX). Use whenever the user asks to translate docs, comments, error messages, or UI strings, fill missing locale keys, or update drifted translations across Korean, English, and other languages.
---

# Technical & Localization Translation Workflow

Produce natural, idiomatic translations that preserve every machine-parsed token, formatting rule, and domain term across files.

## 1. Establish Glossary & Register First

Before translating anything:

1. **Inspect existing locale/doc files** in the repository (`README*.md`, `docs/`, `locales/`, `i18n/`, neighboring comments) to match established terminology and register:
   - **Korean prose/docs**: match existing register (`합니다체` for formal technical docs vs `해요체` for friendly guides; concise noun phrases or imperative forms for UI buttons/menus; concise plain style for inline code comments).
   - **Keep standard developer terms untranslated** when Korean transliteration hurts clarity (API names, CLI flags, package names, protocol keywords) while translating conceptual prose naturally instead of stiff word-for-word calques.
2. **Freeze a 5–15 term mini-glossary** whenever translating 2+ files or sharding across workers, and paste that exact glossary table into every worker prompt so parallel shards never translate the same term three different ways.

## 2. Token & Structure Invariants (Never Corrupt)

Treat these elements as immutable syntax—copy them byte-for-byte:

- **Interpolation & format placeholders**: `{name}`, `{0}`, `{{count}}`, `${var}`, `%s`, `%d`, `%1$s`, `%1$@`, `$t(key)`.
- **ICU MessageFormat**: in `{count, plural, one {# item} other {# items}}` or `select`, never translate ICU syntax keywords (`plural`, `select`, `selectordinal`, `zero`, `one`, `two`, `few`, `many`, `other`) or variable names—translate only the human-visible message text inside `{...}` (note: Korean uses `other` only for `plural`, keep required `other` branch valid).
- **Structured file keys & metadata**: never rename or reorder JSON/YAML/TOML keys, `.strings` / `.xcstrings` keys, `msgid` in `.po` files, or YAML frontmatter keys (`name`, `id`, `slug`, `sidebar_position`, `date`; translate only human-facing values like `title` / `description` when appropriate).
- **Code & markup**: fenced code blocks (except human comments inside examples when explicitly translating examples), inline `` `code` `` identifiers, file paths, URLs, HTML/JSX tags and attribute names (translate only human-facing attributes such as `alt`, `aria-label`, `title`, `placeholder`).
- **Markdown & GitHub conventions**:
  - Keep GitHub alert tags intact (`> [!NOTE]`, `> [!TIP]`, `> [!IMPORTANT]`, `> [!WARNING]`, `> [!CAUTION]`).
  - Keep heading levels, list nesting, and table column counts identical. Update intra-document `#heading-anchor` links only when the target heading in that same file was translated, matching the renderer's slug rules.
  - **No hard line-wrapping for GitHub Markdown**: GitHub renders single newlines inside paragraphs as visible `<br>` line breaks. Keep each paragraph on a single flowing line in `README.md`, PR/issue templates, and GitHub docs.

## 3. Parallel Offloading for Multi-File / Bulk Translation

- **Small jobs** (snippets, <100 lines, or a handful of missing keys): translate directly inline.
- **Bulk jobs** (multiple doc files, large Markdown guides, or 100+ i18n keys): shard into **2–4 disjoint file batches** and offload via `agy-delegate`:
  - **In Claude Code**: check the repo privacy gate from `agy-delegate` first; run 2–4 background `agy -p` workers with `--mode accept-edits --effort low --disable-slash-commands --output-format json --print-timeout 10m </dev/null`. Pass each worker its disjoint file list, the shared glossary, and the token preservation rules above.
  - **In Antigravity**: **never invoke `claude`**; spawn parallel `invoke_subagent` workers (`TypeName: "self"`, `Model: "flash"`, disjoint file targets or `Workspace: "share"`) or `run_workflow` (`parallel`), passing the shared glossary and preservation rules.

## 4. Deterministic Post-Translation Verification

Never trust raw LLM translation output without programmatic checks:

1. **Scope check**: run `git status --short` to ensure no out-of-scope files were modified.
2. **Structured i18n files (JSON / YAML / PO / XML / `.xcstrings`)**: run a one-shot `python3` or `jq` validation verifying:
   - Every target file parses cleanly with zero syntax errors.
   - Key sets match the source locale (no dropped, duplicated, or accidentally translated keys).
   - **Placeholder multiset parity**: regex-extract placeholders (`\{[^{}]+\}`, `\{\{[^{}]+\}\}`, `%[0-9$]*[sd@f]`) from each source string and translated string and assert they match identically.
3. **Markdown files**: verify fenced code block delimiters (` ``` `) have even/matching counts, alert markers (`[!NOTE]`, etc.) were not translated, and relative links still point to valid targets.
4. **Source code comments / UI literals**: run the project's build, typecheck, or test suite to catch broken string escapes or comment delimiters.
