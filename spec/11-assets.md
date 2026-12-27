# 11 — Assets

## Upstream asset inventory

| Asset | Source path | Use | Redistribution |
|---|---|---|---|
| App icon | `public/app-icon.png`, `build/icon.*` | Window/app icon, tray | MIT project asset (part of the MIT repo); derivative use with attribution. |
| Tray icons | `build/tray/`, `extra/tray/` | System tray (not ported) | MIT project assets. |
| Installer images | `build/*.png`, `build/*.ico` | OS installers (not ported) | MIT project assets. |
| UI colour/typography | `src/renderer/styles/` | Motrix look and feel | MIT code. |
| Locales | `src/shared/locales/*` | 20-language UI strings | MIT code; port only ships en + zh-CN. |
| Upstream screenshots | `screenshots/*-en-*.webp` | UI reference in this spec | MIT project screenshots, used with attribution. |
| Fonts | system fonts (no bundled font in `public/`) | UI | n/a |
| Plugin bundles | `dl.motrix.app/registry` (external) | Plugin marketplace (not ported) | Not redistributed. |
| aria2 binary | fetched at install (motrixapp/aria2 fork) | Engine | GPLv2+ external engine; **not bundled** in the port, the user supplies `aria2c` on PATH. |

## Port asset choices

1. **App icon**: recreate a simple Motrix-style icon in Blood (generated PNG)
   rather than copying the upstream raster; keep upstream attribution in
   README. No upstream binaries are redistributed.
2. **Screenshots**: `spec/assets/screenshots/*.webp` are copied unchanged
   from the MIT-licensed upstream repo for reference only. They are not
   shipped in the binary.
3. **Fonts**: use system font stack (`system-ui`, `-apple-system`, `Segoe UI`,
   `Roboto`, `sans-serif`) as in the web UI reference.
4. **aria2**: external dependency (GPLv2+); the port spawns the user's
   `aria2c` and does not embed it. Documented in the README.
5. **Empty-state artwork**: the upstream pixel-grid illustration is
   recreated as CSS gradients/rectangles (no bitmap copied).

## Fixtures for tests

To generate small deterministic fixtures locally (not committed if large):

```bash
# 2 MiB deterministic payload
python3 - <<'PY'
import hashlib
data = b''
for i in range(32):
    data += hashlib.sha256(str(i).encode()).digest() * 2048
open('/tmp/motrix-fixture.bin','wb').write(data[:2*1024*1024])
PY
```

These fixtures live in the test scripts/sandbox, not in the repository.
