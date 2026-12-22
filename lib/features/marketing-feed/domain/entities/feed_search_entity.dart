import 'package:equatable/equatable.dart';

/// Tab pencarian Marketing Feed (parameter `tab` di `GET /marketing-feed/search`).
enum FeedSearchTab {
  all('all', 'Semua'),
  posts('posts', 'Postingan'),
  people('people', 'Orang');

  final String wire;
  final String label;

  const FeedSearchTab(this.wire, this.label);
}

/// Satu orang di tab "Orang": user yang namanya cocok dan punya kiriman yang boleh dilihat user.
class FeedSearchPersonEntity extends Equatable {
  final int id;
  final String name;
  final String initials;
  final String? photoUrl;

  /// Jumlah kiriman yang boleh dilihat user ini, dari orang tersebut.
  final int postCount;

  const FeedSearchPersonEntity({
    required this.id,
    required this.name,
    this.initials = '',
    this.photoUrl,
    this.postCount = 0,
  });

  @override
  List<Object?> get props => [id, name, initials, photoUrl, postCount];
}

/// Halaman hasil tab "Orang".
class FeedSearchPeoplePageEntity extends Equatable {
  final List<FeedSearchPersonEntity> items;
  final int currentPage;
  final int perPage;
  final int total;
  final bool hasMore;

  const FeedSearchPeoplePageEntity({
    this.items = const [],
    this.currentPage = 1,
    this.perPage = 20,
    this.total = 0,
    this.hasMore = false,
  });

  @override
  List<Object?> get props => [items, currentPage, perPage, total, hasMore];
}
