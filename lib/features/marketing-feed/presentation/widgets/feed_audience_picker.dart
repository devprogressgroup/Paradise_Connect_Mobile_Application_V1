import 'package:flutter/material.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_audience_entity.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/feed_audience/feed_audience_lookup.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_compose_fields.dart';

/// Picker audience kiriman dan kartu Wall of Fame: Semua, atau Subtree (checkbox, bisa lebih dari satu root).
/// Data lama (tim / user) tetap terbaca dan disimpan apa adanya, tapi tidak bisa dipilih lagi di sini.
/// Sumber pilihan dari `audience/subtree-roots`. Error server ditampilkan dengan tombol coba lagi.
/// [townshipId] = township dari composer (null = semua). Kartu tidak punya township, jadi selalu null.
class FeedAudiencePicker extends StatefulWidget {
  final FeedAudienceSelection value;
  final ValueChanged<FeedAudienceSelection> onChanged;
  final int? townshipId;

  const FeedAudiencePicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.townshipId,
  });

  @override
  State<FeedAudiencePicker> createState() => _FeedAudiencePickerState();
}

class _FeedAudiencePickerState extends State<FeedAudiencePicker> {
  List<FeedAudienceTreeNode>? _tree;
  String? _error;

  /// Panel "Root subtree" terbuka atau terlipat.
  bool _subtreeOpen = false;

  /// Key grup tim yang sedang dilipat.
  final Set<String> _collapsedGroups = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant FeedAudiencePicker old) {
    super.didUpdateWidget(old);
    // Ganti township: pohon lama tidak berlaku lagi, muat ulang.
    if (old.townshipId != widget.townshipId) {
      _tree = null;
      _load();
      return;
    }
    // Pindah ke Subtree: pohon belum ada, muat sekarang (widget.value sudah tipe baru di sini).
    if (old.value.type != widget.value.type && _tree == null) {
      _load();
    }
  }

  Future<void> _load() async {
    if (widget.value.type != FeedAudienceType.subtree) return;
    // Bisa dipanggil dari didUpdateWidget (fase build): tanpa setState sebelum await.
    _error = null;
    final r = await FeedAudienceLookup.instance.subtreeRoots(townshipId: widget.townshipId);
    if (!mounted) return;
    setState(() {
      r.fold<void>((e) => _error = e.message, (v) => _tree = v);
    });
  }

  void _setType(FeedAudienceType t) {
    if (t == widget.value.type) return;
    // Pemuatan pohon dilakukan di didUpdateWidget, setelah parent memberi tipe baru.
    widget.onChanged(FeedAudienceSelection(type: t));
  }

  /// Semua node yang bisa dipilih di bawah [node], termasuk [node] sendiri. Grup tim tidak ikut.
  List<FeedAudienceTreeNode> _selectableUnder(FeedAudienceTreeNode node) {
    final out = <FeedAudienceTreeNode>[];
    void walk(FeedAudienceTreeNode n) {
      if (!n.isGroup && n.selectable) out.add(n);
      for (final c in n.children) {
        walk(c);
      }
    }

    walk(node);
    return out;
  }

  /// true = semua di bawah node terpilih, null = sebagian, false = belum ada yang terpilih.
  bool? _stateOf(FeedAudienceTreeNode node) {
    if (node.isTeamGroup && widget.value.subtrees.any((p) => p.matches(node))) return true;
    final nodes = _selectableUnder(node);
    if (nodes.isEmpty) return false;
    final checked = nodes.where(_isChecked).length;
    if (checked == 0) return false;
    return checked == nodes.length ? true : null;
  }

  /// Centang atau lepas [node] beserta seluruh bawahannya yang bisa dipilih.
  /// Untuk grup tim, ini memilih semua anggota tim tersebut.
  void _toggleNode(FeedAudienceTreeNode node) {
    final select = _stateOf(node) != true;
    final current = [...widget.value.subtrees];

    // Grup tim dipilih utuh (team_id). Anggotanya tidak dikirim satu per satu, supaya server menyimpannya sebagai audience tim.
    if (node.isTeamGroup) {
      final teamId = node.teamGroupId;
      if (teamId == null) return;
      current.removeWhere((p) => p.salesTeamId == teamId || p.teamId == teamId);
      if (select) current.add(FeedSubtreePick(teamId: teamId));
      widget.onChanged(FeedAudienceSelection(type: FeedAudienceType.subtree, subtrees: current));
      return;
    }

    // Anggota dari tim yang dipilih utuh dilepas: tim diganti dengan anggota lain di tim itu satu per satu.
    final covering = _coveringTeam(node);
    if (covering != null && !select) {
      current.removeWhere((p) => p.key == covering.key);
      final group = _teamGroup(covering.teamId!);
      if (group != null) {
        for (final n in _selectableUnder(group)) {
          if (n.id == node.id) continue;
          final pick = FeedSubtreePick.fromNode(n);
          if (!current.any((p) => p.key == pick.key)) current.add(pick);
        }
      }
      widget.onChanged(FeedAudienceSelection(type: FeedAudienceType.subtree, subtrees: current));
      return;
    }

    final nodes = _selectableUnder(node);
    if (nodes.isEmpty) return;
    if (select) {
      final keys = current.map((p) => p.key).toSet();
      for (final n in nodes) {
        final pick = FeedSubtreePick.fromNode(n);
        if (keys.add(pick.key)) current.add(pick);
      }
    } else {
      final drop = {for (final n in nodes) FeedSubtreePick.fromNode(n).key};
      current.removeWhere((p) => drop.contains(p.key));
    }
    widget.onChanged(FeedAudienceSelection(type: FeedAudienceType.subtree, subtrees: current));
  }

  /// Node dicentang kalau sudah ada di pilihan. Data lama (satu sales_person_id tanpa daftar) ikut dicocokkan.
  bool _isChecked(FeedAudienceTreeNode node) {
    final v = widget.value;
    if (_coveringTeam(node) != null) return true;
    if (v.subtrees.isEmpty) return !node.isNonSales && v.salesPersonId == node.id;
    return v.subtrees.any((p) => p.matches(node));
  }

  /// Pilihan grup tim yang memuat [node] (anggota tim itu). Null kalau tidak ada.
  FeedSubtreePick? _coveringTeam(FeedAudienceTreeNode node) {
    // Node konteks (selectable = false, mis. saudara sekantor atasan) tidak ikut tercentang walau timnya dipilih utuh.
    if (node.isGroup || node.isNonSales || !node.selectable || node.teamId == null) return null;
    for (final p in widget.value.subtrees) {
      if (p.isTeam && p.teamId == node.teamId) return p;
    }
    return null;
  }

  /// Grup tim [teamId] di pohon. Null kalau tidak tampil.
  FeedAudienceTreeNode? _teamGroup(int teamId) {
    FeedAudienceTreeNode? found;
    void walk(FeedAudienceTreeNode n) {
      if (found != null) return;
      if (n.teamGroupId == teamId) {
        found = n;
        return;
      }
      for (final c in n.children) {
        walk(c);
      }
    }

    for (final g in _tree ?? const <FeedAudienceTreeNode>[]) {
      walk(g);
    }
    return found;
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.value.type;
    // Tipe lama ditampilkan sebagai opsi tambahan agar tetap kelihatan, tapi tidak bisa dipilih ulang.
    final options = [
      for (final t in FeedAudienceType.pickable)
        (value: t, label: t == FeedAudienceType.subtree ? 'Pilih tim / user' : t.label, icon: null),
      if (type.isLegacy) (value: type, label: '${type.label} (lama)', icon: null),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FeedSegmentedControl<FeedAudienceType>(
          selected: type,
          onChanged: _setType,
          options: options,
        ),
        const SizedBox(height: 10),
        ..._body(type),
      ],
    );
  }

  List<Widget> _body(FeedAudienceType type) {
    switch (type) {
      case FeedAudienceType.all:
        return [_hint('Tampil untuk semua user yang bisa melihat kiriman ini.')];
      case FeedAudienceType.subtree:
        return _subtreeList();
      case FeedAudienceType.team:
      case FeedAudienceType.user:
        return [
          _hint(
            'Audience ${type.label.toLowerCase()} ini dari data lama. Disimpan apa adanya. '
            'Pilih Semua atau Subtree untuk mengubahnya.',
          ),
        ];
    }
  }

  // ---- Subtree (checkbox, multi-pilih) ----

  List<Widget> _subtreeList() {
    final tree = _tree;
    if (_error != null && tree == null) return [_errorBox(_load)];
    if (tree == null) return [_spinner()];
    if (tree.isEmpty) return [_hint('Tidak ada subtree yang bisa dipilih.')];
    final count = widget.value.subtrees.length;
    // Kotak berbingkai supaya bagian subtree terlihat terpisah dari kontrol lain di formulir.
    return [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(grey4Color)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _panelHeader(count),
            if (_subtreeOpen) ...[
              _hint(count == 0 ? 'Centang satu atau lebih tim atau user.' : '$count dipilih.'),
              _listBox([for (final g in tree) ..._treeRows(g, 0)]),
            ],
          ],
        ),
      ),
    ];
  }

  /// Header panel subtree: tap untuk melipat/membuka. Menampilkan jumlah root yang dipilih.
  Widget _panelHeader(int count) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => _subtreeOpen = !_subtreeOpen),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            const Icon(Icons.account_tree_outlined, size: 18, color: Color(primaryColor)),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Pilih tim / user',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              count == 0 ? 'Belum dipilih' : '$count dipilih',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(count == 0 ? grey2Color : primaryColor),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              _subtreeOpen ? Icons.expand_less : Icons.expand_more,
              color: const Color(grey2Color),
            ),
          ],
        ),
      ),
    );
  }

  /// Grup tim (dan grup Non-sales) sebagai judul yang bisa dilipat. Node yang tidak `selectable` redup sebagai konteks.
  List<Widget> _treeRows(FeedAudienceTreeNode node, int depth) {
    final rows = <Widget>[];
    // Kunci lipat node sales: id yang sama bisa muncul di dua tim, jadi tim ikut dalam kunci.
    final foldKey = '${node.key}#${node.teamId}';
    if (node.isGroup) {
      final open = !_collapsedGroups.contains(node.key);
      rows.add(
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() {
            open ? _collapsedGroups.add(node.key) : _collapsedGroups.remove(node.key);
          }),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
            child: Row(
              children: [
                if (node.isTeamGroup ? node.selectable : _selectableUnder(node).isNotEmpty)
                  Checkbox(
                    tristate: true,
                    visualDensity: VisualDensity.compact,
                    value: _stateOf(node),
                    onChanged: (_) => _toggleNode(node),
                  ),
                Expanded(
                  child: Text(
                    node.name.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: Color(grey2Color),
                    ),
                  ),
                ),
                Icon(
                  open ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: const Color(grey2Color),
                ),
              ],
            ),
          ),
        ),
      );
      if (!open) return rows;
    } else {
      final enabled = node.selectable;
      final hasChildren = node.children.isNotEmpty;
      final open = !_collapsedGroups.contains(foldKey);
      rows.add(
        Opacity(
          opacity: enabled ? 1 : 0.45,
          child: Padding(
            padding: EdgeInsets.only(left: 14.0 * depth),
            child: CheckboxListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              controlAffinity: ListTileControlAffinity.leading,
              tristate: true,
              value: _stateOf(node),
              onChanged: enabled ? (_) => _toggleNode(node) : null,
              secondary: hasChildren ? _foldButton(open, foldKey) : null,
              title: Text(node.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
              subtitle: Text(
                node.isNonSales ? 'Non-sales' : (node.jabatan ?? ''),
                style: const TextStyle(fontSize: 12, color: Color(grey2Color)),
              ),
            ),
          ),
        ),
      );
    }
    // Node sales yang dilipat: bawahannya tidak ditampilkan.
    if (!node.isGroup && node.children.isNotEmpty && _collapsedGroups.contains(foldKey)) {
      return rows;
    }
    final childDepth = node.isGroup ? depth : depth + 1;
    for (final c in node.children) {
      rows.addAll(_treeRows(c, childDepth));
    }
    return rows;
  }

  /// Tombol buka/tutup bawahan. Terbuka secara default, sama seperti grup tim.
  Widget _foldButton(bool open, String foldKey) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => setState(() {
        open ? _collapsedGroups.add(foldKey) : _collapsedGroups.remove(foldKey);
      }),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(
          open ? Icons.expand_less : Icons.expand_more,
          size: 18,
          color: const Color(grey2Color),
        ),
      ),
    );
  }

  // ---- Bagian bersama ----

  /// Daftar dengan tinggi maksimal supaya formulir tetap bisa digulir.
  Widget _listBox(List<Widget> children) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 260),
      child: SingleChildScrollView(child: Column(children: children)),
    );
  }

  Widget _spinner() => const Padding(
    padding: EdgeInsets.all(12),
    child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
  );

  Widget _hint(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Text(text, style: const TextStyle(fontSize: 12.5, color: Color(grey2Color))),
  );

  Widget _errorBox(VoidCallback retry) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(_error ?? '', style: const TextStyle(fontSize: 12.5, color: Color(redColor))),
      TextButton(onPressed: retry, child: const Text('Coba lagi')),
    ],
  );
}

/// Picker posting atas nama: pilih satu user dari `audience/users`. Null = penulis diri sendiri.
class FeedPostAsPicker extends StatefulWidget {
  final FeedAudienceOption? value;
  final ValueChanged<FeedAudienceOption?> onChanged;

  const FeedPostAsPicker({super.key, required this.value, required this.onChanged});

  @override
  State<FeedPostAsPicker> createState() => _FeedPostAsPickerState();
}

class _FeedPostAsPickerState extends State<FeedPostAsPicker> {
  List<FeedAudienceOption> _users = const [];
  bool _loading = false;
  String? _error;

  // Hidup selama picker ada (bukan per sheet), supaya tidak dibuang saat sheet masih animasi tutup.
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Daftar user untuk dropdown. Gagal dimuat = pesan error + tombol coba lagi.
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await FeedAudienceLookup.instance.users(postedAs: true);
    if (!mounted) return;
    setState(() {
      _loading = false;
      r.fold<void>((e) => _error = e.message, (v) => _users = v);
    });
  }

  /// Daftar pilihan: hanya user yang diizinkan server (lingkungan user yang login + PostAsMe).
  /// Pilihan tersimpan yang sudah di luar lingkungan tidak ditambahkan lagi, supaya tidak bisa dipilih ulang.
  List<FeedAudienceOption> _options() => _users;

  /// Kartu seperti pemilih Tipe post: ikon, label kecil, nama terpilih, dan "Ganti". Ketuk = buka daftar user.
  @override
  Widget build(BuildContext context) {
    final chosen = widget.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openPicker(context),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(whiteColor),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(primaryColor), width: 1),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(primaryColor).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.person_outline,
                    size: 20,
                    color: Color(primaryColor),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Posting atas nama',
                        style: TextStyle(fontSize: 11, color: Color(grey2Color)),
                      ),
                      Text(
                        chosen?.name ?? 'Diri sendiri',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(primaryColor),
                        ),
                      ),
                    ],
                  ),
                ),
                const Text(
                  'Ganti',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(primaryColor),
                  ),
                ),
                const Icon(Icons.expand_more, size: 18, color: Color(primaryColor)),
              ],
            ),
          ),
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'Memuat daftar user…',
              style: TextStyle(fontSize: 12, color: Color(grey2Color)),
            ),
          ),
        if (_error != null)
          Row(
            children: [
              Expanded(
                child: Text(
                  '$_error',
                  style: const TextStyle(fontSize: 12.5, color: Color(redColor)),
                ),
              ),
              TextButton(onPressed: _load, child: const Text('Muat ulang')),
            ],
          ),
      ],
    );
  }

  /// Bottom sheet daftar user. Diri sendiri di atas, lalu user dari server. Sheet ikut diperbarui saat memuat ulang.
  void _openPicker(BuildContext context) {
    final chosen = widget.value;
    _searchCtrl.clear();
    var query = '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(whiteColor),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) {
          Future<void> reload() async {
            await _load();
            if (sheetContext.mounted) setSheet(() {});
          }

          final visible = _filtered(_options(), query);
          return SafeArea(
            child: Padding(
              // Naik mengikuti keyboard saat kolom cari aktif.
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                20 + MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'PILIH USER',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: Color(grey2Color),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchCtrl,
                    autofocus: false,
                    style: const TextStyle(fontSize: 13.5),
                    decoration: feedInputDecoration(hintText: 'Cari user…'),
                    onChanged: (v) => setSheet(() => query = v),
                  ),
                  const SizedBox(height: 8),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Memuat daftar user…',
                        style: TextStyle(fontSize: 12.5, color: Color(grey2Color)),
                      ),
                    ),
                  if (_error != null)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$_error',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(redColor),
                            ),
                          ),
                        ),
                        TextButton(onPressed: reload, child: const Text('Coba lagi')),
                      ],
                    ),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        ListTile(
                          leading: const Icon(Icons.person, color: Color(primaryColor)),
                          title: const Text('Diri sendiri'),
                          trailing: chosen == null
                              ? const Icon(Icons.check_circle, color: Color(primaryColor))
                              : null,
                          onTap: () {
                            Navigator.pop(sheetContext);
                            widget.onChanged(null);
                          },
                        ),
                        if (!_loading && visible.isEmpty && query.trim().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              'User "${query.trim()}" tidak ditemukan.',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(grey2Color),
                              ),
                            ),
                          ),
                        for (final u in visible)
                          ListTile(
                            title: Text(u.name, overflow: TextOverflow.ellipsis),
                            trailing: chosen?.id == u.id
                                ? const Icon(Icons.check_circle, color: Color(primaryColor))
                                : null,
                            onTap: () {
                              Navigator.pop(sheetContext);
                              widget.onChanged(u);
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// User yang namanya memuat teks cari (tanpa beda huruf besar/kecil). Kosong = semua.
  List<FeedAudienceOption> _filtered(List<FeedAudienceOption> list, String q) {
    final k = q.trim().toLowerCase();
    if (k.isEmpty) return list;
    return list.where((u) => u.name.toLowerCase().contains(k)).toList();
  }
}
