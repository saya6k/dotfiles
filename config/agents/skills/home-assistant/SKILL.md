---
name: home-assistant
description: Manage a Home Assistant instance with the `hab` CLI (Home Assistant Builder): entities, devices, areas, automations, scripts, scenes, helpers, dashboards, integrations, backups, ESPHome, and system health. Use whenever the user asks to inspect, create, change, or troubleshoot anything in Home Assistant, instead of calling the REST/WebSocket API directly or editing YAML on the host.
---

# Home Assistant via `hab`

`hab` is installed to `~/.local/bin/hab` by `install.sh` and is built for agents. Its built-in guides and schemas are the source of truth; read them instead of guessing flags or payloads.

## 1. Check the Session

- Run `hab auth status --json`. If it is not authenticated, do not ask for a token in chat: ask the user to run `! hab auth login` themselves (OAuth in the browser).
- Several instances are separate contexts (`hab auth context list`). Confirm which one to target before changing anything when more than one exists.
- If the command is missing, `install.sh` has not been run on this machine.

## 2. Learn Before Acting

1. `hab guide` (index), then the topic guide for the task: `hab guide list` shows topics such as `discovery`, `registry`, `automation`, `dashboard`, `helpers`, `esphome`, `operations`.
2. `hab capability probe --json` when a workflow may not be supported by this instance.
3. `hab schema <command> --json` for the exact arguments and output of a command you are about to run.

## 3. Discover, Then Mutate

- Always pass `--json` and read the envelope (`success`, `error`, `warnings`, `partial_result`); never parse text output.
- Find targets with `hab overview`, `hab entity search <query>`, `hab search`, and `hab id list <resource>`. Use IDs exactly as returned; never guess them.
- For any change, run it with `--plan` first, show the user what will change, then run it for real. Apply one change at a time.
- After a change, run the envelope's `verification_commands` (or `get` the resource) to confirm it took effect.

## 4. Ask First

Confirm with the user before anything hard to undo or that affects the running home: deleting resources, restarting Home Assistant or the host, restoring backups, changing network settings, flashing or uploading ESPHome firmware, and calling actions that operate physical devices (locks, covers, alarms, heating).
