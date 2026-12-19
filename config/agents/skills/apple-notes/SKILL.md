---
name: apple-notes
description: "Manage Apple Notes via memo CLI: create, search, edit, move, and export notes on macOS."
---

# Apple Notes

Use `memo` to manage Apple Notes directly from the terminal. Notes sync across all Apple devices via iCloud.

Source reference: https://hermesagent.com/docs/user-guide/skills/bundled/apple/apple-apple-notes

## Prerequisites

- **macOS** with `Notes.app`
- Install via Homebrew: `brew tap antoniorodr/memo && brew install antoniorodr/memo/memo`
  - Fallback (e.g., if Homebrew CLT build fails on newer macOS): `uv tool install git+https://github.com/antoniorodr/memo.git`
- Grant Automation access to `Notes.app` when prompted (`System Settings` → `Privacy & Security` → `Automation`)

## When to Use

- User asks to create, view, or search Apple Notes
- Saving information to `Notes.app` for cross-device access (iPhone/iPad/Mac)
- Organizing notes into folders
- Exporting notes to Markdown/HTML

## When NOT to Use

- Obsidian vault management → use Obsidian directly
- Bear Notes → separate app (not supported here)
- Quick agent-only notes that do not need iCloud sync

## Quick Reference

### View Notes

```bash
memo notes               # List all notes
memo notes -f "Folder"   # Filter by folder
memo notes -s "query"    # Search notes (fuzzy)
```

### Create Notes

```bash
memo notes -a            # Add a note (opens $EDITOR)
memo notes -a -f "Folder"# Add a note into a specific folder
```

Note: `-a` / `--add` is a bare flag that opens `$EDITOR` to compose the note; it does not take a positional title argument. Use `-f` / `--folder` to target a specific folder.

### Edit Notes

```bash
memo notes -e            # Interactive selection to edit
```

### Delete Notes

```bash
memo notes -d            # Interactive selection to delete
```

### Move Notes

```bash
memo notes -m            # Move note to folder (interactive)
```

### Export Notes

```bash
memo notes -ex           # Export to HTML/Markdown
```

## Limitations

- Cannot edit notes containing images or attachments via `memo`
- Interactive prompts require terminal access (TTY/PTY)
- For non-interactive bulk updates or rich HTML body sync from Markdown, `osascript` against `Notes.app` can be used alongside `memo`
- macOS only — requires Apple `Notes.app`

## Rules

1. Prefer Apple Notes when the user wants cross-device sync (iPhone/iPad/Mac).
2. Always inspect existing notes in the target folder before overwriting or deleting anything, especially notes that contain images or attachments.
