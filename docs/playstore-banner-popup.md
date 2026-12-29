# Popup Banner Play Store / Profile (menu Home)

Sumber data: `GET /api/playstore-banner` (dipanggil sekali per sesi login).

## Perilaku

- Popup tampil di menu Dashboard (route `/report`) setelah data dari server siap, dengan `show = true`.
- Gambar dimuat dulu (`precacheImage`). Kalau gagal, popup tidak tampil.
- Tap gambar:
  - `action = open_playstore`: tutup popup, buka `playstore_url` di Play Store.
  - `action = open_profile`: tutup popup, buka `/profile`.
- Tombol X atau tap di luar popup: tutup tanpa aksi.
- Gagal jaringan / server: popup tidak tampil, error dicatat lewat `logDebugError`. Server tidak menghitung tampilan.
- Popup hanya muncul saat status berubah ke `loaded`. Kembali ke Home dalam sesi yang sama tidak memanggil API lagi dan tidak memunculkan popup lagi.

## Berkas

- Entity: [playstore_banner_entity.dart](../lib/features/playstore-banner/domain/entities/playstore_banner_entity.dart)
- Datasource: [playstore_banner_remote_datasource.dart](../lib/features/playstore-banner/data/datasources/playstore_banner_remote_datasource.dart)
- Cubit: [playstore_banner_cubit.dart](../lib/features/playstore-banner/presentation/state/playstore_banner_cubit.dart)
- Popup: [playstore_banner_popup.dart](../lib/features/playstore-banner/presentation/widgets/playstore_banner_popup.dart)
- Dipasang di: [index.dart](../lib/features/home/presentation/pages/home/index.dart) (Dashboard, route `/report`)
- Provider: [main.dart](../lib/main.dart)
