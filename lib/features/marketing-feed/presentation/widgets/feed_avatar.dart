import 'package:flutter/material.dart';
import 'package:progress_group/core/constants/assets.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/core/network/auth_token_cache.dart';
import 'package:progress_group/core/utils/helpers/initial_name_helper.dart';

const _avatarPalette = [
  purpleColor,
  orangeAccentColor,
  secondaryColor,
  greenMaterialColor,
  redAccentColor,
  infoColor,
  feedPinkColor,
];

/// Avatar foto kalau ada, selain itu inisial di atas warna yang selalu sama untuk nama yang sama.
/// [radius] null = bulat penuh.
class FeedAvatar extends StatelessWidget {
  final String name;
  final String? initials;
  final String? photoUrl;
  final bool isModerator;
  final double size;
  final double? radius;

  /// Ring emas dan ikon pemenang di pojok kanan bawah (seperti avatar juara).
  final bool showWinnerBadge;

  const FeedAvatar({
    super.key,
    required this.name,
    this.initials,
    this.photoUrl,
    this.isModerator = false,
    this.size = 38,
    this.radius,
    this.showWinnerBadge = false,
  });

  Color get _color {
    if (isModerator) return const Color(primaryColor);
    final seed = name.codeUnits.fold(0, (sum, c) => sum + c);
    return Color(_avatarPalette[seed % _avatarPalette.length]);
  }

  BorderRadius get _borderRadius => BorderRadius.circular(radius ?? size / 2);

  @override
  Widget build(BuildContext context) {
    final avatar = _buildAvatar();
    if (!showWinnerBadge) return avatar;
    final badge = size * 0.5;
    return SizedBox(
      width: size + 6,
      height: size + 6,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                border: Border.fromBorderSide(
                  BorderSide(color: Color(amberMaterialColor), width: 2),
                ),
              ),
              child: avatar,
            ),
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Image.asset(icWinner, width: badge, height: badge),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar() {
    final displayText = (initials != null && initials!.isNotEmpty)
        ? initials!
        : getInitials(name);

    final initialsWidget = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: _color, borderRadius: _borderRadius),
      child: Text(
        displayText,
        style: TextStyle(
          color: const Color(whiteColor),
          fontWeight: FontWeight.w800,
          fontSize: size * 0.34,
        ),
      ),
    );

    final url = photoUrl;
    if (url == null || url.isEmpty) return initialsWidget;

    return ClipRRect(
      borderRadius: _borderRadius,
      child: Image.network(
        url,
        headers: AuthTokenCache.getAuthHeadersFor(url),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, error, __) {
          // Foto gagal dimuat (misalnya diblokir CORS di web): tampilkan inisial dan catat penyebabnya.
          debugPrint('FeedAvatar gagal memuat foto $url: $error');
          return initialsWidget;
        },
      ),
    );
  }
}
