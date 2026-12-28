import 'package:equatable/equatable.dart';

/// Penulis post/komentar di Marketing Feed — sales (lewat "Bagikan Momen") atau akun moderator
/// Tim Marketing.
/// Status pemenang author (`author.winner` dari backend). Null = bukan pemenang.
class FeedAuthorWinner extends Equatable {
  final int userId;
  final bool active;
  final String category;
  /// Gambar kategori (`winner.media`). Thumbnail dipakai untuk pratinjau, URL asli untuk tampilan penuh.
  final String? mediaUrl;
  final String? mediaThumbUrl;
  final String rank;
  final String program;
  final DateTime? periodStart;
  final DateTime? periodEnd;

  const FeedAuthorWinner({
    this.userId = 0,
    this.active = false,
    this.category = '',
    this.mediaUrl,
    this.mediaThumbUrl,
    this.rank = '',
    this.program = '',
    this.periodStart,
    this.periodEnd,
  });

  @override
  List<Object?> get props => [
    userId,
    active,
    category,
    mediaUrl,
    mediaThumbUrl,
    rank,
    program,
    periodStart,
    periodEnd,
  ];
}

class FeedAuthorEntity extends Equatable {
  final int id;
  final String name;
  final String initials;
  final String? badge;
  final String? subtitle;
  final String? photoUrl;
  final bool isOfficial;
  final FeedAuthorWinner? winner;

  const FeedAuthorEntity({
    this.id = 0,
    required this.name,
    this.initials = '',
    this.badge,
    this.subtitle,
    this.photoUrl,
    this.isOfficial = false,
    this.winner,
  });

  bool get isModerator =>
      isOfficial || (badge?.toLowerCase().contains('moderator') ?? false);

  /// Ring dan badge winner tampil hanya kalau status winner aktif.
  bool get isActiveWinner => winner?.active ?? false;

  @override
  List<Object?> get props => [
    id,
    name,
    initials,
    badge,
    subtitle,
    photoUrl,
    isOfficial,
    winner,
  ];
}
