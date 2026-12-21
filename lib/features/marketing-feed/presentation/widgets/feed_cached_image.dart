import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter/material.dart';
import 'package:progress_group/core/network/auth_token_cache.dart';

/// Cache gambar feed & fame. Memakai penyimpanan indeks berbasis JSON (bukan sqflite) supaya tidak
/// bergantung pada plugin native database; dengan sqflite, unduhan bisa tertahan jika plugin belum ter-register.
final CacheManager feedImageCacheManager = CacheManager(
  Config(
    'feedMediaCache',
    stalePeriod: const Duration(days: 30),
    maxNrOfCacheObjects: 300,
    repo: JsonCacheInfoRepository(databaseName: 'feedMediaCache'),
    fileService: _LimitedHttpFileService(),
  ),
);

/// Batasi unduhan gambar yang berjalan bersamaan. Default flutter_cache_manager 10; saat scroll cepat,
/// puluhan file asli (belasan MB) diunduh sekaligus dan memakan memori sampai aplikasi dimatikan sistem.
class _LimitedHttpFileService extends HttpFileService {
  _LimitedHttpFileService() {
    concurrentFetches = 3;
  }
}

/// Foto media feed dan Wall of Fame dengan cache disk. Saat halaman dibuka lagi, gambar diambil dari cache
/// dan tidak diunduh ulang.
class FeedCachedImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Map<String, String>? headers;
  final Widget placeholder;
  final Widget errorWidget;
  /// Dipakai di web saat gambar yang sudah pernah tampil di sesi ini dimuat ulang (setelah scroll
  /// keluar-masuk). Tanpa skeleton, supaya tidak berkedip. Jika null, memakai [placeholder].
  final Widget? revisitPlaceholder;
  /// Lebar (piksel fisik) saat gambar di-decode. Dipakai untuk gambar kecil yang sumbernya besar,
  /// supaya tidak di-decode dalam resolusi asli. Null = ukuran asli.
  final int? decodeWidth;

  const FeedCachedImage({
    super.key,
    required this.url,
    required this.placeholder,
    required this.errorWidget,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.headers,
    this.revisitPlaceholder,
    this.decodeWidth,
  });

  /// Provider gambar (non-web) yang sudah berhasil dimuat, per [cacheKeyOf]. Kunjungan berikutnya memakai
  /// provider ini langsung, sehingga tidak lewat CachedNetworkImage lagi.
  static final Map<String, ImageProvider> _resolvedProviders = <String, ImageProvider>{};

  /// Kunci cache: URL tanpa parameter tanda tangan (expires, signature, X-Amz-*), karena tanda tangan
  /// berubah setiap kali daftar dimuat dan akan membuat cache selalu meleset.
  static String cacheKeyOf(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return url;
    final kept = Map<String, String>.fromEntries(
      uri.queryParameters.entries.where((e) {
        final key = e.key.toLowerCase();
        return key != 'expires' &&
            key != 'signature' &&
            key != 'sig' &&
            !key.startsWith('x-amz-');
      }),
    );
    // Uri.replace(queryParameters: null) mempertahankan query lama, jadi query dibangun ulang dari awal.
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: uri.path,
      queryParameters: kept.isEmpty ? null : kept,
    ).toString();
  }

  /// Header Authorization hanya untuk URL yang belum bertanda tangan. URL bertanda tangan tidak perlu header,
  /// dan di web header itu memicu preflight CORS (OPTIONS) untuk setiap gambar.
  static Map<String, String> headersForUrl(String url) {
    final uri = Uri.tryParse(url);
    final signed = (uri?.queryParameters.keys ?? const <String>[]).any((k) {
      final key = k.toLowerCase();
      return key.contains('signature') || key == 'sig' || key.startsWith('x-amz-');
    });
    return signed ? const {} : AuthTokenCache.getAuthHeadersFor(url);
  }

  @override
  Widget build(BuildContext context) {
    final resolvedHeaders = headers ?? headersForUrl(url);
    final key = cacheKeyOf(url);
    // Sudah pernah berhasil dimuat: pakai provider yang tersimpan langsung (dari memori/cache gambar
    // Flutter), tanpa melewati CachedNetworkImage lagi.
    final resolved = _resolvedProviders[key];
    if (resolved != null) {
      return Image(
        image: resolved,
        fit: fit,
        width: width,
        height: height,
        gaplessPlayback: true,
        // Kalau gambar belum ada di cache memori Flutter, tampilkan placeholder, bukan area kosong.
        frameBuilder: (_, child, frame, wasSynchronouslyLoaded) =>
            (wasSynchronouslyLoaded || frame != null)
                ? child
                : (revisitPlaceholder ?? placeholder),
        errorBuilder: (_, error, __) {
          debugPrint('FeedCachedImage gagal memuat $url: $error');
          return errorWidget;
        },
      );
    }
    return CachedNetworkImage(
      imageUrl: url,
      cacheManager: feedImageCacheManager,
      cacheKey: key,
      httpHeaders: resolvedHeaders,
      fit: fit,
      width: width,
      height: height,
      memCacheWidth: decodeWidth,
      fadeInDuration: const Duration(milliseconds: 150),
      imageBuilder: (_, provider) {
        _resolvedProviders[key] = provider;
        return Image(image: provider, fit: fit, width: width, height: height, gaplessPlayback: true);
      },
      placeholder: (_, __) => placeholder,
      errorWidget: (_, failedUrl, error) {
        debugPrint('FeedCachedImage gagal memuat $failedUrl: $error');
        return errorWidget;
      },
    );
  }
}
