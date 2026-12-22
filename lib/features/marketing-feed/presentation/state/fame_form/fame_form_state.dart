import 'package:progress_group/features/marketing-feed/domain/entities/fame_manage_entity.dart';

/// State form Wall of Fame: daftar sales (kandidat juara) dan status simpan.
class FameFormState {
  final bool loadingCandidates;
  final List<FameCandidateEntity> candidates;

  /// Kategori pemenang untuk saran di form. [kategoriError] = gagal memuat (teks tetap bisa diisi bebas).
  final bool loadingKategori;
  final List<FameKategoriOption> kategori;
  final String? kategoriError;
  final bool saving;
  final String? errorMessage;

  const FameFormState({
    this.loadingCandidates = false,
    this.candidates = const [],
    this.loadingKategori = false,
    this.kategori = const [],
    this.kategoriError,
    this.saving = false,
    this.errorMessage,
  });

  FameFormState copyWith({
    bool? loadingCandidates,
    List<FameCandidateEntity>? candidates,
    bool? loadingKategori,
    List<FameKategoriOption>? kategori,
    String? kategoriError,
    bool clearKategoriError = false,
    bool? saving,
    String? errorMessage,
  }) {
    return FameFormState(
      loadingCandidates: loadingCandidates ?? this.loadingCandidates,
      candidates: candidates ?? this.candidates,
      loadingKategori: loadingKategori ?? this.loadingKategori,
      kategori: kategori ?? this.kategori,
      kategoriError: clearKategoriError
          ? null
          : (kategoriError ?? this.kategoriError),
      saving: saving ?? this.saving,
      errorMessage: errorMessage,
    );
  }
}
