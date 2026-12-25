# Security Policy

## Reporting a Vulnerability
Please do **not** open a public issue containing sensitive paths, credentials, or exploit payloads. Report security concerns privately to the Sammly Business Solutions security contact once the public repository is published.

## Security Principles
- **Local-only:** Sammly Space makes zero outbound network requests.
- **Read-only scanning:** Never modifies, moves, or deletes user files or Git state.
- **No privilege escalation:** Never requests `sudo`, disables SIP, or alters Gatekeeper.
- **Sensitive file exclusion:** Duplicate and large-file scanners skip `.env`, `.ssh`, keychains, private keys, and credential files.
- **Formula-injection & XSS protection:** CSV exports neutralize leading formula characters; no remote HTML/JS is loaded.
