import 'package:progress_group/core/network/api_constants.dart';
import 'package:progress_group/features/auth/data/datasources/auth_local_datasource.dart';

import '../../data/datasources/siteplan_remote_datasource.dart';
import '../entities/project_site.dart';
import '../entities/unit_detail.dart';
import 'site_plan_repository.dart';

class SitePlanRepositoryImpl implements SitePlanRepository {
  final SiteplanRemoteDataSource dataSource;
  final AuthLocalDataSource authLocalDataSource;

  SitePlanRepositoryImpl(this.dataSource, this.authLocalDataSource);

  // getUnitDetail() selalu nunggu PropertyPricingGateway::pull() di backend (POST sinkron ke
  // server vendor eksternal Paradise Dynamics Web2, timeout 15 detik, TANPA cache) — kalau unit
  // yang sama dibuka lagi (tutup-buka sheet, tap pin sama 2x), user nunggu round-trip lambat itu
  // dari nol lagi walau datanya belum tentu berubah. Cache in-memory di sini (dipakai bareng oleh
  // mobile & web/PWA, satu class yang sama) supaya buka ulang unit yang sama dalam jangka pendek
  // langsung dari cache, tidak ikut nunggu vendor lagi.
  static final Map<String, _CachedUnitDetail> _unitDetailCache = {};
  static const _cacheTtl = Duration(minutes: 5);

  @override
  Future<List<ProjectSite>> getAvailableSites() async {
    final data = await dataSource.getSiteplanSettings();
    final List<ProjectSite> sites = [];
    final townships = data['townships'] as List<dynamic>? ?? [];

    // Backend sekarang wajibkan JWT (auth:api) di GET /property/siteplan-proxy — iframe src
    // tidak bisa kirim header Authorization, jadi token disisipkan lewat query string ?token=
    // (tymon/jwt-auth baca token dari situ juga secara default, lihat docs/site-plan-proxy-
    // jwt-required.md). TIDAK ikut dipakai buat sub-resource (siteplan-proxy/{path}, uploads/*,
    // paradise_api/*) — itu tetap tanpa auth, cuma asset (JS/CSS/gambar) dari HTML hasil proxy.
    final token = await authLocalDataSource.getToken();

    for (final township in townships) {
      final clusters = township['clusters'] as List<dynamic>? ?? [];
      for (final cluster in clusters) {
        if (cluster['show_on_mobile'] == 1) {
          final companyId = cluster['company_id']?.toString() ?? '';
          final siteplanId = cluster['id']?.toString() ?? '';


          // Selalu lewat proxy Laravel (/property/siteplan-proxy) — SAMA untuk web maupun
          // mobile. Backend yang menyisipkan header X-App-Token DAN query param pdkey ke
          // server siteplan asli (lihat PropertyController::forwardToSiteplan()), jadi app
          // TIDAK PERNAH connect langsung ke server siteplan atau tahu credential apa pun.
          final backendBase = ApiConstants.baseUrl;
          final tokenParam = (token != null && token.isNotEmpty) ? '&token=$token' : '';
          final url = '$backendBase/property/siteplan-proxy?company_id=$companyId&siteplan_id=$siteplanId$tokenParam';

          print ('[SitePlan][repo] getAvailableSites: township=${township['township_name']}, cluster=${cluster['siteplan_name']}, url=$url');

          sites.add(
            ProjectSite(
              groupName:
                  cluster['township_name'] as String? ??
                  township['township_name'] as String? ??
                  '',
              unitName: cluster['siteplan_name'] as String? ?? '',
              url: url,
              townshipId: int.tryParse(
                '${cluster['township_id'] ?? township['township_id']}',
              ),
              siteplanId: int.tryParse(siteplanId),
              companyId: int.tryParse(companyId),
            ),
          );
        }
      }
    }

    return sites;
  }

  @override
  Future<UnitDetail> getUnitDetail({
    required int siteplanId,
    required int companyId,
    required int productId,
    required int propertyId,
  }) async {
    final cacheKey = '$siteplanId-$companyId-$productId-$propertyId';
    final cached = _unitDetailCache[cacheKey];
    if (cached != null && DateTime.now().difference(cached.fetchedAt) < _cacheTtl) {
      return cached.detail;
    }

    final data = await dataSource.getPropertyPricing(
      siteplanId: siteplanId,
      companyId: companyId,
      productId: productId,
      propertyId: propertyId,
    );
    final detail = UnitDetail.fromJson(data);
    // Cuma hasil SUKSES yang di-cache — kalau gagal (mis. timeout ke Paradise Dynamics Web2),
    // dataSource.getPropertyPricing() sudah throw duluan sebelum sampai sini, jadi tombol
    // "Coba Lagi" di UnitDetailPage tetap benar-benar fetch ulang ke backend, bukan ke-cache
    // sebagai error.
    _unitDetailCache[cacheKey] = _CachedUnitDetail(detail, DateTime.now());
    return detail;
  }
}

class _CachedUnitDetail {
  final UnitDetail detail;
  final DateTime fetchedAt;

  _CachedUnitDetail(this.detail, this.fetchedAt);
}
