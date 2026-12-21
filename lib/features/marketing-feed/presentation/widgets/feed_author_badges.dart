import 'package:flutter/material.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_winner_badge.dart';

/// Baris badge di bawah nama author: pill jabatan (dari backend, hanya jika tidak kosong) dan badge Winner.
/// Dipakai bersama di kartu feed, halaman YouTube, fame, dan daftar kelola supaya tampilannya sama.
/// [onDark] = latar gelap (Wall of Fame), pill memakai warna putih transparan.
class FeedAuthorBadgeRow extends StatelessWidget {
  final String? badge;
  final bool onDark;
  /// false = sembunyikan pill Winner (jabatan tetap tampil).
  final bool showWinner;
  /// Dipanggil saat pill Winner ditap (mis. membuka detail winner).
  final VoidCallback? onWinnerTap;

  const FeedAuthorBadgeRow({
    super.key,
    this.badge,
    this.onDark = false,
    this.showWinner = true,
    this.onWinnerTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = (badge ?? '').trim();
    final winner = showWinner && kShowWinnerBadges;
    if (label.isEmpty && !winner) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (label.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: onDark
                  ? const Color(whiteColor).withValues(alpha: 0.15)
                  : const Color(primaryColor).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(onDark ? whiteColor : primaryColor),
              ),
            ),
          ),
        if (winner) FeedWinnerBadge(onTap: onWinnerTap),
      ],
      ),
    );
  }
}
