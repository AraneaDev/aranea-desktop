# Start with the doctor

The doctor tells you which part of Aranea needs attention. Start here, then open
the page that matches what you see. The `scripts/` commands run from
the installed theme: `cd ~/.config/omarchy/themes/aranea` first.

## Run the doctor

```bash
scripts/aranea-doctor
```

The doctor checks the active theme, hooks, assets, fonts, shell plugins, logs,
integrations, and optional tooling. **repair** identifies something needing
attention; **skipped** usually means an optional dependency is absent.

For machine-readable output or repair:

```bash
scripts/aranea-doctor --json
scripts/aranea-doctor --fix
```

`--fix` repairs hooks and reconciles plugin deployment. It does not replace a
missing theme update or install every optional application.

## Collect useful information

Include these outputs in a bug report:

```bash
scripts/aranea-about
scripts/aranea-doctor --json
omarchy theme current
```

Describe the visible symptom, selected install profile, and steps to reproduce.
State whether a shell restart changes the result. Review logs
before sharing any private paths or command output.
