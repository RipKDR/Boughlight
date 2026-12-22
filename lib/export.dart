import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'art.dart';
import 'pictures.dart';
import 'platform.dart';
import 'scene.dart';
import 'stage.dart';
import 'style.dart';

enum FrameSize {
  phone('Tall phone', 1440, 3120),
  classic('Phone', 1080, 1920),
  desktop('Desktop', 2560, 1440),
  uhd('4K', 3840, 2160),
  square('Square', 2048, 2048);

  const FrameSize(this.label, this.w, this.h);
  final int w, h;
  final String label;
  Size get size => Size(w.toDouble(), h.toDouble());
}

Future<Uint8List> renderPng(Scene scene, FrameSize frame) async {
  final images = await loadPictures(scene);
  try {
    final out = await rasterize(
      frame.w,
      frame.h,
      (c) => paintScene(c, frame.size, scene, images),
    );
    try {
      return await bytesFor(out);
    } finally {
      out.dispose();
    }
  } finally {
    disposePictures(images);
  }
}

class RenderCancelled implements Exception {
  const RenderCancelled();
}

Future<void> makeLivePhoto(
  Scene scene, {
  required ValueChanged<double> progress,
  required bool Function() cancelled,
  int width = 1080,
  int height = 1920,
  int frames = 90,
}) async {
  final size = Size(width.toDouble(), height.toDouble());
  final images = await loadPictures(scene);
  ui.Image? still;
  bool active = false;
  try {
    still = await rasterize(width, height, (c) {
      baseLayer(c, size, scene);
      keepsakes(c, size, scene, images);
    });
    if (cancelled()) throw const RenderCancelled();
    await wallpaperChannel.invokeMethod<void>('liveStart', {
      'width': width,
      'height': height,
      'frames': frames,
      'fps': 30,
      'stillIndex': frames ~/ 2,
    });
    active = true;
    for (int i = 0; i < frames; i++) {
      if (cancelled()) throw const RenderCancelled();
      final frame = await rasterize(width, height, (c) {
        c.drawImage(still!, Offset.zero, Paint());
        atmosphere(c, size, scene, i / 30);
      });
      try {
        final data = await bytesFor(
          frame,
          format: ui.ImageByteFormat.rawStraightRgba,
        );
        await wallpaperChannel.invokeMethod<void>('liveFrame', data);
      } finally {
        frame.dispose();
      }
      progress((i + 1) / frames);
    }
    if (cancelled()) throw const RenderCancelled();
    await wallpaperChannel.invokeMethod<void>('liveFinish');
    active = false;
  } finally {
    still?.dispose();
    disposePictures(images);
    if (active) {
      try {
        await wallpaperChannel.invokeMethod<void>('liveCancel');
      } on PlatformException catch (e) {
        debugPrint('Live Photo cleanup: ${e.code}');
      }
    }
  }
}

class ExportPanel extends StatefulWidget {
  const ExportPanel(this.scene, {super.key});
  final Scene scene;
  @override
  State<ExportPanel> createState() => _ExportPanelState();
}

class _ExportPanelState extends State<ExportPanel> {
  late FrameSize _frame = isWindows ? FrameSize.desktop : FrameSize.phone;
  bool _running = false,
      _busy = false,
      _cancel = false,
      _clock = false,
      _error = false;
  double? _progress;
  String? _result;
  @override
  void initState() {
    super.initState();
    if (isWindows) _check();
  }

  Future<void> _check() async {
    try {
      final active = await wallpaperChannel.invokeMethod<bool>('isRunning');
      if (mounted) setState(() => _running = active == true);
    } on PlatformException catch (e) {
      debugPrint('Wallpaper check: ${e.code}');
    } on MissingPluginException {
      debugPrint('No desktop host.');
    }
  }

  Future<void> _perform(
    Future<String> Function() task, {
    bool live = false,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = false;
      _progress = live ? 0 : null;
      _result = null;
      _cancel = false;
    });
    try {
      _result = await task();
    } on RenderCancelled {
      _result = 'Live Photo cancelled.';
    } on PlatformException catch (e) {
      _error = true;
      _result = e.message ?? 'Could not finish. Try a still image instead.';
    } catch (e, stack) {
      if (!kReleaseMode) {
        debugPrint('Export failure: $e\n$stack');
      }
      _error = true;
      _result = e is FormatException
          ? e.message
          : 'Could not export. Check storage space and try again.';
    } finally {
      if (mounted) {
        setState(() {
          _progress = null;
          _busy = false;
        });
      }
    }
  }

  Future<String> _apply() async {
    await applyWallpaper(widget.scene);
    if (isWindows) {
      await _check();
      return _running
          ? 'Running behind your desktop icons. You can close the editor.'
          : 'The desktop host did not confirm startup.';
    }
    return 'Choose Set wallpaper in Android’s preview. Reapply after editing.';
  }

  Future<String> _live() async {
    await makeLivePhoto(
      widget.scene,
      progress: (v) {
        if (mounted) setState(() => _progress = v);
      },
      cancelled: () => !mounted || _cancel,
    );
    return 'Saved to Photos. In Settings, choose Wallpaper, Add New Wallpaper, then Live Photo. iOS decides which images can animate.';
  }

  @override
  Widget build(BuildContext context) {
    final phone = _frame == FrameSize.phone || _frame == FrameSize.classic;
    final s = widget.scene;
    final moves = s.moves;
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        insetPadding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 485),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(21),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Use wallpaper', style: display(25))),
                    IconButton(
                      tooltip: 'Close export',
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (isAndroid || isWindows) ...[
                  Text(
                    isAndroid
                        ? 'Review in Android’s wallpaper picker. Your edits stay here until you apply them.'
                        : 'A separate, removable layer sits behind your icons. Your usual background is not replaced.',
                    style: caption,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _perform(_apply),
                    icon: const Icon(Icons.wallpaper_rounded),
                    label: Text(
                      isAndroid
                          ? 'Open live wallpaper'
                          : _running
                          ? 'Update desktop'
                          : 'Run on desktop',
                    ),
                  ),
                  if (_running)
                    TextButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _perform(() async {
                              await wallpaperChannel.invokeMethod<void>('stop');
                              await _check();
                              return _running
                                  ? 'Wallpaper is still running.'
                                  : 'Desktop layer stopped.';
                            }),
                      icon: const Icon(Icons.stop_circle_outlined),
                      label: const Text('Stop live wallpaper'),
                    ),
                ],
                if (isIphone) ...[
                  const Text(
                    'Save a 3-second Live Photo for Lock Screen wake on iOS 17+. Apple checks motion eligibility. Home Screen wallpaper stays still.',
                    style: caption,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy || !moves
                        ? null
                        : () => _perform(_live, live: true),
                    icon: const Icon(Icons.motion_photos_on_outlined),
                    label: const Text('Save Live Photo · 1080 × 1920'),
                  ),
                  if (!moves)
                    const Text(
                      'Enable lights or weather and turn motion up first.',
                      style: caption,
                    ),
                ],
                if (kIsWeb)
                  const Text(
                    'Save an image to use as wallpaper, or use full-screen preview for motion in this browser. On iPhone, save to Photos, then choose it in Wallpaper settings.',
                    style: caption,
                  ),
                if (_busy) ...[
                  const SizedBox(height: 14),
                  LinearProgressIndicator(value: _progress),
                  if (_progress != null && _progress! < 1)
                    TextButton(
                      onPressed: _cancel
                          ? null
                          : () => setState(() => _cancel = true),
                      child: Text(
                        _cancel ? 'Cancelling…' : 'Cancel Live Photo',
                      ),
                    ),
                ],
                if (_result != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Semantics(
                      liveRegion: true,
                      child: SelectableText(
                        _result!,
                        style: caption.copyWith(color: _error ? rose : mint),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                const Divider(),
                Section(
                  'Still image',
                  trailing: phone
                      ? TextButton.icon(
                          icon: Icon(
                            _clock
                                ? Icons.visibility_off_outlined
                                : Icons.access_time,
                            size: 17,
                          ),
                          onPressed: () => setState(() => _clock = !_clock),
                          label: Text(_clock ? 'Hide clock' : 'Check clock'),
                        )
                      : null,
                  top: 10,
                ),
                SizedBox(
                  height:
                      MediaQuery.sizeOf(context).height.clamp(440, 980) * .28,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: _frame.w / _frame.h,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Stage(s, paused: true),
                            if (phone && _clock)
                              const FractionallySizedBox(
                                heightFactor: .12,
                                widthFactor: .75,
                                alignment: Alignment(0, -.8),
                                child: FittedBox(
                                  child: Text(
                                    '09:41',
                                    style: TextStyle(
                                      fontSize: 72,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final v in FrameSize.values)
                      ChoiceChip(
                        label: Text(v.label),
                        showCheckmark: false,
                        selected: _frame == v,
                        onSelected: _busy
                            ? null
                            : (_) => setState(() => _frame = v),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _perform(
                          () async =>
                              savePng(await renderPng(widget.scene, _frame)),
                        ),
                  icon: const Icon(Icons.download_rounded),
                  label: Text('Save PNG · ${_frame.w} × ${_frame.h}'),
                ),
                if (_clock && phone)
                  const Padding(
                    padding: EdgeInsets.only(top: 7),
                    child: Text(
                      'The clock is only a guide. It won’t be exported.',
                      style: caption,
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
