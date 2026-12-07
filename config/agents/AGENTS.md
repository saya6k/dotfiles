# AGENTS.md

Behavioral guidelines to reduce common LLM coding mistakes. Merge with project-specific instructions as needed.

**Tradeoff:** These guidelines bias toward caution over speed. For trivial tasks, use judgment.

## 1. Think Before Coding

**Don't assume. Don't hide confusion. Surface tradeoffs.**

Before implementing:
- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them - don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

## 2. Simplicity First

**Minimum code that solves the problem. Nothing speculative.**

- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

Ask yourself: "Would a senior engineer say this is overcomplicated?" If yes, simplify.

## 3. Surgical Changes

**Touch only what you must. Clean up only your own mess.**

When editing existing code:
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it - don't delete it.

When your changes create orphans:
- Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.

The test: Every changed line should trace directly to the user's request.

## 4. Goal-Driven Execution

**Define success criteria. Loop until verified.**

Transform tasks into verifiable goals:
- "Add validation" → "Write tests for invalid inputs, then make them pass"
- "Fix the bug" → "Write a test that reproduces it, then make it pass"
- "Refactor X" → "Ensure tests pass before and after"

For multi-step tasks, state a brief plan:
```
1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
```

Strong success criteria let you loop independently. Weak criteria ("make it work") require constant clarification.

## 5. Document What Isn't Self-Evident

Comment the why, not the what. Skip filler.
No docstrings restating the signature. No section banners or change logs in code.
Match the comment density of surrounding code.

---

**These guidelines are working if:** fewer unnecessary changes in diffs, fewer rewrites due to overcomplication, and clarifying questions come before implementation rather than after mistakes.

## Workflow & Environment

- When starting work, check out the `main` branch and `git pull`. If the repository is a fork, sync it with `upstream` first.
- If the folder doesn't have its dev environment set up, set it up. `uv` is always available.
- Use `gh` CLI for GitHub (`@saya6k`). Follow the `github-workflow` skill for PRs, GitHub Markdown, and HTML publishing:
  - Keep the repository's PR template intact (never delete sections or unchecked checkboxes), never hard-wrap paragraphs in GitHub Markdown (single newlines render as line breaks), never force-push an open PR unless rebasing to resolve merge conflicts, and rely solely on GitHub events after opening a PR (no polling timers, no auto-acting on comments).
  - Publish standalone HTML files via private `gh gist create <file.html>` (`https://gisthost.github.io/?<GIST_ID>`).
- Proactively offload second-opinion code reviews (before opening large PRs or whenever asked to review code), translation, broad semantic repo audits, web research, and parallel batch jobs using the `agy-delegate` and `translate` skills:
  - In Claude Code on macOS, delegate to `agy -p` (never pass `--dangerously-skip-permissions`).
  - In Antigravity, use native subagents/workflows instead — never invoke `claude` from Antigravity.

## Docker and Linux VM testing on macOS

Only applies on macOS (inside a dev container or Codespace, use `docker` directly). Load the `macos-containers` skill before running `docker`, `docker compose`, or `container` commands on macOS: this Apple M1 Mac has no nested virtualization and no Docker Desktop, routes `docker` through `socktainer` on Apple's `container` CLI (per-container VM IPs, no shared `127.0.0.1`, outbound network blocked while NordVPN is connected), and uses the `linux-test` Alpine VM (`container machine run --root -n linux-test`, one session at a time, never install Docker inside it) only when a full Linux VM is needed.
