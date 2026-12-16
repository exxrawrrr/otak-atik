# RDC — One-Click Setup / by EXXRAWRRR

**Status: experimental / belum production-ready.**

Ini **installer helper saja** untuk Remote Desktop Commander, produk pihak ketiga. Bukan implementasi MCP, bukan fork, bukan produk resmi Desktop Commander, dan tidak mengubah instalasi LABA-LABA. Launcher dan plugin resmi mengikuti ketentuan masing-masing.

## Install

Windows 10/11 x64, koneksi internet, akun Windows sendiri. Buka CMD biasa (bukan Administrator) dari folder Downloads. Unduh, periksa source, lalu jalankan.

[Download RDC-Setup.cmd](https://exxrawrrr.github.io/otak-atik/rdc) · [Lihat source](RDC-Setup.cmd)

```cmd
curl -fL https://exxrawrrr.github.io/otak-atik/rdc -o rdc.cmd
```

Kalau unduhan sukses:

```cmd
rdc.cmd
```

1. Baca consent dan konfirmasi hanya pada komputer yang memang lu punya izin untuk kelola.
2. Helper mengecek Windows x64 dan instalasi sebelumnya. Kalau sudah punya launcher, bisa pertahankan versi yang terpasang.
3. Helper mengunduh MSI resmi v0.1.32 (189,947,904 bytes), memeriksa SHA-256 dari metadata rilis upstream, lalu menjalankan wizard MSI. Approve UAC hanya jika diminta wizard resmi.
4. Login atau registrasi melalui launcher resmi. Helper membuka dashboard Desktop Commander dan halaman plugin ChatGPT. Gunakan akun Desktop Commander sendiri dan klik Connect / approve izin secara manual. Browser bisa membuka tab, bukan selalu jendela terpisah.
5. Tes read-only lewat ChatGPT: **List the files in my Downloads folder. Read-only, do not modify anything.** Restart, login Windows, lalu ulangi tes. Pastikan indikator Device pada tray hijau.

Tidak butuh Node.js atau Git. Windows PowerShell bawaan dan curl.exe dipakai untuk setup. Jangan menonaktifkan antivirus atau meninggalkan sesi remote lama yang masih lu butuhkan. Launcher beta diharapkan start setelah login Windows, bukan saat mesin mati atau sebelum login. Jika offline, cek jaringan lalu menu Device > Restart. Ketersediaan plugin bergantung pada akun/plan ChatGPT.

File `rdc.cmd` di root merupakan salinan identik helper; CI mengecek kesamaan hash.

Distribusi publik: [EXXRAWRRR tools](https://exxrawrrr.github.io/otak-atik/). GitHub Pages menyajikan snapshot yang dipublikasikan dari commit `4117cb2`, bukan auto-update setiap perubahan main. SHA-256 helper: `e7c225f4a0231db0d8f2f0acaf1c99c1d564184899221120830705fd7ad7b574`. Unduhan dari URL publik dan CMD preview telah diuji di Windows. Release berikutnya perlu memperbarui snapshot Pages secara eksplisit setelah verifikasi.

## Preview / verification

```cmd
RDC-Setup.cmd --preview
RDC-Setup.cmd --verify-download
```

Preview hanya simulasi visual, tanpa network dan instalasi. Verify-download melakukan download dan validasi SHA-256 yang sama dengan setup, lalu menghapus file sementara dan keluar sebelum MSI atau browser dijalankan.

## Status pengujian (16 Desember 2026)

- Windows nyata: parser PowerShell, CMD wrapper preview, penolakan consent, unduhan resmi dan kecocokan SHA-256 lulus.
- Full MSI wizard, akun baru, pairing ChatGPT, cold reboot dan reconnect **belum** diverifikasi end-to-end. Tidak ada jaminan kompatibilitas pada semua Windows/akun. Jangan menyamakan 100% helper steps dengan pairing berhasil.
- CI Windows: wrapper dan unduhan lulus. MSI resmi gagal di runner dengan mode silent maupun passive pada `CheckSetupUser` (error 1722/1603). [Bukti CI](https://github.com/exxrawrrr/otak-atik/actions/runs/49749347943). Penyebab penolakan akun/sesi belum terkonfirmasi; tidak ada bypass. Pengujian desktop interaktif masih diperlukan.

## Upstream

- [Desktop Commander Launcher FAQ](https://desktopcommander.app/help/devices/launcher-faq)
- [Rilis resmi v0.1.32](https://github.com/desktop-commander/dc-launcher-public-releases/releases/tag/v0.1.32)
- [Dashboard perangkat](https://mcp.desktopcommander.app/)
- [Plugin resmi ChatGPT](https://chatgpt.com/plugins/plugin_asdk_app_6a057d268ebc81919918d37eec718425?category=developer-tools)

SHA-256 MSI: `1da78fcabcf12f4084a076a4127a3fbd2dc4be2a5215ce04b5df663acdad4ded`. Versi dipin; jika upstream menarik rilis, installer fail closed. Gunakan halaman resmi untuk alternatif.
