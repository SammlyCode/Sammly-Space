# Support Matrix — Sammly Space (`4.0.2`)

This matrix explicitly separates **build verification**, **runtime testing**, **signing**, and **notarization**.

| Target / Capability | Build Verified | Runtime Tested | Signing | Notarization | Notes |
| --- | --- | --- | --- | --- | --- |
| macOS 14+ (`arm64`, Apple Silicon) | Yes (`MacOSX26.4.sdk`, Swift 6.3) | Headless tests + Demo QA rendered on host macOS | Local ad-hoc (`-`) only | Not notarized | Developer ID signing & Apple notarization required before public binary distribution. |
| macOS 14+ (`x86_64`, Intel) | Cross-compile check via `BUILD_ARCH=x86_64` | Not tested on Intel hardware | Local ad-hoc (`-`) only | Not notarized | Compilation check only. |
| English (LTR) & Arabic (RTL) | Yes | Demo Retina screenshots inspected | — | — | Latin paths/branches forced LTR inside RTL layouts. |
| VoiceOver / Accessibility labels | Compile verified | Manual VoiceOver audit recommended before GA | — | — | Labels added to icon, ring, treemap, and segmented controls. |
| App Sandbox / Hardened Runtime | Not enabled | Not tested | — | — | Local non-sandboxed utility; never auto-requests Full Disk Access. |
| Public GitHub Release | Ready (`v4.0.2`, ad-hoc Universal DMG) | — | Ad-hoc (`-`) | Not notarized | Licensed under Apache-2.0; open via System Settings → Privacy & Security → Open Anyway or `xattr -dr com.apple.quarantine "/Applications/Sammly Space.app"`. |
