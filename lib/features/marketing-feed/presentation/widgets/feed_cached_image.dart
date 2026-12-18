import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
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
  ),
);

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
  });

  /// URL (tanpa query tanda tangan) yang sudah pernah tampil di web pada sesi ini.
  static final Set<String> _webShownKeys = <String>{};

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
    return uri.replace(queryParameters: kept.isEmpty ? null : kept).toString();
  }

  @override
  Widget build(BuildContext context) {
    final resolvedHeaders = headers ?? AuthTokenCache.getAuthHeadersFor(url);
    // Di web, CachedNetworkImage memuat lewat http (fetch + header Authorization) dan bisa tertahan
    // di placeholder tanpa error. Jalur Image.network (elemen img) di web sudah terbukti tampil.
    if (kIsWeb) {
      return Image.network(
        url,
        headers: resolvedHeaders,
        fit: fit,
        width: width,
        height: height,
        // Di web, progress unduhan tidak tersedia, jadi pakai frame untuk menentukan kapan gambar siap.
        frameBuilder: (_, child, frame, wasSynchronouslyLoaded) {
          final key = cacheKeyOf(url);
          if (wasSynchronouslyLoaded || frame != null) {
            _webShownKeys.add(key);
            return child;
          }
          if (_webShownKeys.contains(key)) {
            return revisitPlaceholder ?? placeholder;
          }
          return placeholder;
        },
        errorBuilder: (_, error, __) {
          debugPrint('FeedCachedImage gagal memuat $url: $error');
          return errorWidget;
        },
      );
    }
    return CachedNetworkImage(
      imageUrl: url,
      cacheManager: feedImageCacheManager,
      cacheKey: cacheKeyOf(url),
      httpHeaders: resolvedHeaders,
      fit: fit,
      width: width,
      height: height,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (_, __) => placeholder,
      errorWidget: (_, failedUrl, error) {
        debugPrint('FeedCachedImage gagal memuat $failedUrl: $error');
        return errorWidget;
      },
    );
  }
}
