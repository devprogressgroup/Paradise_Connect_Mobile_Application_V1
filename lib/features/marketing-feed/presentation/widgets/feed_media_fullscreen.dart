import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/core/network/auth_token_cache.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_youtube_player.dart';
import 'package:video_player/video_player.dart';

/// Layar penuh media feed (gaya Facebook): latar hitam, geser ke samping untuk media berikutnya,
/// cubit dua kali / cubit-zoom untuk foto, tap untuk menyembunyikan kontrol, dan tombol tutup.
/// Video memakai kontrol sendiri (putar/jeda, geser progres, suara). YouTube diputar dalam
/// mode landscape di HP.
Future<void> openFeedMediaFullscreen(
  BuildContext context, {
  required List<FeedMediaEntity> media,
  int initialIndex = 0,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _FeedMediaFullscreenPage(media: media, initialIndex: initialIndex),
    ),
  );
}

/// Buka video YouTube layar penuh (landscape). Halaman asal ikut ter-pause karena tertutup route ini.
Future<void> openFeedYoutubeFullscreen(BuildContext context, String videoId) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _FeedYoutubeFullscreenPage(videoId: videoId),
    ),
  );
}

/// Tombol kecil di pojok media untuk membuka layar penuh.
class FeedFullscreenButton extends StatelessWidget {
  final VoidCallback onTap;

  const FeedFullscreenButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black54,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(6),
          child: Icon(Icons.fullscreen_rounded, color: Colors.white, size: 18),
        ),
      ),
    );
  }
}

/// Header Authorization untuk URL video/foto yang belum bertanda tangan (sama seperti di kartu).
Map<String, String> _mediaHeaders(String url) {
  final uri = Uri.parse(url);
  final signed = uri.queryParameters.keys.any((k) {
    final key = k.toLowerCase();
    return key.contains('signature') || key == 'sig' || key.startsWith('x-amz-');
  });
  return signed ? const {} : AuthTokenCache.getAuthHeadersFor(url);
}

class _FeedMediaFullscreenPage extends StatefulWidget {
  final List<FeedMediaEntity> media;
  final int initialIndex;

  const _FeedMediaFullscreenPage({required this.media, required this.initialIndex});

  @override
  State<_FeedMediaFullscreenPage> createState() => _FeedMediaFullscreenPageState();
}

class _FeedMediaFullscreenPageState extends State<_FeedMediaFullscreenPage> {
  late final PageController _pageController;
  late int _page;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    _page = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _toggleControls() => setState(() => _showControls = !_showControls);

  Widget _slide(FeedMediaEntity m, bool active) {
    final url = m.url;
    if (m.isVideo) {
      if (url != null && url.isNotEmpty) {
        return _FeedVideoSlide(
          url: url,
          active: active,
          showControls: _showControls,
          onTap: _toggleControls,
        );
      }
      return _fallback();
    }

    final bytes = m.bytes;
    final Widget? image = bytes != null
        ? Image.memory(bytes, fit: BoxFit.contain)
        : (url != null && url.isNotEmpty)
        ? Image.network(
            url,
            headers: _mediaHeaders(url),
            fit: BoxFit.contain,
            loadingBuilder: (_, child, progress) => progress == null
                ? child
                : const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
            errorBuilder: (_, __, ___) => _fallback(),
          )
        : null;
    if (image == null) return _fallback();
    return _ZoomableImage(onTap: _toggleControls, child: image);
  }

  Widget _fallback() => const Center(
    child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
  );

  @override
  Widget build(BuildContext context) {
    final media = widget.media;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: media.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => _slide(media[i], i == _page),
          ),
          AnimatedOpacity(
            opacity: _showControls ? 1 : 0,
            duration: const Duration(milliseconds: 150),
            child: IgnorePointer(
              ignoring: !_showControls,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Tutup',
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const Spacer(),
                      if (media.length > 1)
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: Text(
                            '${_page + 1}/${media.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Foto yang bisa di-zoom: cubit dua kali untuk memperbesar di titik tap (cubit lagi untuk kembali),
/// cubit dua jari untuk zoom bebas. Tap tunggal menyembunyikan/menampilkan kontrol.
class _ZoomableImage extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;

  const _ZoomableImage({required this.child, required this.onTap});

  @override
  State<_ZoomableImage> createState() => _ZoomableImageState();
}

class _ZoomableImageState extends State<_ZoomableImage> {
  static const _doubleTapScale = 2.5;

  final _transform = TransformationController();
  TapDownDetails? _doubleTapDetails;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _onDoubleTap() {
    final isZoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    if (isZoomed) {
      _transform.value = Matrix4.identity();
      return;
    }
    final p = _doubleTapDetails?.localPosition ?? Offset.zero;
    // Titik yang di-tap tetap di tempatnya setelah diperbesar.
    final dx = p.dx * (1 - _doubleTapScale);
    final dy = p.dy * (1 - _doubleTapScale);
    _transform.value = Matrix4.translationValues(dx, dy, 0)
      ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onDoubleTapDown: (d) => _doubleTapDetails = d,
      onDoubleTap: _onDoubleTap,
      child: InteractiveViewer(
        transformationController: _transform,
        minScale: 1,
        maxScale: 4,
        child: Center(child: widget.child),
      ),
    );
  }
}

/// Video layar penuh dengan kontrol sendiri: putar/jeda, geser progres, waktu, dan suara.
class _FeedVideoSlide extends StatefulWidget {
  final String url;
  final bool active;
  final bool showControls;
  final VoidCallback onTap;

  const _FeedVideoSlide({
    required this.url,
    required this.active,
    required this.showControls,
    required this.onTap,
  });

  @override
  State<_FeedVideoSlide> createState() => _FeedVideoSlideState();
}

class _FeedVideoSlideState extends State<_FeedVideoSlide> {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _failed = false;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) _init();
  }

  void _init() {
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.url),
      httpHeaders: _mediaHeaders(widget.url),
    );
    _controller = controller;
    controller.addListener(_onUpdate);
    controller
        .initialize()
        .then((_) {
          if (!mounted) return;
          setState(() => _ready = true);
          if (widget.active) controller.play();
        })
        .catchError((Object error) {
          debugPrint('FeedMediaFullscreen gagal memuat ${widget.url}: $error');
          if (mounted) setState(() => _failed = true);
        });
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant _FeedVideoSlide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) return;
    if (_controller == null) {
      if (widget.active) _init();
      return;
    }
    if (!_ready) return;
    widget.active ? _controller!.play() : _controller!.pause();
  }

  @override
  void dispose() {
    _controller?.removeListener(_onUpdate);
    _controller?.dispose();
    super.dispose();
  }

  void _togglePlay() {
    final c = _controller;
    if (c == null || !_ready) return;
    c.value.isPlaying ? c.pause() : c.play();
  }

  void _toggleMute() {
    final c = _controller;
    if (c == null) return;
    setState(() => _muted = !_muted);
    c.setVolume(_muted ? 0 : 1);
  }

  static String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    if (_failed) {
      return const Center(
        child: Icon(Icons.videocam_off_outlined, color: Colors.white54, size: 48),
      );
    }
    if (c == null || !_ready) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }

    final value = c.value;
    final isPlaying = value.isPlaying;
    final aspect = value.aspectRatio > 0 ? value.aspectRatio : 16 / 9;

    return Stack(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Center(
            child: AspectRatio(aspectRatio: aspect, child: VideoPlayer(c)),
          ),
        ),
        if (!isPlaying)
          Center(
            child: AnimatedOpacity(
              opacity: widget.showControls ? 1 : 0,
              duration: const Duration(milliseconds: 150),
              child: IconButton(
                iconSize: 64,
                color: Colors.white,
                icon: const Icon(Icons.play_circle_fill_rounded),
                onPressed: _togglePlay,
              ),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: AnimatedOpacity(
            opacity: widget.showControls ? 1 : 0,
            duration: const Duration(milliseconds: 150),
            child: IgnorePointer(
              ignoring: !widget.showControls,
              child: SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                  color: Colors.black54,
                  child: Row(
                    children: [
                      IconButton(
                        color: Colors.white,
                        icon: Icon(isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                        onPressed: _togglePlay,
                      ),
                      Expanded(
                        child: VideoProgressIndicator(
                          c,
                          allowScrubbing: true,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          colors: const VideoProgressColors(
                            playedColor: Color(whiteColor),
                            bufferedColor: Colors.white38,
                            backgroundColor: Colors.white12,
                          ),
                        ),
                      ),
                      Text(
                        '${_fmt(value.position)} / ${_fmt(value.duration)}',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                      IconButton(
                        color: Colors.white,
                        icon: Icon(_muted ? Icons.volume_off_rounded : Icons.volume_up_rounded),
                        onPressed: _toggleMute,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// YouTube layar penuh: di HP diputar landscape dengan layar imersif, lalu dikembalikan saat ditutup.
class _FeedYoutubeFullscreenPage extends StatefulWidget {
  final String videoId;

  const _FeedYoutubeFullscreenPage({required this.videoId});

  @override
  State<_FeedYoutubeFullscreenPage> createState() => _FeedYoutubeFullscreenPageState();
}

class _FeedYoutubeFullscreenPageState extends State<_FeedYoutubeFullscreenPage> {
  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  @override
  void dispose() {
    if (!kIsWeb) {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              // Player 16:9 terbesar yang muat di layar (landscape atau portrait).
              final h = constraints.maxHeight;
              final w = (h * 16 / 9).clamp(0.0, constraints.maxWidth);
              return Center(
                child: SizedBox(
                  width: w,
                  height: w * 9 / 16,
                  child: FeedYoutubePlayer(
                    videoId: widget.videoId,
                    visible: true,
                    poster: const ColoredBox(color: Colors.black),
                  ),
                ),
              );
            },
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: IconButton(
                tooltip: 'Tutup',
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
