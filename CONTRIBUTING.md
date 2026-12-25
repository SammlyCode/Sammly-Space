# Contributing to Sammly Space

Thank you for your interest in contributing to **Sammly Space** (`3.0.0-beta.2`).

## Ground Rules
- Keep Sammly Space **read-only** with respect to user files unless an explicitly designed, opt-in feature is approved by maintainers.
- Zero third-party runtime dependencies, zero network telemetry, zero hardcoded personal paths or machine identifiers.
- Test all new features with isolated synthetic fixtures (see `docs/TESTING.md`).

## Workflow
1. Fork or branch cleanly from `main`.
2. Make focused, well-documented changes adhering to existing Swift style.
3. Run the local build (`./scripts/build.sh`) and test suite (`Tests/SammlySpaceTests.swift`).
4. Verify no personal data, paths, or private screenshots appear in your diff.
5. Open a pull request using `.github/pull_request_template.md`.
