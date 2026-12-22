import 'package:flutter/material.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_audience_entity.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/feed_audience/feed_audience_lookup.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_compose_fields.dart';

/// Picker audience kiriman dan kartu Wall of Fame: jenis (semua / tim / subtree / user), lalu pilihan sesuai jenis.
/// Sumber pilihan dari `audience/*`. Error server ditampilkan dengan tombol coba lagi.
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
  List<FeedAudienceOption>? _teams;
  List<FeedAudienceTreeNode>? _tree;
  List<FeedAudienceOption>? _users;
  String? _error;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant FeedAudiencePicker old) {
    super.didUpdateWidget(old);
    // Ganti township atau jenis: daftar lama tidak berlaku lagi, muat ulang.
    if (old.townshipId != widget.townshipId ||
        old.value.type != widget.value.type) {
      _teams = null;
      _tree = null;
      _users = null;
      _load();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final type = widget.value.type;
    if (type == FeedAudienceType.all) return;
    final township = widget.townshipId;
    // Bisa dipanggil dari didUpdateWidget (fase build): tanpa setState sebelum await.
    _error = null;

    if (type == FeedAudienceType.team) {
      final r = await FeedAudienceLookup.instance.teams(townshipId: township);
      if (!mounted) return;
      setState(() {
        r.fold<void>((e) => _error = e.message, (v) => _teams = v);
      });
    } else if (type == FeedAudienceType.subtree) {
      final r = await FeedAudienceLookup.instance.subtreeRoots(townshipId: township);
      if (!mounted) return;
      setState(() {
        r.fold<void>((e) => _error = e.message, (v) => _tree = v);
      });
    } else {
      await _loadUsers(_searchCtrl.text);
    }
  }

  Future<void> _loadUsers(String q) async {
    final query = q.trim();
    _error = null;
    final r = await FeedAudienceLookup.instance.users(
      townshipId: widget.townshipId,
      q: query.isEmpty ? null : query,
    );
    if (!mounted) return;
    setState(() {
      r.fold<void>((e) => _error = e.message, (v) => _users = v);
    });
  }

  void _toggleUser(FeedAudienceOption u) {
    final current = [...widget.value.users];
    final index = current.indexWhere((x) => x.id == u.id);
    if (index >= 0) {
      current.removeAt(index);
    } else {
      current.add(u);
    }
    widget.onChanged(FeedAudienceSelection(type: FeedAudienceType.user, users: current));
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.value.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FeedSegmentedControl<FeedAudienceType>(
          selected: type,
          onChanged: (t) => widget.onChanged(FeedAudienceSelection(type: t)),
          options: [
            for (final t in FeedAudienceType.values)
              (value: t, label: t.label, icon: null),
          ],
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
      case FeedAudienceType.team:
        return _teamList();
      case FeedAudienceType.subtree:
        return _subtreeList();
      case FeedAudienceType.user:
        return _userPicker();
    }
  }

  // ---- Tim ----

  List<Widget> _teamList() {
    final teams = _teams;
    if (_error != null && teams == null) return [_errorBox(_load)];
    if (teams == null) return [_spinner()];
    if (teams.isEmpty) return [_hint('Belum ada tim yang bisa dipilih.')];
    return [
      _listBox([
        for (final t in teams)
          _pickTile(
            title: t.name,
            selected: widget.value.salesTeamId == t.id,
            onTap: () => widget.onChanged(
              FeedAudienceSelection(type: FeedAudienceType.team, salesTeamId: t.id),
            ),
          ),
      ]),
    ];
  }

  // ---- Subtree ----

  List<Widget> _subtreeList() {
    final tree = _tree;
    if (_error != null && tree == null) return [_errorBox(_load)];
    if (tree == null) return [_spinner()];
    if (tree.isEmpty) return [_hint('Tidak ada subtree yang bisa dipilih.')];
    return [
      _listBox([for (final g in tree) ..._treeRows(g, 0)]),
    ];
  }

  /// Grup tim sebagai judul (tidak bisa dipilih). Node sales yang tidak `selectable` redup sebagai konteks.
  List<Widget> _treeRows(FeedAudienceTreeNode node, int depth) {
    final rows = <Widget>[];
    if (node.isGroup) {
      rows.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
          child: Text(
            node.name.toUpperCase(),
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: Color(grey2Color),
            ),
          ),
        ),
      );
    } else {
      final id = node.id;
      final enabled = node.selectable && id != null;
      rows.add(
        Opacity(
          opacity: enabled ? 1 : 0.45,
          child: Padding(
            padding: EdgeInsets.only(left: 14.0 * depth),
            child: _pickTile(
              title: node.name,
              subtitle: node.jabatan,
              selected: id != null && widget.value.salesPersonId == id,
              onTap: enabled
                  ? () => widget.onChanged(
                      FeedAudienceSelection(
                        type: FeedAudienceType.subtree,
                        salesPersonId: id,
                      ),
                    )
                  : null,
            ),
          ),
        ),
      );
    }
    final childDepth = node.isGroup ? depth : depth + 1;
    for (final c in node.children) {
      rows.addAll(_treeRows(c, childDepth));
    }
    return rows;
  }

  // ---- User ----

  List<Widget> _userPicker() {
    final chosen = widget.value.users;
    final users = _users;
    return [
      if (chosen.isNotEmpty) ...[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final u in chosen)
              InputChip(
                label: Text(u.name, style: const TextStyle(fontSize: 12)),
                onDeleted: () => _toggleUser(u),
              ),
          ],
        ),
        const SizedBox(height: 8),
      ],
      TextField(
        controller: _searchCtrl,
        style: const TextStyle(fontSize: 13.5),
        decoration: feedInputDecoration(hintText: 'Cari user…'),
        onSubmitted: _loadUsers,
      ),
      const SizedBox(height: 8),
      if (_error != null && users == null)
        _errorBox(() => _loadUsers(_searchCtrl.text))
      else if (users == null)
        _spinner()
      else if (users.isEmpty)
        _hint('User tidak ditemukan.')
      else
        _listBox([
          for (final u in users)
            CheckboxListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              controlAffinity: ListTileControlAffinity.leading,
              value: chosen.any((x) => x.id == u.id),
              title: Text(u.name, style: const TextStyle(fontSize: 13.5)),
              subtitle: u.salesPersonId == 0
                  ? const Text('Non-sales', style: TextStyle(fontSize: 11.5))
                  : null,
              onChanged: (_) => _toggleUser(u),
            ),
        ]),
    ];
  }

  // ---- Bagian bersama ----

  Widget _pickTile({
    required String title,
    String? subtitle,
    required bool selected,
    VoidCallback? onTap,
  }) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      title: Text(
        title,
        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
      subtitle: (subtitle ?? '').isEmpty
          ? null
          : Text(subtitle!, style: const TextStyle(fontSize: 12, color: Color(grey2Color))),
      trailing: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_off,
        size: 20,
        color: Color(selected ? primaryColor : grey2Color),
      ),
      onTap: onTap,
    );
  }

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

  /// Daftar pilihan: user dari server, ditambah pilihan tersimpan (dari data edit) kalau belum ada di daftar.
  List<FeedAudienceOption> _options() {
    final chosen = widget.value;
    if (chosen == null || _users.any((u) => u.id == chosen.id)) return _users;
    return [chosen, ..._users];
  }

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
