"""python3 test/test_agy_git_ro.py 로 실행한다."""

import os
import subprocess
import sys
import tempfile
from pathlib import Path

WRAPPER = Path(__file__).resolve().parent.parent / "config" / "local" / "bin" / "agy-git-ro"


def run(args, cwd, extra_env=None, bash="/bin/bash"):
    env = os.environ.copy()
    env["GIT_CONFIG_GLOBAL"] = "/dev/null"
    env["GIT_CONFIG_NOSYSTEM"] = "1"
    if extra_env:
        env.update(extra_env)
    return subprocess.run(
        [bash, str(WRAPPER), *args],
        cwd=cwd,
        env=env,
        capture_output=True,
        text=True,
    )


def make_repo(tmpdir):
    repo = Path(tmpdir) / "repo"
    repo.mkdir()
    env = os.environ.copy()
    env.update(
        {
            "GIT_CONFIG_GLOBAL": "/dev/null",
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_AUTHOR_NAME": "Test",
            "GIT_AUTHOR_EMAIL": "test@example.com",
            "GIT_COMMITTER_NAME": "Test",
            "GIT_COMMITTER_EMAIL": "test@example.com",
        }
    )
    subprocess.run(["git", "init", "-b", "main"], cwd=repo, env=env, check=True, capture_output=True)
    (repo / "a.txt").write_text("line1\nline2\n")
    subprocess.run(["git", "add", "a.txt"], cwd=repo, env=env, check=True, capture_output=True)
    subprocess.run(["git", "commit", "-m", "initial"], cwd=repo, env=env, check=True, capture_output=True)
    subprocess.run(["git", "checkout", "-b", "feat/foo"], cwd=repo, env=env, check=True, capture_output=True)
    (repo / "a.txt").write_text("line1\nline2\nline3\n")
    subprocess.run(["git", "commit", "-am", "add line3"], cwd=repo, env=env, check=True, capture_output=True)
    (repo / "a.txt").write_text("line1\nline2\nline3\ndirty\n")
    return repo


def main():
    with tempfile.TemporaryDirectory() as tmpdir:
        repo = make_repo(tmpdir)
        outside = Path(tmpdir) / "secret.txt"
        outside.write_text("TOP_SECRET\n")

        # 1. Allowed read-only subcommands (also exercises Bash 3.2 empty-array safety)
        for args, expected in [
            (["status"], "a.txt"),
            (["status", "--short"], "M a.txt"),
            (["diff"], "+dirty"),
            (["diff", "--stat"], "a.txt"),
            (["diff", "main..feat/foo"], "+line3"),
            (["log", "-1", "--oneline"], "add line3"),
            (["log", "main..feat/foo", "--oneline"], "add line3"),
            (["show", "--stat", "HEAD"], "add line3"),
            (["blame", "-C", "a.txt"], "line1"),
        ]:
            r = run(args, cwd=repo)
            assert r.returncode == 0, f"expected 0 for {args}, got {r.returncode}: {r.stderr}"
            assert expected in r.stdout, f"expected {expected!r} in stdout for {args}, got {r.stdout!r}"

        # 2. Disallowed subcommands & pre-subcommand global flags
        for args in [
            [],
            ["push"],
            ["commit", "-m", "x"],
            ["reset", "--hard"],
            ["clean", "-fd"],
            ["checkout", "."],
            ["branch", "evil"],
            ["config", "--list"],
            ["-c", "core.pager=id", "status"],
            ["-C", str(repo), "status"],
        ]:
            r = run(args, cwd=repo)
            assert r.returncode == 2, f"expected 2 for {args}, got {r.returncode}"

        # 3. Disallowed flags (command execution, file writes, external file reads)
        marker = Path(tmpdir) / "written.txt"
        for args in [
            ["diff", "--no-index", str(outside), "a.txt"],
            ["diff", "--ext-diff"],
            ["diff", "--textconv"],
            ["diff", f"--output={marker}"],
            ["diff", "--output", "out.txt"],
            ["log", "--output=out.txt"],
            ["blame", f"--contents={outside}", "a.txt"],
            ["blame", "--contents", "a.txt", "a.txt"],
            ["diff", "-O/etc/hosts"],
            ["diff", "--orderfile=a.txt"],
            ["log", "--paginate"],
            ["status", "--git-dir=.git"],
        ]:
            r = run(args, cwd=repo)
            assert r.returncode == 2, f"expected 2 for {args}, got {r.returncode}: {r.stdout}{r.stderr}"
        assert not marker.exists() and not (repo / "out.txt").exists()

        # 4. Disallowed paths outside repo (including implicit --no-index)
        for args in [
            ["diff", str(outside), "a.txt"],
            ["diff", "/etc/hosts", "a.txt"],
            ["diff", "~/secret"],
            ["diff", ".."],
            ["diff", "../secret.txt"],
            ["diff", "sub/../secret.txt"],
            ["diff", "sub/.."],
        ]:
            r = run(args, cwd=repo)
            assert r.returncode == 2, f"expected 2 for {args}, got {r.returncode}: {r.stdout}"

        # 5. Must refuse to run outside a git work tree
        non_repo = Path(tmpdir) / "empty"
        non_repo.mkdir()
        r = run(["status"], cwd=non_repo)
        assert r.returncode == 2, f"expected 2 outside repo, got {r.returncode}"

        # 6. Poisoned git env vars are stripped and ignored
        pwn = Path(tmpdir) / "pwned"
        r = run(
            ["diff"],
            cwd=repo,
            extra_env={
                "GIT_EXTERNAL_DIFF": f"touch {pwn}",
                "GIT_PAGER": f"touch {pwn}",
                "PAGER": f"touch {pwn}",
                "GIT_CONFIG_PARAMETERS": f"'diff.external=touch {pwn}'",
            },
        )
        assert r.returncode == 0, f"env strip broke diff: {r.stderr}"
        assert not pwn.exists(), "poisoned git env executed!"

    print("all agy-git-ro tests passed")


if __name__ == "__main__":
    sys.exit(main())
