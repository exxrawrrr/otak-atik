# otak-atik

Repo buat nyimpen eksperimen dan tools yang gue pakai buat ngubungin AI ke komputer Windows gue.

Awalnya cuma pengen ChatGPT bisa bantu cari file, cek project, jalanin workflow, dan ngerjain hal-hal kecil di PC. Lama-lama isinya jadi cukup banyak: remote access, MCP, Tailscale, workflow, permission gate, rollback, sampai beberapa helper buat kerja lokal.

Repo ini masih eksperimen. Ada bagian yang sudah dipakai beneran, ada juga yang cuma hasil ngoprek.

## Yang ada sekarang

- Remote GROWTH Stable gateway
- koneksi lewat Composio + Tailscale
- native ChatGPT facade dengan tool yang dibatasi
- workflow untuk file, repo, dokumen, dan system check
- permission gate untuk aksi yang berisiko
- receipt / verification setelah eksekusi
- rollback untuk workflow yang mendukung
- installer Windows sederhana buat setup jalur publik

Current public prerelease: **v0.1.0-alpha.7**

## Install di Windows

Kalau cuma mau coba paket Windows:

1. buka halaman Releases
2. download `OTAK-ATIK-Windows-v0.1.0-alpha.7.zip`
3. extract
4. jalankan `START.cmd`
5. login Tailscale / Composio kalau diminta

Setelah setup:

- `START.cmd` — start / lanjutkan setup
- `STATUS.cmd` — cek kondisi
- `REPAIR.cmd` — repair bagian yang dikelola OTAK-ATIK

Dokumentasi lebih lengkap ada di [docs/SETUP-WINDOWS.md](docs/SETUP-WINDOWS.md).

## Tampilan installer

<img src="docs/assets/terminal/premium-installer-alpha7.png" width="100%" alt="OTAK-ATIK Windows installer" />

Tampilan terminal akan ikut setting Windows Terminal masing-masing.

## Gambaran jalur utama

### Remote GROWTH

```text
ChatGPT
  ↓
Composio Custom MCP
  ↓
Tailscale Funnel
  ↓
Remote GROWTH Stable
  ↓
Windows
```

Gateway utama punya 64 tool yang dibagi ke beberapa area: file, dokumen, Git, system, workflow, dan primitive Windows.

### Native ChatGPT

Jalur native sengaja lebih kecil.

```text
ChatGPT
  ↓
OpenAI Secure MCP Tunnel
  ↓
Remote GROWTH Native Facade
  ↓
12 high-level tools
  ↓
local engines
```

Tool yang diekspos:

```text
remote_growth_health
search_local
find_workspace
summarize_workspace
inspect_document
inspect_repo
inspect_system_health
list_workflows
plan_workflow
execute_workflow
get_workflow_status
rollback_workflow
```

Raw PowerShell, raw filesystem mutation, dan UI automation tidak dibuka lewat facade ini.

## Kenapa dibikin begini

Gue nggak pengen modelnya cuma:

```text
AI -> shell -> semoga aman
```

Jadi flow yang dipakai sekarang lebih kurang:

```text
inspect
-> plan
-> permission
-> execute
-> verify
-> receipt
-> rollback kalau tersedia
```

Nggak semua pekerjaan butuh flow sepanjang itu, tapi buat aksi yang bisa mengubah sistem, boundary ini jauh lebih enak diaudit.

## Yang sudah dites

Beberapa hal yang sudah pernah diverifikasi di mesin utama dan/atau clean Windows runner:

- authenticated remote transport
- 64-tool gateway inventory
- local workspace indexing
- document / developer / file / system / workflow engines
- permission gate
- protected targets
- write + rollback
- duplicate execution protection
- native 12-tool facade
- secret scan
- warm reconnect
- packaged first-run Windows flow

Status detail dan bukti paling lengkap tetap ada di [PROJECT_STATE.md](PROJECT_STATE.md).

## Catatan

Cold reboot untuk private tunnel masih punya satu batasan: kalau process tunnel benar-benar hilang, start ulang bisa tetap butuh runtime key secara manual kecuali auto-start lokal memang sengaja diaktifkan.

Credential, bearer token, runtime key, private app ID, dan secret mesin tidak disimpan di repo publik.

## Utility CLI

Ada juga beberapa utility yang bisa dipakai terpisah:

```powershell
otak-atik snapshot .
otak-atik hygiene . --strict
otak-atik mcp-check path\to\mcp.json
otak-atik skill-check path\to\SKILL.md
otak-atik handoff . --task "continue this project" --out handoff.json
otak-atik diff-risk .
```

Untuk tooling repo:

```text
Node.js >= 20
```

Checks:

```bash
npm run validate
npm test
npm run check
npm run release:check
```

## Isi repo

- `docs/` — catatan arsitektur, keputusan, evidence
- `examples/remote-growth-native/` — contoh native setup
- `src/` — core package
- `adapters/` — adapter / integration
- `clients/` — client helpers
- `registries/` — registry data
- `schemas/` — schema
- `scripts/` — scripts untuk audit, test, release
- `tests/` — tests
- `experiments/` dan `labs/` — barang eksperimen
- `PROJECT_STATE.md` — kondisi project sekarang
- `ROADMAP.md` — roadmap

## Docs

- [Project State](PROJECT_STATE.md)
- [Roadmap](ROADMAP.md)
- [Remote GROWTH / Native ChatGPT](docs/REMOTE-GROWTH-NATIVE-CHATGPT.md)
- [Windows setup](docs/SETUP-WINDOWS.md)
- [Native bootstrap example](examples/remote-growth-native/README.md)
- [What I actually use](docs/WHAT-I-ACTUALLY-USE.md)
- [Security](SECURITY.md)
- [Contributing](CONTRIBUTING.md)

## License

Apache-2.0. Lihat [LICENSE](LICENSE).

Third-party material tetap mengikuti lisensi masing-masing. Detail ada di [NOTICE](NOTICE), [SOURCES.md](SOURCES.md), dan [ATTRIBUTION.md](ATTRIBUTION.md).

---

Made by Rafdi D. Ulhaq / [@exxrawrrr](https://github.com/exxrawrrr)
