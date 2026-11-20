# Centsy

**Know your money. Own your future.**

Privacy-first, local-first personal finance for Android and Windows, built with Flutter.

- Product and technical documentation: [docs/](docs/README.md)
- Current progress: [docs/IMPLEMENTATION_STATUS.md](docs/IMPLEMENTATION_STATUS.md)

## Layout

- `lib/`: Flutter app (Android + Windows)
- `packages/centsy_engine/`: pure-Dart financial engine (money, ledger, calculations)
- `tool/check.ps1`: quality gate (format, analyze, tests, no-floating-point scan)

## Run checks

```powershell
powershell -ExecutionPolicy Bypass -File tool/check.ps1
```
