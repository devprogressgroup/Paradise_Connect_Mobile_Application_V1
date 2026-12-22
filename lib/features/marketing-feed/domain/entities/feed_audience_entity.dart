/// Izin audience dari `GET /marketing-feed/me/abilities`. Dibaca sekali saat layar composer atau form dibuka.
class FeedAbilities {
  /// Boleh memilih audience. False = pilihan audience disembunyikan dan kiriman/kartu jadi `all`.
  final bool setAudience;

  /// Boleh memposting atas nama user lain. False = pilihan posting atas nama disembunyikan.
  final bool postAsOther;

  const FeedAbilities({this.setAudience = false, this.postAsOther = false});
}

/// Jenis audience. [wire] adalah nilai yang dikirim ke server (`audience_type`).
enum FeedAudienceType {
  all('all', 'Semua'),
  team('team', 'Tim'),
  subtree('subtree', 'Subtree'),
  user('user', 'User');

  final String wire;
  final String label;
  const FeedAudienceType(this.wire, this.label);

  /// Tipe tidak dikenal atau kosong diperlakukan sebagai `all`, sama dengan web.
  static FeedAudienceType fromWire(String? value) {
    for (final t in values) {
      if (t.wire == value) return t;
    }
    return FeedAudienceType.all;
  }
}

/// Pilihan audience yang sedang diisi di composer atau form kartu.
/// Hanya id yang dikirim ke server; nama di [users] dipakai untuk tampilan.
class FeedAudienceSelection {
  final FeedAudienceType type;

  /// Terisi kalau [type] = team (`audience_sales_team_id`).
  final int? salesTeamId;

  /// Terisi kalau [type] = subtree (`audience_sales_person_id`).
  final int? salesPersonId;

  /// Terisi kalau [type] = user (`audience_user_ids[]`), minimal satu.
  final List<FeedAudienceOption> users;

  const FeedAudienceSelection({
    this.type = FeedAudienceType.all,
    this.salesTeamId,
    this.salesPersonId,
    this.users = const [],
  });

  List<int> get userIds => [for (final u in users) u.id];
}

/// Satu pilihan dari `audience/townships`, `audience/teams`, atau `audience/users`.
/// [salesPersonId] = 0 untuk user non-sales (hanya dipakai di daftar user).
class FeedAudienceOption {
  final int id;
  final String name;
  final int salesPersonId;

  const FeedAudienceOption({
    required this.id,
    required this.name,
    this.salesPersonId = 0,
  });
}

/// Node pada `audience/subtree-roots`. Grup tim (`isGroup`) tidak bisa dipilih.
/// Node sales dengan [selectable] false hanya tampil sebagai konteks.
class FeedAudienceTreeNode {
  final String key;

  /// `sales_person_id` untuk node sales. Null untuk grup tim.
  final int? id;
  final String name;
  final String? jabatan;
  final int? userId;
  final bool selectable;
  final bool isGroup;
  final List<FeedAudienceTreeNode> children;

  const FeedAudienceTreeNode({
    required this.key,
    this.id,
    required this.name,
    this.jabatan,
    this.userId,
    this.selectable = false,
    this.isGroup = false,
    this.children = const [],
  });
}
