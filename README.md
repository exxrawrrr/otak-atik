# otak-atik

Repo buat nyimpen eksperimen dan tools yang gue pakai buat ngubungin AI ke komputer Windows gue.

Awalnya cuma pengen ChatGPT bisa bantu cari file, cek project, jalanin workflow, dan ngerjain hal-hal kecil di PC. Lama-lama isinya jadi cukup banyak: remote access, MCP, Tailscale, workflow, permission gate, rollback, sampai beberapa helper buat kerja lokal.

Repo ini masih eksperimen. Ada bagian yang sudah dipakai beneran, ada juga yang cuma hasil ngoprek.

Sekarang gue lagi fokus ke **LABA-LABA Desktop**. Intinya, gue pengen AI bisa kerja langsung di Windows tanpa harus setup ulang tiap kali komputer dinyalain.

## Yang ada sekarang

- LABA-LABA Desktop — jalur utama buat ngubungin ChatGPT ke Windows
- Remote GROWTH Stable gateway dengan 64 tool
- koneksi lewat OpenAI Secure MCP Tunnel
- koneksi lewat Composio + Tailscale sebagai jalur alternatif
- native ChatGPT facade dengan tool yang dibatasi
- workflow untuk file, repo, dokumen, dan system check
- permission gate untuk workflow yang mendukung
- receipt / verification setelah eksekusi
- rollback untuk workflow yang mendukung
- installer Windows, auto-start, reconnect, repair, update, dan uninstall

Current public prerelease: **v0.1.0-alpha.8-preview.1** — belum RC.9 atau stable release.

## Install di Windows

Kalau cuma mau coba paket Windows (Quick installation):

1. buka halaman [Releases](https://github.com/exxrawrrr/otak-atik/releases/tag/v0.1.0-alpha.8-preview.1)
2. download [OTAK-ATIK-Windows-v0.1.0-alpha.8-preview.1.zip](https://github.com/exxrawrrr/otak-atik/releases/download/v0.1.0-alpha.8-preview.1/OTAK-ATIK-Windows-v0.1.0-alpha.8-preview.1.zip) dan cek [SHA-256](https://github.com/exxrawrrr/otak-atik/releases/download/v0.1.0-alpha.8-preview.1/OTAK-ATIK-Windows-v0.1.0-alpha.8-preview.1.zip.sha256)
3. extract semua file
4. jalankan `START.cmd`
5. baca peringatan akses, lalu ketik `FULL ACCESS` kalau setuju
6. ikuti panduan authentication: masukin Tunnel ID dan Runtime API Key lewat prompt lokal, atau ketik `LOCAL` kalau cuma mau coba runtime lokal
7. kalau tunnel sudah ready, buat private MCP app di ChatGPT, pilih tunnel yang sama, lalu coba satu tool read-only. Workspace harus mendukung custom MCP.

Paket ini buat Windows x64. Git dan Node.js nggak diperlukan untuk install. Installer ngecek uv / WinGet dan nyiapin Python environment sendiri.

Setelah setup, launcher ada di `%LOCALAPPDATA%\otak-atik\laba-laba-desktop`:

- `START.cmd` — start / lanjutkan setup
- `STATUS.cmd` — cek kondisi
- `REPAIR.cmd` — repair bagian yang dikelola OTAK-ATIK

**Automatic startup:** runtime didaftarkan ke Scheduled Task pengguna. Kalau credential tunnel disimpan secara terenkripsi, tunnel juga bisa didaftarkan buat start saat login. Auto-start dan recovery lokal sudah dites; cold reboot dan reconnect tunnel nyata masih jadi acceptance gate.

**Troubleshooting:** cek STATUS dulu, baru REPAIR. Kalau port dipakai aplikasi lain, setup menolak jalan, bukan matiin proses tersebut.

**Updating:** START biasa buat resume, bukan otomatis ganti source. Pakai `scripts/windows/laba-laba/update.ps1` dari paket baru untuk update source yang kompatibel. Update punya journal dan rollback; migrasi dependency belum didukung.

**Uninstallation:** jalankan `scripts/windows/laba-laba/uninstall.ps1`, lalu ikuti konfirmasi. Opsi `-KeepConfiguration` buat mempertahankan credential dan konfigurasi tunnel yang didukung.

Dokumentasi jalur lama tetap ada di [docs/SETUP-WINDOWS.md](docs/SETUP-WINDOWS.md). Untuk status LABA-LABA terbaru, lihat [catatan pengembangan](docs/LABA-LABA-CODEX-HANDOFF.md).

## Tampilan installer

<img src="docs/assets/terminal/premium-installer-alpha7.png" width="100%" alt="OTAK-ATIK Windows installer" />

Ini screenshot installer versi alpha.7, bukan screenshot preview LABA-LABA terbaru. Tampilan terminal akan ikut setting Windows masing-masing.

## Gambaran jalur utama

### LABA-LABA Desktop

Architecture jalur yang lagi gue kembangin:

```text
ChatGPT private app
  ↓
OpenAI Secure MCP Tunnel
  ↓
Remote GROWTH Stable (64 tools, bearer auth)
  ↓
Windows-MCP + local engines
  ↓
Windows
```

Runtime dan gateway bind ke loopback. Remote access lewat tunnel yang terautentikasi, bukan nge-expose port gateway langsung ke internet.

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

Remote Desktop Commander juga tetap ada buat jalur alternatif (still works and remains useful). Working paths may coexist — nggak harus ninggalin jalur yang sudah cocok sama workflow masing-masing.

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

**Permissions and full access:** LABA-LABA punya mode akses luas sesuai hak akun Windows, termasuk PowerShell, file, dan GUI. Consent awal disimpan secara lokal dan bisa dipakai ulang selama masih valid. Nggak semua primitive otomatis melewati workflow di atas, dan akses ini bukan sandbox. UAC, antivirus, kebijakan organisasi, serta konfirmasi dari ChatGPT tetap berlaku. Pakai di komputer sendiri atau yang memang lu punya izin buat kelola.

## Yang sudah dites

Beberapa hal yang sudah pernah diverifikasi di mesin utama dan/atau Windows runner:

- authenticated local transport, request tanpa bearer ditolak (HTTP 401)
- 64-tool gateway inventory
- local workspace indexing
- document / developer / file / system / workflow engines
- permission gate, protected targets, write + rollback
- duplicate execution protection
- native 12-tool facade pada jalur lama
- startup, watchdog, dan crash recovery lokal
- repair, uninstall, reinstall, update dan interrupted-update recovery lokal
- packaged first-run Windows flow di CI, serta instalasi fixture dan resume pada akun Windows yang sama
- secret scan
- 71 automated tests, 4 benchmark, dan empat job PR GitHub Actions lulus pada kandidat preview

Ada bedanya antara 64 tool terdeteksi sama 64 tool sudah dites satu per satu. Sejauh ini bukti functional acceptance kumulatif **58/64**. Bukan hasil full integrated acceptance dari release terbaru.

Status detail ada di [catatan LABA-LABA](docs/LABA-LABA-CODEX-HANDOFF.md). [PROJECT_STATE.md](PROJECT_STATE.md) juga tetap ada buat riwayat project.

## Catatan

**Known limitations:** cloud pairing LABA-LABA lewat tunnel pengujian terpisah belum diverifikasi end-to-end. Enam GUI tools (Move, Click, Type, Scroll, Shortcut, Clipboard) masih perlu tes positif. Clean-user Windows, reboot / logon dan reconnect nyata juga belum selesai. Makanya ini masih preview.

**Security:** credential, bearer token, runtime key, private app ID, dan secret mesin tidak disimpan di repo publik. Runtime key yang dipersist menggunakan Windows DPAPI untuk akun pengguna yang sama. Jangan kirim key ke chat, issue, atau commit. Gunakan lingkungan uji yang terpisah dan data non-kritis.

Kalau mau ngoprek lebih lanjut, lihat [Security](SECURITY.md) dan [acceptance handoff](docs/LABA-LABA-CODEX-HANDOFF.md).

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
- `scripts/windows/laba-laba/` — setup dan lifecycle LABA-LABA
- `runtime/remote-growth-stable/` — runtime 64-tool
- `tests/` — tests
- `experiments/` dan `labs/` — barang eksperimen
- `PROJECT_STATE.md` — kondisi project sekarang
- `ROADMAP.md` — roadmap

## Docs

- [LABA-LABA acceptance / handoff](docs/LABA-LABA-CODEX-HANDOFF.md)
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
