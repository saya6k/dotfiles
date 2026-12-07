---
name: github-workflow
description: GitHub branch, fork sync, Pull Request, Markdown formatting, and private Gist HTML publishing workflow using `gh` CLI (`@saya6k`). Use whenever starting feature work on a GitHub repository or fork, creating or updating a PR, formatting GitHub Markdown bodies/comments, preserving PR templates, or publishing standalone HTML files via `gisthost.github.io`.
---

# GitHub PR & Gist Publishing Workflow

Always use the `gh` CLI for GitHub operations (`@saya6k`). Follow these procedures so branch state, PR templates, Markdown rendering, and Gist previews work cleanly on the first try.

## 1. Starting Work & Syncing Forks

Before creating a branch or editing code:

1. Check out the repository's default branch (`main` unless `gh repo view --json defaultBranchRef` says otherwise) and run `git pull` (`pull.ff = only` is enabled globally, so unexpected divergence fails cleanly instead of creating a merge commit).
2. Check whether the repository is a fork:
   ```bash
   gh repo view --json isFork,parent,defaultBranchRef
   ```
   If `isFork` is `true`, bring the fork's default branch up to date with `upstream` before branching (`gh repo sync` or `git fetch upstream && git merge --ff-only upstream/<default> && git push origin <default>`) so PR diffs never carry stale upstream commits.

## 2. Pre-PR Hygiene

1. **Surgical diff check**: run `git status` and `git diff <base>...HEAD` to confirm zero stray temp files, unrelated edits, or leftover debug statements.
2. **Commit conventions**: inspect `git log -n 10 --oneline` and match the repo's convention (Conventional Commits such as `feat: ...`, `fix: ...`, `refactor: ...`, one logical change per commit).
3. **Local verification**: run the project's tests, linters, or build checks before pushing.
4. **Cross-model second review**: for substantive changes (~250+ changed lines or multi-file refactors), run an independent second-pass review via `agy-delegate` before opening the PR.

## 3. Opening or Updating a Pull Request

### A. Preserve the PR template verbatim

Search for a PR template before writing any PR body (`.github/pull_request_template.md`, `.github/PULL_REQUEST_TEMPLATE.md`, `.github/PULL_REQUEST_TEMPLATE/*.md`, `docs/pull_request_template.md`, or `PULL_REQUEST_TEMPLATE.md`, case-insensitive).

- **Do not delete anything from the template**: keep every section heading, HTML comment, prompt line, and **every unchecked `- [ ]` checkbox** (including unselected choices in a list of PR types).
- Mark `[x]` only on the checkboxes that apply and fill in the required fields.

### B. Never hard-wrap GitHub Markdown paragraphs

GitHub Flavored Markdown renders a single `\n` inside a paragraph as a visible `<br>` line break in PR descriptions, issue bodies, and comments (diverging from standard CommonMark).

- Write every prose paragraph on **one single line**—never hard-wrap text to 72/80/100 columns.
- Insert a newline only where you genuinely want a line break, list item, code fence, or blank-line paragraph break.

### C. Pass bodies via `--body-file`

Avoid inline `--body "..."` strings where shell expansion corrupts `` `code` `` and `$vars`. Write the body with a single-quoted heredoc to a temp file outside the repo and pass `--body-file`:

```bash
body_file=$(mktemp)
cat <<'EOF' > "$body_file"
<PR body following the intact template and single-line paragraphs>
EOF
gh pr create --title "<type>: <concise summary>" --body-file "$body_file"
rm -f "$body_file"
```

## 4. Open-PR Push & CI Rules

- **No force-push on open PRs**: never `git push --force` or `--force-with-lease` while a PR is open, **except** right after rebasing to resolve merge conflicts (use `--force-with-lease` in that case). For normal review follow-ups, push regular commits.
- **Event-driven CI only**: once a PR is opened or updated, rely solely on GitHub events to learn whether CI passes.
  - Do **not** set up polling timers, `sleep` loops, or scheduled cron checks for CI status.
  - Do **not** automatically reply to or act on PR review comments unless the user explicitly asks.

## 5. Publishing HTML Files via GitHub Gist (`gisthost.github.io`)

When asked to publish, share, or preview an HTML file (architecture diagrams, benchmark reports, dashboards, standalone pages):

1. Ensure the HTML is **self-contained** (inline CSS/JS/SVG/data or public HTTPS CDN links; local filesystem paths outside the gist will fail to load in the browser).
2. Upload as a **private (secret) GitHub Gist** (`gh gist create` creates a secret gist by default—do **not** pass `--public` unless the user asks for a public gist):
   ```bash
   gist_url=$(gh gist create architecture.html)
   gist_id=${gist_url##*/}
   ```
3. Report the live viewable URL:
   - Single-file HTML gist: `https://gisthost.github.io/?<GIST_ID>`
   - Multi-file gist (or specific HTML entry point): `https://gisthost.github.io/?<GIST_ID>/<filename>.html`
