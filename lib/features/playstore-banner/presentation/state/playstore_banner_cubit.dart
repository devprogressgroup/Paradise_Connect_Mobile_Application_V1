import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:progress_group/core/utils/web_debug_util.dart' as web_debug;
import 'package:progress_group/features/playstore-banner/data/datasources/playstore_banner_remote_datasource.dart';
import 'package:progress_group/features/playstore-banner/domain/entities/playstore_banner_entity.dart';

enum PlaystoreBannerStatus { initial, loading, loaded, failed }

class PlaystoreBannerState extends Equatable {
  final PlaystoreBannerStatus status;
  final PlaystoreBannerEntity banner;

  const PlaystoreBannerState({
    this.status = PlaystoreBannerStatus.initial,
    this.banner = PlaystoreBannerEntity.hidden,
  });

  @override
  List<Object?> get props => [status, banner];
}

/// Memuat banner sekali per sesi login. Cubit ini dibuat ulang saat logout (lihat _blocKey di main.dart),
/// jadi hasilnya ikut hilang dan dimuat lagi untuk sesi berikutnya.
class PlaystoreBannerCubit extends Cubit<PlaystoreBannerState> {
  final PlaystoreBannerRemoteDataSource _dataSource;

  PlaystoreBannerCubit(this._dataSource) : super(const PlaystoreBannerState());

  Future<void> load() async {
    // Sudah dimuat, sedang dimuat, atau gagal: jangan panggil lagi, karena server menghitung tiap panggilan.
    if (state.status != PlaystoreBannerStatus.initial) return;
    emit(const PlaystoreBannerState(status: PlaystoreBannerStatus.loading));
    try {
      final banner = await _dataSource.fetch();
      emit(PlaystoreBannerState(status: PlaystoreBannerStatus.loaded, banner: banner));
    } catch (e) {
      // Banner bersifat opsional: kalau gagal, banner disembunyikan (server tidak menghitung tampilan).
      web_debug.logDebugError('[PlaystoreBanner] gagal memuat: $e');
      emit(const PlaystoreBannerState(status: PlaystoreBannerStatus.failed));
    }
  }
}
