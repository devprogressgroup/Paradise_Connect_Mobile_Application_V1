import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

/// Versi web tidak punya layar penuh terpisah (memakai fullscreen browser di pemutarnya sendiri).
/// Disediakan supaya halaman yang juga dipakai di mobile tetap bisa dikompilasi di web.
Future<void> openFeedYoutubeFullscreen(BuildContext context, String videoId) async {}

/// Versi web: iframe YouTube langsung (WebView tidak tersedia di web). Autoplay memakai muted,
/// yang diizinkan browser. Play/pause lewat postMessage ke YouTube IFrame API.
class FeedYoutubePlayer extends StatefulWidget {
  final String videoId;

  /// false = kartu keluar layar, video di-pause. Saat kembali true, diputar lagi.
  final bool visible;

  /// Tampilan sebelum video mulai (thumbnail), tampil di belakang iframe.
  final Widget poster;

  const FeedYoutubePlayer({
    super.key,
    required this.videoId,
    required this.visible,
    required this.poster,
  });

  @override
  State<FeedYoutubePlayer> createState() => _FeedYoutubePlayerState();
}

class _FeedYoutubePlayerState extends State<FeedYoutubePlayer> {
  static int _viewCounter = 0;

  late final String _viewId;
  late final html.IFrameElement _iframe;

  /// Wadah yang dibuat layar penuh: berisi iframe dan tombol keluar (✕) berupa elemen DOM.
  /// Yang difullscreen wadah ini (bukan iframe saja), supaya tombol keluar tetap terlihat.
  late final html.DivElement _container;
  late final html.ButtonElement _exitButton;
  bool _playing = true;

  /// Autoplay wajib muted (kebijakan browser), jadi video mulai tanpa suara.
  /// Pengguna bisa menyalakan suara lewat tombol speaker (sudah ada interaksi tap).
  bool _muted = true;

  @override
  void initState() {
    super.initState();
    _viewId = 'feed-youtube-${_viewCounter++}';
    _iframe = html.IFrameElement()
      ..src = _embedUrl(widget.videoId)
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%'
      ..allow = 'autoplay; encrypted-media; picture-in-picture'
      ..allowFullscreen = true
      // Iframe adalah elemen DOM asli di atas canvas Flutter. Tanpa ini, scroll mouse dan
      // klik di area video ditangkap iframe (scroll feed macet, klik dialog jatuh ke YouTube).
      // Interaksi tetap lewat overlay Flutter (tap untuk play/pause, tombol suara).
      ..style.pointerEvents = 'none';
    _injectFullscreenStyle();
    _container = html.DivElement()
      ..classes.add('feed-yt-wrap')
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.position = 'relative'
      ..style.background = '#000'
      ..append(_iframe);
    _exitButton = html.ButtonElement()
      ..text = '✕'
      ..title = 'Keluar layar penuh'
      ..style.position = 'absolute'
      ..style.top = '12px'
      ..style.right = '12px'
      ..classes.add('feed-yt-exit')
      ..style.zIndex = '10'
      ..style.border = 'none'
      ..style.borderRadius = '999px'
      ..style.padding = '6px 12px'
      ..style.background = 'rgba(0,0,0,0.6)'
      ..style.color = '#fff'
      ..style.fontSize = '18px'
      ..style.cursor = 'pointer'
      ..onClick.listen((_) => html.document.exitFullscreen());
    // Sentuhan pada ✕ tidak boleh diteruskan ke Flutter. Kalau diteruskan, tap itu mengenai tombol
    // "Buka di YouTube" di bawahnya dan memunculkan dialog konfirmasi tautan luar.
    for (final type in const [
      'pointerdown',
      'pointerup',
      'mousedown',
      'mouseup',
      'touchstart',
      'touchend',
    ]) {
      _exitButton.addEventListener(type, (html.Event e) => e.stopPropagation());
    }
    _container.append(_exitButton);
    ui_web.platformViewRegistry.registerViewFactory(_viewId, (_) => _container);
  }

  static bool _styleInjected = false;

  /// Tombol ✕ disembunyikan secara default dan hanya tampil saat wadah layar penuh (CSS :fullscreen).
  /// Dengan CSS, tampilannya tidak bergantung pada event fullscreenchange.
  static void _injectFullscreenStyle() {
    if (_styleInjected) return;
    _styleInjected = true;
    final style = html.StyleElement()
      ..text = '.feed-yt-exit{display:none;}'
          '.feed-yt-wrap:fullscreen .feed-yt-exit,'
          '.feed-yt-wrap:-webkit-full-screen .feed-yt-exit{display:block;}';
    html.document.head?.append(style);
  }

  @override
  void didUpdateWidget(covariant FeedYoutubePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible == widget.visible) return;
    if (widget.visible) {
      _command('playVideo');
      setState(() => _playing = true);
    } else {
      _command('pauseVideo');
      setState(() => _playing = false);
    }
  }

  static String _embedUrl(String videoId) =>
      'https://www.youtube.com/embed/$videoId'
      '?autoplay=1&mute=1&playsinline=1&enablejsapi=1&controls=0&rel=0&modestbranding=1';

  void _command(String func) {
    _iframe.contentWindow?.postMessage(
      '{"event":"command","func":"$func","args":""}',
      '*',
    );
  }

  void _togglePlay() {
    _command(_playing ? 'pauseVideo' : 'playVideo');
    setState(() => _playing = !_playing);
  }

  void _toggleMute() {
    if (_muted) {
      _command('unMute');
      _iframe.contentWindow?.postMessage(
        '{"event":"command","func":"setVolume","args":[100]}',
        '*',
      );
    } else {
      _command('mute');
    }
    setState(() => _muted = !_muted);
  }

  /// Layar penuh lewat elemen iframe (dipicu tap pengguna, jadi diizinkan browser).
  void _toggleFullscreen() {
    if (html.document.fullscreenElement == _container) {
      html.document.exitFullscreen();
    } else {
      _container.requestFullscreen();
    }
  }

  @override
  void dispose() {
    _container.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.poster,
        HtmlElementView(viewType: _viewId),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _togglePlay,
          child: Center(
            child: AnimatedOpacity(
              opacity: _playing ? 0 : 1,
              duration: const Duration(milliseconds: 150),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  color: Colors.black45,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 36,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: 8,
          bottom: 8,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _toggleFullscreen,
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        Icons.fullscreen_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _toggleMute,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
