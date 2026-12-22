# Catatan warning build release

Pada build release dari kondisi `flutter clean` (sebelum build incremental), output memuat:

```text
Warning: The generated ELF library contains unobfuscated DWARF debugging information.
         To avoid this, use --strip to remove it.
```

Build incremental berikutnya berhasil (`exit=0`, APK 18.1 MB) tanpa mengulang warning yang sama; `docs/evidence/release-build.txt` menyimpan output build sukses terakhir. Warning ini dicatat sebagai risiko sisa `R-07`; `--obfuscate --split-debug-info` tetap dipakai dan symbols tidak di-commit.
