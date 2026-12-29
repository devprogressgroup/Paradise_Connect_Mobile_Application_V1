import 'package:dio/dio.dart';
import 'package:progress_group/features/playstore-banner/domain/entities/playstore_banner_entity.dart';

class PlaystoreBannerRemoteDataSource {
  final Dio dio;

  PlaystoreBannerRemoteDataSource(this.dio);

  /// GET /playstore-banner. Error jaringan/server dilempar ke pemanggil.
  Future<PlaystoreBannerEntity> fetch() async {
    final response = await dio.get('/playstore-banner');
    final body = response.data;
    if (body is! Map || body['status'] != true) return PlaystoreBannerEntity.hidden;

    final data = body['data'] is Map ? Map<String, dynamic>.from(body['data'] as Map) : const <String, dynamic>{};
    return PlaystoreBannerEntity(
      show: data['show'] == true,
      action: data['action'] as String?,
      viewCount: (data['view_count'] as num?)?.toInt() ?? 0,
      maxViews: (data['max_views'] as num?)?.toInt() ?? 10,
      imageUrl: data['image_url'] as String?,
      playstoreUrl: data['playstore_url'] as String?,
    );
  }
}
