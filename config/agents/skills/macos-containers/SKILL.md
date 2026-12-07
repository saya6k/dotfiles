---
name: macos-containers
description: Run, build, and troubleshoot Docker containers, `docker compose` stacks, Apple's `container` CLI, and the `linux-test` Alpine VM on this Apple M1 Mac via `socktainer`. Use on macOS whenever running `docker`, `docker build`, `docker compose`, `container`, or Linux-only VM tests, or when diagnosing container build hangs, outbound network timeouts, or multi-service `127.0.0.1` networking failures.
---

# macOS Containers (`socktainer`) & `linux-test` VM Runbook

## 1. Check OS First

Run `uname -s` (or check `$OSTYPE`) if uncertain:

- **Linux (VS Code dev containers, GitHub Codespaces, CI)**: a real Linux Docker Engine is available directly. Use `docker` / `docker compose` as usual and ignore the macOS constraints below.
- **macOS (`Darwin`, Apple M1)**: this Mac has **no nested virtualization** (requires M3+) and **no Docker Desktop**. `docker` and `docker compose` connect via `DOCKER_HOST=unix:///opt/homebrew/var/run/socktainer/.socktainer/container.sock` (set in `~/.zshrc-local`) to **[socktainer](https://socktainer.github.io)**, a Docker Engine API (v1.51) layer on top of Apple's `container` CLI where **each container runs in its own lightweight Linux VM**.

## 2. `docker` / `socktainer` Compatibility & Fast Troubleshooting

`run`, `exec`, `logs`, `ps`, `build`, volumes, `--restart`, `--privileged`, and `docker compose` (service-name DNS, healthchecks, port forwarding) work through `socktainer`. When something fails or hangs, match the symptom below before guessing:

| Symptom | Root Cause | Fix |
| :--- | :--- | :--- |
| `Cannot connect to the Docker daemon` at `container.sock` | `socktainer` service or Apple `container` system stopped | Run `brew services start socktainer` and check `container system status` (`container system start` if stopped). |
| `docker build` or package installs (`apt`, `apk`, `uv`, `npm`, `cargo`) time out inside containers while DNS still resolves | **NordVPN is connected** on macOS, blocking outbound traffic from Apple `container` VMs | Do not debug DNS or `--network`. Verify with `docker run --rm alpine wget -qO- --timeout=3 https://example.com >/dev/null` and ask the user to disconnect NordVPN. |
| `docker build` hangs with `no host or :authority header present` | `socktainer` 1.6.1 (`container` 1.6.1 client) only works with `container-builder-shim` `<= 0.13.2`, not `0.13.3+` | Ensure `~/.config/container/config.toml` pins `[build] image` to `0.13.2`, then run `container system stop && container system start && container builder delete --force` (drop the pin once `socktainer` builds against `container >= 1.7.1`). |
| `501 Not Implemented` or unsupported Docker API flag | Partial Engine API coverage in `socktainer` | Fall back directly to Apple's `container` CLI (or `container-compose`). |

## 3. Container Networking Caveats (No Shared `127.0.0.1`)

Because every container gets its own micro-VM and IP address:

- There is **no `docker0` bridge**.
- **`--network host` is accepted without error, but containers still get isolated VM IPs**—they **cannot** reach macOS `127.0.0.1` or another container's `127.0.0.1`.
- `--network none` still leaves an `eth0` interface present inside the container VM.

**How to run multi-process tests:**
- If services accept hostnames/URLs, orchestrate them with `docker compose` and address peers by **service-name DNS**.
- If a test hardcodes `127.0.0.1` across multiple processes (shared loopback), either start all processes inside **one** container, or run them directly inside the `linux-test` VM below.

## 4. `linux-test` Alpine VM Runbook

Use the persistent `linux-test` machine (Alpine 3.22) **only** when a full Linux VM is needed rather than a container.

### Mandatory Invariants

1. **Never install Docker inside `linux-test`.** It is intentionally Docker-free (M1 cannot do nested virtualization).
2. **Alpine only for `container machine` instances:** `ubuntu:24.04` fails to boot as a machine (`init` exit 127).
3. **Run strictly ONE `machine run` session at a time:** two concurrent `container machine run -n linux-test` processes corrupt each other's output streams (masquerading as broken shell quoting) and can kill the running peer with `SIGTERM` (exit 143).
   - While a long command runs in the background, read its local output log file on macOS—**never** launch a second `machine run` to inspect progress.
   - Chain multi-step work into a single invocation via a script file.
4. **Write compound commands to a script under your Mac `$HOME` (never `sh -c "a && b"`, never Mac `/tmp`):**
   - `container machine run -- sh -c "a && b"` mangles quoting.
   - The Mac home directory (`/Users/...`) is mounted inside `linux-test` at its **real macOS path**, while `$HOME` inside the VM resolves to `/root`. macOS `/tmp` is **not** mounted inside the VM, so scripts placed in `/tmp` on macOS will not exist inside `linux-test`.
   - Pattern:
     ```bash
     mkdir -p "$HOME/.cache/linux-test"
     script=$(mktemp "$HOME/.cache/linux-test/run.XXXXXX.sh")
     cat <<EOF > "$script"
     #!/bin/sh
     set -eu
     cd "$PWD"
     # compound Linux commands here
     EOF
     chmod +x "$script"
     container machine run --root -n linux-test -- "$script"
     rm -f "$script"
     ```
5. **Reclaim freed disk space:** deleting large files inside `linux-test` only returns blocks to macOS after trimming:
   ```bash
   container machine run --root -n linux-test -- fstrim -v /
   ```
