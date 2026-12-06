# Changelog

## M4.10 — Public preview — 2026-12-06

This is the first curated public source snapshot of ReoChi, based on the M4.10 device-verified development milestone.

### Included

- Offline shopping trips, items, categories, and local budget tracking.
- Camera-based price text recognition with manual entry fallback.
- Price observation history and Price Insights.
- Individual-trip export/import using the existing `.cartbuddy.json` format.
- Full-app backup and restore using `.cartbuddy-backup.json`.
- Backup manager for creating, listing, restoring, sharing, and deleting backup files.
- Local-first storage and no account requirement.

### Verification

- Automated test suite: 155 tests passed.
- Physical-device smoke test: Android 14.
- Release APK built from source commit `0b8bc1927d1e717ce53522eb875706c4f85970e7`.

### Preview limitations

The APK is debug-signed and retains the temporary Android application ID `com.example.cart_buddy`. It is intended for sideload evaluation and is not a Google Play-ready production release. iOS is not verified or supported by this preview.
