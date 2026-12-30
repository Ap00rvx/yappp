import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';

/// Reusable voice-note player pill matching the *Your Journey With Friends*
/// waveform design. Plays either a remote [audioUrl] or local [bytes].
class VoiceNotePlayer extends StatefulWidget {
  const VoiceNotePlayer({
    super.key,
    this.audioUrl,
    this.bytes,
    this.durationSeconds = 0,
  });

  final String? audioUrl;
  final Uint8List? bytes;
  final int durationSeconds;

  @override
  State<VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends State<VoiceNotePlayer> {
  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;
  double _progress = 0;
  Duration _duration = Duration.zero;

  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;

  @override
  void initState() {
    super.initState();
    _duration = Duration(seconds: widget.durationSeconds);

    _stateSub = _player.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() {
        _isPlaying = state == PlayerState.playing;
        if (state == PlayerState.completed) {
          _progress = 0;
        }
      });
    });

    _durationSub = _player.onDurationChanged.listen((d) {
      if (mounted && d > Duration.zero) {
        setState(() => _duration = d);
      }
    });

    _positionSub = _player.onPositionChanged.listen((p) {
      if (!mounted || _duration.inMilliseconds <= 0) return;
      setState(() {
        _progress = (p.inMilliseconds / _duration.inMilliseconds).clamp(0, 1);
      });
    });
  }

  @override
  void dispose() {
    unawaited(_stateSub?.cancel());
    unawaited(_positionSub?.cancel());
    unawaited(_durationSub?.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (_isPlaying) {
      await _player.pause();
      return;
    }

    if (widget.bytes != null) {
      await _player.play(BytesSource(widget.bytes!));
    } else if (widget.audioUrl != null && widget.audioUrl!.isNotEmpty) {
      await _player.play(UrlSource(widget.audioUrl!));
    }
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        GestureDetector(
          onTap: _togglePlay,
          child: Container(
            width: 50,
            height: 50,
            decoration: const BoxDecoration(
              color: AppColors.charcoal,
              shape: BoxShape.circle,
            ),
            child: Icon(
              _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: AppRadii.borderPill,
            ),
            child: Row(
              children: [
                Expanded(
                  child: CustomPaint(
                    size: const Size(double.infinity, 26),
                    painter: _VoiceWavePainter(progress: _progress),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  _formatDuration(_duration),
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _VoiceWavePainter extends CustomPainter {
  const _VoiceWavePainter({required this.progress});
  final double progress;

  static const _bars = [
    0.25,
    0.45,
    0.35,
    0.65,
    0.5,
    0.3,
    0.78,
    0.92,
    0.55,
    0.4,
    0.72,
    0.98,
    0.62,
    0.45,
    0.85,
    0.58,
    0.32,
    0.7,
    0.9,
    0.52,
    0.38,
    0.65,
    0.42,
    0.8,
    0.6,
    0.35,
    0.55,
    0.74,
    0.4,
    0.28,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final barWidth = size.width / (_bars.length * 1.6);
    final gap = barWidth * 0.6;
    final activeIndex = (_bars.length * progress).round();
    final paint = Paint()..strokeCap = StrokeCap.round;

    for (var i = 0; i < _bars.length; i++) {
      final x = i * (barWidth + gap) + barWidth / 2;
      final h = size.height * _bars[i];
      final top = (size.height - h) / 2;
      paint
        ..color = i < activeIndex
            ? AppColors.charcoal
            : AppColors.textMuted.withValues(alpha: 0.45)
        ..strokeWidth = barWidth;
      canvas.drawLine(Offset(x, top), Offset(x, top + h), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _VoiceWavePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
