# Privacy Policy — Sammly Space

Sammly Space operates **100% locally** on your Mac. It contains:

- **Zero** network requests or cloud APIs
- **Zero** analytics, telemetry, crash reporting, or tracking SDKs
- **Zero** user accounts or subscriptions
- **Zero** automatic file deletion or modification of user projects

## What Is Stored Locally

When you run Sammly Space, it writes only local configuration and snapshot metadata under:

```text
~/Library/Application Support/Sammly Space/
  settings.json    (mode 0600 — preferences, chosen roots, exclusions, goals)
  snapshots.json   (mode 0600 — local measurement history, real mode only)
```

- Demo Mode uses strictly in-memory synthetic data and never writes to `snapshots.json`.
- Real file contents are read **only** when you explicitly click **Find Duplicates (SHA-256)**, and excluded paths, sensitive filename patterns, symlinks, and undownloaded iCloud placeholders are skipped before opening.
- The app never reads AI conversation contents, passwords, `.env` files, private keys, or Keychain data.

## Privacy-Safe Exports

- Shareable **JSON** and **CSV** exports use a strict **redacted allowlist** (`SanitizedExportReport`) by default — even when on-screen Privacy Mode is turned off. Real paths, filenames, project names, branch names, and free-text notes are replaced with consistent session aliases (`Folder 01`, `Project 01`, `Branch A`, `File 01`).
- Unredacted full export requires choosing the explicit unredacted action and confirming a warning dialog.

## How to Clear All Local Data

1. Open **Settings → History → Clear Local History** to delete `snapshots.json` immediately.
2. To remove all settings and history permanently, quit Sammly Space and delete:
   `~/Library/Application Support/Sammly Space/`
3. If you enabled optional **Open at Login**, turn it off in **Settings → Monitoring** (or macOS System Settings → General → Login Items).

All optional background features (**Open at Login**, **Low-Space Alerts**, **Lightweight Background Check**, and **Sibling Worktree Alerts**) are **OFF by default**.
