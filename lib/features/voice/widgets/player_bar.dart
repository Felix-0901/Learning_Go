import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../domain/audio_playback.dart';
import '../domain/voice_note.dart';
import '../state/voice_notes_controller.dart';

/// 播放一則錄音。
class PlayerBar extends StatefulWidget {
  const PlayerBar({super.key, required this.note});

  final VoiceNote note;

  @override
  State<PlayerBar> createState() => _PlayerBarState();
}

class _PlayerBarState extends State<PlayerBar> {
  AudioPlayback? _player;
  final _subscriptions = <StreamSubscription<Object?>>[];
  Duration _position = Duration.zero;
  Duration? _duration;
  bool _playing = false;
  bool _unavailable = false;

  @override
  void initState() {
    super.initState();
    _duration = widget.note.duration;
    unawaited(_open());
  }

  Future<void> _open() async {
    final notes = context.read<VoiceNotesController>();
    final createPlayback = context.read<AudioPlaybackFactory>();
    final path = await notes.audioPath(widget.note);
    if (!mounted) return;
    if (path == null) {
      setState(() => _unavailable = true);
      return;
    }
    final player = createPlayback();
    try {
      final duration = await player.open(path);
      if (!mounted) {
        await player.dispose();
        return;
      }
      _subscriptions
        ..add(player.position.listen((p) => setState(() => _position = p)))
        ..add(
          player.completed.listen(
            (_) => setState(() {
              _playing = false;
              _position = Duration.zero;
            }),
          ),
        );
      setState(() {
        _player = player;
        if (duration > Duration.zero) _duration = duration;
      });
      // 匯入的檔案第一次打開時補上長度。
      if (widget.note.duration == null && duration > Duration.zero) {
        await notes.update(
          widget.note.id,
          (n) => n.copyWith(duration: duration),
        );
      }
    } catch (e) {
      debugPrint('Audio open failed: $e');
      await player.dispose();
      if (mounted) setState(() => _unavailable = true);
    }
  }

  Future<void> _toggle() async {
    final player = _player;
    if (player == null) return;
    setState(() => _playing = !_playing);
    await (_playing ? player.play() : player.pause());
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    unawaited(_player?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final total = _duration ?? Duration.zero;
    final time = context.text.labelSmall!.copyWith(
      fontFeatures: AppTheme.tabularFigures,
    );
    if (_unavailable) {
      return Row(
        children: [
          Icon(Icons.volume_off_outlined, size: 20, color: p.inkFaint),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              kIsWeb ? '網頁版無法播放錄音' : '找不到音檔，可能已被移除',
              style: context.text.bodySmall,
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        IconButton.filled(
          tooltip: _playing ? '暫停' : '播放',
          style: IconButton.styleFrom(
            backgroundColor: p.accent,
            foregroundColor: p.onAccent,
          ),
          onPressed: _player == null ? null : _toggle,
          icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(Formatters.clock(_position.inSeconds), style: time),
        Expanded(
          child: Slider(
            max: total.inMilliseconds.toDouble().clamp(1, double.infinity),
            value: _position.inMilliseconds
                .clamp(0, total.inMilliseconds)
                .toDouble(),
            semanticFormatterCallback: (v) =>
                Formatters.clock(v ~/ Duration.millisecondsPerSecond),
            onChanged: _player == null
                ? null
                : (v) {
                    final target = Duration(milliseconds: v.round());
                    setState(() => _position = target);
                    _player!.seek(target);
                  },
          ),
        ),
        Text(Formatters.clock(total.inSeconds), style: time),
      ],
    );
  }
}
