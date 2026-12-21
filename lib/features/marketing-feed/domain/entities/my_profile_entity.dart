import 'package:progress_group/features/marketing-feed/domain/entities/feed_author_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_list_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';

/// Profil sales di Marketing Feed: identitas, hitungan kiriman tayang, suka, komentar,
/// dan satu halaman kiriman untuk tab yang dipilih ([tab]).
class MyProfileEntity {
  final int id;
  final String name;
  final String initials;
  final String? photoUrl;

  /// Status winner profil (`user.winner`). Null = bukan pemenang.
  final FeedAuthorWinner? winner;
  final String subtitle;
  final int postCount;
  final int likeCount;
  final int commentCount;

  /// Tab yang dipakai server: semua | reels | tautan.
  final String tab;

  /// Jumlah kiriman per tab, mis. {semua: 16, reels: 2, tautan: 1}.
  final Map<String, int> counts;

  /// Kartu untuk halaman [currentPage] pada tab [tab] (format sama dengan feed Home).
  final List<FeedPostEntity> items;

  /// Pencapaian (tab achievements): kartu fame dengan bentuk sama seperti daftar Feeds. Kosong untuk tab lain.
  final List<FameListCardEntity> achievements;
  final int currentPage;
  final int total;
  final bool hasMore;

  const MyProfileEntity({
    required this.id,
    required this.name,
    required this.initials,
    this.photoUrl,
    this.winner,
    required this.subtitle,
    required this.postCount,
    required this.likeCount,
    required this.commentCount,
    this.tab = 'semua',
    this.counts = const {},
    this.items = const [],
    this.achievements = const [],
    this.currentPage = 1,
    this.total = 0,
    this.hasMore = false,
  });

  /// Ring dan badge winner tampil hanya kalau status winner aktif.
  bool get isActiveWinner => winner?.active ?? false;
}
