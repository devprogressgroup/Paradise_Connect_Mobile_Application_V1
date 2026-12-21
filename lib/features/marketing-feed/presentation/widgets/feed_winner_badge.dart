import 'package:flutter/material.dart';

/// Penanda pemenang (ring emas di avatar dan pill Winner). Sementara tampil untuk semua author/kartu.
const bool kShowWinnerBadges = true;

/// Badge "Winner" berwarna emas dengan ikon piala (dipakai di feed dan Wall of Fame).
class FeedWinnerBadge extends StatelessWidget {
  /// Dipanggil saat badge ditap (mis. membuka detail winner). Null = tidak bisa ditap.
  final VoidCallback? onTap;

  const FeedWinnerBadge({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.fromLTRB(7, 2, 9, 2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF4C2), Color(0xFFFFD766)],
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE0A800), width: 1),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.emoji_events_rounded, size: 13, color: Color(0xFFB07A00)),
          SizedBox(width: 4),
          Text(
            'Winner',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Color(0xFF7A4F00),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return pill;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: pill,
    );
  }
}
