---
name: agy-delegate
description: Delegate self-contained jobs to Google Antigravity CLI (`agy -p`) sub-agents running a different model. Use proactively, without being asked, for translation, repo-wide read-only sweeps (find usages, dead code, audits), web research on docs or versions, and a cross-model second review of large changes or whenever you review code. Also use when the user asks to offload, delegate or parallelize work to Antigravity, agy or Gemini.
---

# Delegating to agy

`agy -p` runs one prompt non-interactively in the current directory and prints the result. Treat a job like a contractor briefed by email: it knows only the prompt and the directory, and its work is unverified until you check it.

If `agy` is not on `PATH` (e.g. Linux dev containers), skip delegation and do the work yourself.

## When to delegate

Proactively, without asking:

- **Translation** of docs, comments, UI strings. Use a Gemini model (`--model gemini-4-carbon-low`); it does plain translation well.
- **Read-only sweeps** across the repo: find all usages, dead code, config drift, security or dependency audits.
- **Web research**: official docs, release dates, API changes. Ask for source URLs.
- **Second review** from a different model: before opening a PR with a large change (roughly 300+ changed lines or many files), and whenever you are asked to review code. Merge its findings into your own review after checking each one.

Don't delegate:

- Quick tasks you can do faster yourself.
- Anything needing this conversation's context, a judgment call from the user, or secrets.
- Private or confidential code, unless the user has already allowed it for that repo. Google may use what a job sends and reads to train models, and human reviewers may see it. Check visibility (e.g. `gh repo view --json visibility`) and ask first.
- Shell work (tests, builds, installs). agy can't run shell commands in the modes below; run them yourself.
- Deploys, migrations or other irreversible actions.

## Invocation

```bash
agy -p "<prompt>" --mode plan --output-format json --print-timeout 10m </dev/null
```

- `--mode plan`: read files and search the web, no edits. Use for reviews, sweeps, research.
- `--mode accept-edits`: may also create and edit files. Use for translation into files and scoped fixes.
- **Never pass `--dangerously-skip-permissions`.** `--sandbox` does not stop writes outside the workspace or network access, so that flag would give the job unrestricted shell. Without it, shell commands are denied immediately (the job doesn't hang).
- Always close stdin with `</dev/null`; with an open stdin pipe agy can block forever with no output.
- `--print-timeout` defaults to 5m; raise it for big jobs. Output is buffered until the end, so a silent run is normal.
- `--output-format json` returns `{"status": "SUCCESS", "response": ...}`; check `status`.
- Run jobs longer than a minute in the background and keep working. Prefer 2-4 narrow parallel jobs (e.g. correctness / security / docs drift) over one big one.

If the first job of a session prints a sign-in URL or a credentials error, stop and ask the user to run `agy` once in their own terminal to sign in.

## Writing the prompt

1. The task, concrete and bounded ("review the changes in src/auth.py", not "look at the code"). The job can't run `git`, so for a diff review save `git diff` to a file and name that file in the prompt.
2. Where to look: paths, entry points, and rule files. agy loads the workspace `AGENTS.md`/`GEMINI.md` itself but not `CLAUDE.md`, so name `CLAUDE.md` in the prompt if the project has one.
3. Constraints: "do not modify any files" for read-only jobs; "only touch files under src/i18n/" for scoped edits.
4. Output contract: exactly what to print at the end (e.g. "a list of findings as `file:line — problem — suggested fix`").

## Working-tree conflicts

Read-only jobs can run alongside your own edits. A job in `accept-edits` mode must not edit the same working tree you are editing at the same time: run it while you make no edits, or run it from inside a `git worktree` (agy works in the current directory). Commit or stash first so its changes show up cleanly in `git diff`.

## Verifying results

- Read-only jobs: the working tree should hold no changes besides your own. Check each finding against the code before passing it on; sub-agents produce plausible but wrong findings too.
- Edit jobs: read `git diff`, then run the project's tests/build yourself.
- Tell the user what was delegated, what you verified, and what you corrected.

`agy --continue -p "<follow-up>"` (with the same `--mode` and `</dev/null`) resumes the most recent job; with several jobs in flight that is ambiguous, so brief a fresh job instead.
