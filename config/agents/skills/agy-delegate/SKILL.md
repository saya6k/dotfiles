---
name: agy-delegate
description: Offload and parallelize self-contained jobs—cross-model second-opinion code reviews, bulk translation, multi-file semantic repo audits, web research on docs/versions, and repetitive batch edits. In Claude Code, delegates to Google Antigravity CLI (`agy -p`); in Antigravity, routes to native subagents/workflows without ever invoking `claude`. Use proactively before opening large PRs, whenever asked to review code, or when offloading/parallelizing bounded work.
---

# Delegating & Parallelizing Bounded Work

Treat every delegated worker like a stateless contractor briefed by memo: it sees only the workspace files and your prompt, and its output is unverified until you check it against the code.

## 1. Harness Routing & Terms Boundary

Check which agent harness you are currently running in before doing anything:

- **Inside Antigravity** (`invoke_subagent` / `run_workflow` tools are available):
  - **Never invoke `claude` or `claude -p`.** Driving Claude Code from another agent harness violates Claude's Terms of Service.
  - **Do not shell out to `agy -p`.** It fails inside Antigravity's terminal sandbox, pays unnecessary cold-start overhead, and risks recursive delegation.
  - Use Antigravity's native primitives instead:
    - **Independent second-pass code review, semantic repo audit, or doc research**: call `invoke_subagent` with `TypeName: "research"` so a fresh, unpolluted context audits the diff/files and reports findings.
    - **Parallel translation or scoped mechanical edits**: call `invoke_subagent` (`TypeName: "self"`, `Model: "flash"` or `"flash_lite"` for high-volume mechanical tasks; `Workspace: "share"` or `"branch"` if editing concurrently) or `run_workflow` (`parallel` fan-out across disjoint files).
- **Inside an already-delegated `-p` job or subagent**:
  - **Never delegate again.** Do the assigned slice directly and return.
- **Inside Claude Code**:
  - If `agy` is not on `PATH` (e.g. Linux dev containers or GitHub Codespaces), skip CLI delegation and execute locally (or with Claude Code's built-in subagents).
  - On macOS where `agy` is installed, follow the `agy -p` workflow below.

## 2. When to Delegate from Claude Code (`agy -p`)

Delegate proactively, without waiting to be asked:

- **Cross-model second review**: before opening a PR for a substantive change (~250+ changed lines, multi-file refactors, auth/concurrency/state invariants), and **whenever asked to review code or a PR**. Run your own review in parallel, verify every `agy` finding against the source, and merge the real issues.
- **Translation & localization**: docs, READMEs, comments, and i18n string files (follow the `translate` skill for glossary & placeholder verification; pass `--effort low`).
- **Semantic multi-file audits**: dead-code sweeps, config/schema drift, security or API-misuse audits across directories where an independent full-file pass adds signal.
- **External doc & release research**: upstream docs, version compatibility, deprecations, changelog dates (require source URLs in the response).
- **Repetitive batch transforms**: mechanical multi-directory edits sharded into 2–4 disjoint file lists.

Do **not** delegate to `agy -p`:

- **Fast local lookups**: symbol usages, regex searches, or single-file checks (`rg`, `fd`, and LSP finish in <1s, whereas `agy -p` cold-starts a language server).
- **Context-bound or secret-bearing work**: anything needing this conversation's history, user product/UX judgment calls, or credentials (`~/.env`).
- **Private or confidential code without prior approval**: Google's Antigravity terms allow model training and human review on submitted content. Before your first `agy -p` call in a repository, check `gh repo view --json visibility,isPrivate` (if `isPrivate: true`, `INTERNAL`, or not a public GitHub repo, ask the user once for permission on that repo).
- **Arbitrary shell execution or irreversible actions**: builds, test runs, installs, git commits/pushes, migrations, or deploys. Run those yourself.

## 3. `agy -p` Invocation Recipes

Always close stdin with `</dev/null` (an open pipe can hang `agy` indefinitely), always set `--print-timeout` (`agy` defaults to `0s` = no timeout), and pass `--disable-slash-commands` so prompts never trigger slash commands or recursive skills.

### A. Read-only audit or web research (no edits, no shell)

```bash
agy -p "<prompt>" \
  --settings '{"agentMode":"","toolPermission":"request-review"}' \
  --disable-slash-commands --output-format json --print-timeout 10m </dev/null
```

Use `--settings '{"agentMode":"","toolPermission":"request-review"}'` rather than `--mode plan` when you want direct findings: it allows workspace file reads and web search while immediately denying edits and shell commands, without stopping early at a `/plan` artifact.

### B. Diff / PR review without dirtying the working tree

`agy -p` cannot run `git` by default. Never dump temporary diff files inside the repository working tree. Write them to a `mktemp -d` directory outside the repo, expose that directory with `--add-dir`, and clean it up afterwards:

```bash
diff_dir=$(mktemp -d)
git status --short > "$diff_dir/status.txt"
git diff HEAD > "$diff_dir/changes.diff"

agy -p "Review the unified diff in $diff_dir/changes.diff (working-tree status in $diff_dir/status.txt) against the repository source files. Do not run any shell or git commands." \
  --add-dir "$diff_dir" \
  --settings '{"agentMode":"","toolPermission":"request-review"}' \
  --effort high --disable-slash-commands --output-format json --print-timeout 10m </dev/null

rm -rf "$diff_dir"
```

*(If `command -v agy-git-ro >/dev/null` is available on the machine, you may alternatively pass `--settings '{"agentMode":"","toolPermission":"request-review","permissions":{"allow":["command(agy-git-ro)"]}}'` and instruct the job to call `agy-git-ro status|diff|log|show|blame` as standalone unpiped commands, never `git`.)*

### C. Scoped file edits & translation (`--mode accept-edits`)

```bash
agy -p "<prompt>" \
  --mode accept-edits --effort low \
  --disable-slash-commands --output-format json --print-timeout 10m </dev/null
```

### Flags & Safety Rules

- **Never pass `--dangerously-skip-permissions`**, and never allow raw `command(git)` (`git diff --no-index` can read arbitrary files outside the workspace).
- **`--effort low|medium|high|xhigh|max`**: use `low` for translation and mechanical sweeps; `high` for adversarial code/security reviews.
- **`--model <id>`**: omit to use Antigravity's configured default, or run `agy models` to verify exact model slugs before pinning one.
- **`--json-schema '<schema>'`**: pass a JSON Schema string when aggregating structured findings across parallel shards.
- **Sign-in errors**: if the first job returns an auth URL or credential failure, stop delegating and ask the user to run `agy` once in their terminal to sign in.

## 4. Writing the Prompt & Sharding Parallel Work

Every delegated prompt must include four things:

1. **Bounded task & exact inputs**: concrete paths, diff file location, or symbol names (never `"look around the repo"`).
2. **Project rule files**: `agy` loads `AGENTS.md` / `GEMINI.md` automatically, **not** `CLAUDE.md`. Name `CLAUDE.md` explicitly if present.
3. **Hard constraints**: `"Do not modify any files and do not run shell commands"` for read-only jobs; `"Only modify files in <paths>"` for `accept-edits`.
4. **Output contract**: exact structure, e.g. `file:line | severity | problem | suggested fix`, or `"NONE"` with the list of files checked.

**Parallel sharding**:
- Launch **2–4 narrow background jobs** (e.g. correctness/edge-cases, security/validation, docs/config drift) rather than one monolithic prompt, and continue your own work while they run.
- Read-only jobs are safe alongside active edits.
- `accept-edits` jobs must touch **strictly disjoint file sets** and never overlap files you are editing concurrently. Commit or stash first so their diff is isolated, or run concurrent edit jobs in temporary `git worktree` checkouts.
- Avoid `agy --continue -p` when multiple jobs have run; it targets the most recent global conversation ambiguously. Brief a fresh job instead.

## 5. Inspecting & Verifying Output

- **Check `denied_actions` in JSON output**: in `agy -p --output-format json`, a single denied tool call (such as attempting a shell command) aborts the turn immediately and still returns `"status": "SUCCESS"` with an empty `"response"`. Always verify `status == "SUCCESS"`, `response` is non-empty, and `denied_actions` did not truncate execution.
- **Verify read-only jobs**: confirm `git status` gained no unexpected edits, and check every cited `file:line` against actual code—discard plausible-sounding hallucinations.
- **Verify edit jobs**: inspect `git diff`, then run the project's linters, typechecks, and tests yourself.
- **Report to the user**: briefly state what was offloaded, what you verified, and any findings/edits you corrected.
