import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/core/utils/widget/shimmer_loading.dart';
import 'package:progress_group/core/network/auth_token_cache.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_list_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_search_entity.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/feed_search/feed_search_cubit.dart';

/// Pencarian Marketing Feed gaya Facebook: kolom cari di atas, tab Semua / Postingan / Orang di bawahnya.
class FeedSearchPage extends StatefulWidget {
  const FeedSearchPage({super.key});

  @override
  State<FeedSearchPage> createState() => _FeedSearchPageState();
}

class _FeedSearchPageState extends State<FeedSearchPage> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => context.read<FeedSearchCubit>().search(_controller.text);

  void _selectTab(int index) =>
      context.read<FeedSearchCubit>().selectTab(FeedSearchTab.values[index]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: DefaultTabController(
          length: FeedSearchTab.values.length,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 12, 0),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => context.canPop() ? context.pop() : context.go('/'),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _submit(),
                        // Teks dihapus: kembali ke keadaan awal, hasil lama tidak tertahan.
                        onChanged: (v) {
                          if (v.trim().isEmpty) _submit();
                        },
                        decoration: InputDecoration(
                          hintText: 'Cari postingan atau orang',
                          hintStyle: const TextStyle(fontSize: 14, color: Color(grey2Color)),
                          prefixIcon: const Icon(Icons.search, size: 20, color: Color(grey2Color)),
                          filled: true,
                          fillColor: const Color(grey10Color),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              BlocBuilder<FeedSearchCubit, FeedSearchState>(
                buildWhen: (a, b) => a.tab != b.tab,
                builder: (context, state) => TabBar(
                  onTap: _selectTab,
                  labelColor: const Color(primaryColor),
                  unselectedLabelColor: const Color(grey2Color),
                  indicatorColor: const Color(primaryColor),
                  labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  unselectedLabelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  tabs: [for (final t in FeedSearchTab.values) Tab(text: t.label)],
                ),
              ),
              const Divider(height: 1, color: Color(grey10Color)),
              Expanded(
                child: BlocBuilder<FeedSearchCubit, FeedSearchState>(
                  builder: (context, state) {
                    switch (state.status) {
                      case FeedSearchStatus.initial:
                        return const _Hint('Ketik kata kunci lalu tekan cari.');
                      case FeedSearchStatus.loading:
                        return buildPostFeedShimmer();
                      case FeedSearchStatus.error:
                        return _Hint(state.errorMessage ?? 'Gagal mencari.');
                      case FeedSearchStatus.loaded:
                        return _buildResults(state);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResults(FeedSearchState state) {
    if (state.isEmptyResult) {
      final what = state.tab == FeedSearchTab.people ? 'orang' : 'kiriman';
      return _Hint('Tidak ada $what yang cocok dengan "${state.query}".');
    }

    if (state.tab == FeedSearchTab.people) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          for (final person in state.people) ...[
            _PersonTile(person: person),
            const Divider(height: 1, color: Color(grey10Color)),
          ],
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (state.people.isNotEmpty) ...[
          const Text(
            'Orang',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(grey2Color),
            ),
          ),
          const SizedBox(height: 8),
          for (final person in state.people) ...[
            _PersonTile(person: person),
            const Divider(height: 1, color: Color(grey10Color)),
          ],
          const SizedBox(height: 8),
        ],
        if (state.fame.isNotEmpty || state.items.isNotEmpty) ...[
          const Text(
            'Postingan',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(grey2Color),
            ),
          ),
          const SizedBox(height: 8),
        ],
        for (final card in state.fame) ...[
          _FameResultTile(card: card),
          const Divider(height: 16, color: Color(grey10Color)),
        ],
        for (final post in state.items) ...[
          _ResultTile(post: post),
          const Divider(height: 16, color: Color(grey10Color)),
        ],
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  final String text;

  const _Hint(this.text);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(grey2Color)),
        ),
      ),
    );
  }
}

/// Satu orang di tab "Orang". Tap membuka profil orang itu.
class _PersonTile extends StatelessWidget {
  final FeedSearchPersonEntity person;

  const _PersonTile({required this.person});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => context.pushNamed(
        'marketingFeedProfile',
        queryParameters: {'user_id': '${person.id}'},
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            _PersonAvatar(person: person),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.name.isEmpty ? '(tanpa nama)' : person.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    person.postCount == 0 ? 'Belum ada kiriman' : '${person.postCount} kiriman',
                    style: const TextStyle(fontSize: 12, color: Color(grey2Color)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonAvatar extends StatelessWidget {
  final FeedSearchPersonEntity person;

  const _PersonAvatar({required this.person});

  @override
  Widget build(BuildContext context) {
    final photo = person.photoUrl ?? '';
    final initials = person.initials.isNotEmpty
        ? person.initials
        : (person.name.isNotEmpty ? person.name.substring(0, 1).toUpperCase() : '?');
    final fallback = Container(
      color: const Color(grey10Color),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: Color(primaryColor),
        ),
      ),
    );

    return ClipOval(
      child: SizedBox(
        width: 48,
        height: 48,
        child: photo.isEmpty
            ? fallback
            : Image.network(
                photo,
                headers: AuthTokenCache.getAuthHeadersFor(photo),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              ),
      ),
    );
  }
}

/// Hasil pencarian untuk kartu Wall of Fame. Tap membuka Home dan menyorot kartu itu.
class _FameResultTile extends StatelessWidget {
  final FameListCardEntity card;

  const _FameResultTile({required this.card});

  @override
  Widget build(BuildContext context) {
    final title = card.program.trim().isNotEmpty ? card.program : card.kategori;
    final sub = [card.kategori, if (card.periode != null && card.periode!.isNotEmpty) card.periode!].join(' · ');
    // Thumbnail gambar dari backend. Tanpa thumbnail (atau video), pakai piala; URL asli tidak dimuat di sini.
    final thumb = (card.mediaThumbUrl ?? '').isNotEmpty ? card.mediaThumbUrl : null;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => context.pushNamed('marketingFeedDetail', extra: card),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 64,
              height: 64,
              child: thumb != null
                  ? Image.network(
                      thumb,
                      headers: AuthTokenCache.getAuthHeadersFor(thumb),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _trophy(),
                    )
                  : _trophy(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.isEmpty ? '(tanpa judul)' : title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Color(grey2Color)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _trophy() => Container(
    color: const Color(grey10Color),
    alignment: Alignment.center,
    child: const Icon(Icons.emoji_events, color: Color(orangeAccentColor)),
  );
}

class _ResultTile extends StatelessWidget {
  final FeedPostEntity post;

  const _ResultTile({required this.post});

  @override
  Widget build(BuildContext context) {
    final link = post.link;
    final linkTitle = link?.title.trim() ?? '';
    final title = linkTitle.isNotEmpty ? linkTitle : post.text;
    final channel = link?.channel ?? '';
    // Thumbnail kecil dari backend; kalau belum ada, URL asli.
    final media = post.media.isNotEmpty ? post.media.first : null;
    final thumb = media != null && !media.isVideo
        ? ((media.thumbUrl ?? '').isNotEmpty ? media.thumbUrl : media.url)
        : null;
    final by = [post.author.name, if (channel.isNotEmpty) channel].join(' · ');

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => context.pushNamed(
        'marketingFeedDetail',
        queryParameters: {'feed_post_id': '${post.id}'},
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 64,
              height: 64,
              child: thumb != null
                  ? Image.network(
                      thumb,
                      headers: AuthTokenCache.getAuthHeadersFor(thumb),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _placeholder(),
                    )
                  : _placeholder(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.isEmpty ? '(tanpa judul)' : title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  by,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(grey2Color),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _placeholder() => Container(
    color: const Color(grey10Color),
    alignment: Alignment.center,
    child: const Icon(Icons.article_outlined, color: Color(grey2Color)),
  );
}
