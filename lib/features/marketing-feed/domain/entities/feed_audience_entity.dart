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

  /// Pilihan yang bisa dipilih di picker. `team` dan `user` hanya dibaca dari data lama.
  static const pickable = [all, subtree];

  /// Tipe lama (`team`, `user`): tidak bisa dipilih lagi, tapi tetap disimpan apa adanya.
  bool get isLegacy => this == team || this == user;
}

/// Satu root subtree yang dipilih: sales (`sales_person_id` + `sales_team_id`) atau user non-sales (`user_id`).
class FeedSubtreePick {
  final int? salesPersonId;
  final int? salesTeamId;
  final int? userId;

  /// Grup tim yang dicentang utuh (`team_id`). Kalau satu-satunya pilihan, server menyimpannya sebagai audience tim.
  final int? teamId;

  const FeedSubtreePick({this.salesPersonId, this.salesTeamId, this.userId, this.teamId});

  bool get isTeam => teamId != null;

  bool get isUser => !isTeam && userId != null && salesPersonId == null;

  /// Kunci unik untuk membandingkan dua pilihan.
  String get key => isTeam
      ? 't:$teamId'
      : isUser
      ? 'u:$userId'
      : 'sp:$salesPersonId:${salesTeamId ?? ''}';

  /// Dibuat dari node pohon. Grup tim memakai `team:<id>`, non-sales memakai `u:<user_id>`, sales memakai id dan tim node.
  factory FeedSubtreePick.fromNode(FeedAudienceTreeNode node) {
    if (node.isTeamGroup) {
      return FeedSubtreePick(teamId: node.teamGroupId);
    }
    if (node.isNonSales) {
      return FeedSubtreePick(userId: int.tryParse((node.value ?? '').substring(2)));
    }
    return FeedSubtreePick(salesPersonId: node.id, salesTeamId: node.teamId);
  }

  /// Apakah pilihan ini sama dengan node pohon. Tim null (data lama) cocok dengan tim mana pun.
  bool matches(FeedAudienceTreeNode node) {
    if (isTeam) return node.isTeamGroup && node.teamGroupId == teamId;
    if (isUser) return node.isNonSales && node.value == 'u:$userId';
    return !node.isNonSales &&
        node.id == salesPersonId &&
        (salesTeamId == null || node.teamId == salesTeamId);
  }
}

/// Pilihan audience yang sedang diisi di composer atau form kartu.
/// Hanya id yang dikirim ke server; nama di [users] dipakai untuk tampilan.
class FeedAudienceSelection {
  final FeedAudienceType type;

  /// Terisi kalau [type] = team (`audience_sales_team_id`).
  final int? salesTeamId;

  /// Data lama [type] = subtree satu root (`audience_sales_person_id`). Dipakai kalau [subtrees] kosong.
  final int? salesPersonId;

  /// Root subtree yang dipilih (checkbox, bisa lebih dari satu). Dikirim sebagai `audience_subtrees[]`.
  final List<FeedSubtreePick> subtrees;

  /// Terisi kalau [type] = user (`audience_user_ids[]`), minimal satu.
  final List<FeedAudienceOption> users;

  const FeedAudienceSelection({
    this.type = FeedAudienceType.all,
    this.salesTeamId,
    this.salesPersonId,
    this.subtrees = const [],
    this.users = const [],
  });

  List<int> get userIds => [for (final u in users) u.id];

  /// Audience selain Semua langsung tayang saat sales submit (sama dengan backend: audience_type != all).
  bool get publishesDirect => type != FeedAudienceType.all;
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

  /// Nilai dari server: `<sp>:<tim>` untuk sales, `u:<user_id>` untuk non-sales.
  final String? value;

  /// Tim tempat node sales ini tampil (`team_id`). Null untuk non-sales dan grup.
  final int? teamId;
  final bool selectable;
  final bool isGroup;
  final List<FeedAudienceTreeNode> children;

  const FeedAudienceTreeNode({
    required this.key,
    this.id,
    required this.name,
    this.jabatan,
    this.userId,
    this.value,
    this.teamId,
    this.selectable = false,
    this.isGroup = false,
    this.children = const [],
  });

  bool get isNonSales => (value ?? '').startsWith('u:');

  /// Grup tim: `value` = `team:<tim>`. Bisa dicentang sebagai satu audience tim (`team_id`).
  bool get isTeamGroup => isGroup && (value ?? '').startsWith('team:');

  /// Id tim dari grup tim. Null kalau bukan grup tim.
  int? get teamGroupId => isTeamGroup ? int.tryParse(value!.substring(5)) : null;
}
