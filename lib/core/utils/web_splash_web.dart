import 'package:web/web.dart' as web;

/// Menghapus splash HTML (#splash di web/index.html) setelah Flutter tampil.
void removeWebSplash() {
  web.document.getElementById('splash')?.remove();
  web.document.getElementById('splash-branding')?.remove();
  web.document.body?.style.background = 'transparent';
}
