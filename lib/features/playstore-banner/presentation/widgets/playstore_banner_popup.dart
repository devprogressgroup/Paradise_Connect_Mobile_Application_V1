import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:progress_group/core/utils/web_debug_util.dart' as web_debug;
import 'package:progress_group/features/playstore-banner/domain/entities/playstore_banner_entity.dart';
import 'package:progress_group/features/playstore-banner/presentation/state/playstore_banner_cubit.dart';
import 'package:url_launcher/url_launcher.dart';

/// Popup banner Play Store / profile di menu Home. Tidak menampilkan apa pun di layar;
/// hanya memuat banner sekali (lewat [PlaystoreBannerCubit]) lalu membuka popup saat data siap.
/// Popup tidak muncul kalau server bilang show = false, gambar gagal dimuat, atau pemuatan gagal.
class PlaystoreBannerPopup extends StatefulWidget {
  const PlaystoreBannerPopup({super.key});

  @override
  State<PlaystoreBannerPopup> createState() => _PlaystoreBannerPopupState();
}

class _PlaystoreBannerPopupState extends State<PlaystoreBannerPopup> {
  @override
  void initState() {
    super.initState();
    context.read<PlaystoreBannerCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<PlaystoreBannerCubit, PlaystoreBannerState>(
      listenWhen: (prev, curr) =>
          prev.status != PlaystoreBannerStatus.loaded &&
          curr.status == PlaystoreBannerStatus.loaded &&
          curr.banner.show,
      listener: (context, state) => _showPopup(context, state.banner),
      child: const SizedBox.shrink(),
    );
  }

  /// Muat gambar dulu supaya popup tidak tampil dengan area kosong. Kalau gagal, popup dibatalkan.
  Future<void> _showPopup(BuildContext context, PlaystoreBannerEntity banner) async {
    final imageUrl = banner.imageUrl;
    if (imageUrl == null) return;
    final image = CachedNetworkImageProvider(imageUrl);
    var loadFailed = false;
    // precacheImage tidak melempar error saat gagal (selesai normal lalu melapor), jadi pakai onError.
    await precacheImage(
      image,
      context,
      onError: (e, _) {
        loadFailed = true;
        web_debug.logDebugError('[PlaystoreBanner] gagal memuat gambar: $e');
      },
    );
    if (loadFailed || !context.mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => _PlaystoreBannerDialog(
        image: image,
        onTap: () {
          // Tutup popup dulu, lalu jalankan aksi sesuai action dari server.
          Navigator.of(dialogContext).pop();
          _onAction(context, banner);
        },
        onClose: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }

  Future<void> _onAction(BuildContext context, PlaystoreBannerEntity banner) async {
    if (banner.opensProfile) {
      context.push('/profile');
      return;
    }
    if (!banner.opensPlaystore) return;
    final url = banner.playstoreUrl;
    if (url == null) {
      web_debug.logDebugError('[PlaystoreBanner] playstore_url kosong dari server');
      return;
    }
    final opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak bisa membuka Play Store.')),
      );
    }
  }
}

class _PlaystoreBannerDialog extends StatelessWidget {
  final ImageProvider image;
  final VoidCallback onTap;
  final VoidCallback onClose;

  const _PlaystoreBannerDialog({
    required this.image,
    required this.onTap,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(16),
      child: Stack(
        alignment: Alignment.topRight,
        children: [
          GestureDetector(
            onTap: onTap,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image(
                image: image,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: Colors.black54,
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.close, size: 18, color: Colors.white),
                onPressed: onClose,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
