import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_author_entity.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_avatar.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_cached_image.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_media_skeleton.dart';

const _bulanSingkat = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String _tanggal(DateTime d) => '${d.day} ${_bulanSingkat[d.month - 1]} ${d.year}';

/// Detail pemenang author (dibuka dari badge Winner). Menampilkan gambar kategori, program, peringkat,
/// periode, dan status, dengan tombol menuju profil.
Future<void> showFeedWinnerSheet(BuildContext context, FeedAuthorEntity author) {
  final winner = author.winner;
  if (winner == null) return Future.value();
  return showModalBottomSheet<void>(
    context: context,
    // Tinggi mengikuti isi (sampai batas layar) dan bisa digulir kalau tidak muat.
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      final rank = winner.rank.trim();
      final start = winner.periodStart;
      final end = winner.periodEnd;
      final periode = start != null && end != null
          ? '${_tanggal(start)} – ${_tanggal(end)}'
          : (start != null ? 'Mulai ${_tanggal(start)}' : '');
      final imageUrl = (winner.mediaThumbUrl ?? winner.mediaUrl) ?? '';

      return SafeArea(
        child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  FeedAvatar(
                    name: author.name,
                    initials: author.initials,
                    photoUrl: author.photoUrl,
                    size: 44,
                    showWinnerBadge: winner.active,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          author.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          winner.active ? 'Pemenang aktif' : 'Pemenang (tidak aktif)',
                          style: TextStyle(
                            fontSize: 12,
                            color: winner.active ? const Color(primaryColor) : const Color(grey2Color),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: FeedCachedImage(
                      url: imageUrl,
                      fit: BoxFit.cover,
                      placeholder: const FeedMediaSkeleton(),
                      errorWidget: const _CategoryPlaceholder(),
                    ),
                  ),
                )
              else
                const _CategoryPlaceholder(),
              const SizedBox(height: 16),
              Text(
                winner.category.isEmpty ? 'Pemenang' : winner.category,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Color(primaryColor),
                ),
              ),
              if (winner.program.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  winner.program,
                  style: const TextStyle(fontSize: 14, color: Color(grey2Color)),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (rank.isNotEmpty) _chip(Icons.emoji_events_rounded, '#$rank', highlight: true),
                  if (periode.isNotEmpty) _chip(Icons.calendar_month_outlined, periode),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.person_outline_rounded, size: 18),
                  label: const Text('Lihat profil'),
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    context.pushNamed(
                      'marketingFeedProfile',
                      queryParameters: {'user_id': author.id.toString()},
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        ),
      );
    },
  );
}

Widget _chip(IconData icon, String label, {bool highlight = false}) {
  final color = highlight ? const Color(0xFF7A4F00) : const Color(primaryColor);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: highlight
          ? const Color(0xFFFFD766).withValues(alpha: 0.25)
          : const Color(primaryColor).withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(
        color: highlight
            ? const Color(0xFFE0A800).withValues(alpha: 0.6)
            : const Color(primaryColor).withValues(alpha: 0.2),
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
        ),
      ],
    ),
  );
}

class _CategoryPlaceholder extends StatelessWidget {
  const _CategoryPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 120,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: const LinearGradient(
          colors: [Color(secondaryColor), Color(background2Color)],
        ),
      ),
      child: const Center(
        child: Icon(Icons.emoji_events_rounded, size: 48, color: Color(orangeAccentColor)),
      ),
    );
  }
}
