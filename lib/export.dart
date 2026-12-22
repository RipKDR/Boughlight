import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'art.dart';
import 'ornaments.dart' show fade;
import 'pictures.dart';
import 'platform.dart';
import 'scene.dart';
import 'shelves.dart';
import 'stage.dart';
import 'storage.dart';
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

enum _Look {
  lock('Lock screen'),
  home('Home screen'),
  bare('Just the art');

  const _Look(this.label);
  final String label;
}

// The last step: see it on the device, then one clear button.
class FinishPage extends StatefulWidget {
  const FinishPage(this.editor, {super.key});
  final Editor editor;
  @override
  State<FinishPage> createState() => _FinishPageState();
}

class _FinishPageState extends State<FinishPage> {
  Scene get scene => widget.editor.scene;
  // A browser on a phone still wants a phone wallpaper.
  late FrameSize _frame =
      defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS
      ? FrameSize.phone
      : FrameSize.desktop;
  _Look _look = _Look.lock;
  bool _running = false, _busy = false, _cancel = false, _error = false;
  double? _progress, _before;
  String? _result;
  bool get _phone => _frame == FrameSize.phone || _frame == FrameSize.classic;
  bool get _hasLive => isAndroid || isWindows || isIphone;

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
    await applyWallpaper(scene);
    if (isWindows) {
      await _check();
      return _running
          ? 'Running behind your desktop icons. You can close Boughlight.'
          : 'The desktop host did not confirm startup.';
    }
    return 'Choose Set wallpaper in Android’s preview to finish.';
  }

  Future<String> _live() async {
    await makeLivePhoto(
      scene,
      progress: (v) {
        if (mounted) setState(() => _progress = v);
      },
      cancelled: () => !mounted || _cancel,
    );
    return 'Live Photo saved to Photos.';
  }

  Future<String> _stop() async {
    await wallpaperChannel.invokeMethod<void>('stop');
    await _check();
    return _running ? 'Wallpaper is still running.' : 'Desktop layer stopped.';
  }

  Future<String> _save() async => savePng(await renderPng(scene, _frame));

  void _clockRoom(bool make) {
    if (make) _before = scene.height;
    widget.editor.apply(
      scene.copy(height: make ? .69 : math.max(_before ?? .88, .8)),
    );
  }

  List<String> get _steps {
    if (isWindows) {
      return const [
        'It runs behind your icons. Your own background is not replaced.',
        'Close Boughlight whenever you like. The scene keeps going.',
        'Come back here to update it or stop it.',
      ];
    }
    if (isAndroid) {
      return const [
        'Android opens its own live preview.',
        'Tap Set wallpaper and pick Home, Lock or both.',
        'After changing your design, set it again from here.',
      ];
    }
    if (isIphone) {
      return const [
        'The Live Photo is saved to Photos.',
        'Open Settings, Wallpaper, Add New Wallpaper, then Live Photo.',
        'It moves when the Lock Screen wakes on iOS 17 or later. Home Screen stays still, and iOS decides which images can animate.',
      ];
    }
    return _phone
        ? const [
            'Save the image to your phone.',
            'Open Settings, then Wallpaper.',
            'Choose the image and set it.',
          ]
        : const [
            'Save the image. It lands in Downloads.',
            'Right-click it and set it as your desktop background.',
          ];
  }

  // -------------------------------------------------------------- Preview

  Widget _device() {
    final stage = Stage(scene, key: const Key('finish-stage'));
    final screen = Stack(
      fit: StackFit.expand,
      children: [
        stage,
        if (_look != _Look.bare)
          IgnorePointer(
            child: ExcludeSemantics(
              child: MediaQuery.withNoTextScaling(
                child: FittedBox(
                  fit: BoxFit.fill,
                  child: _phone
                      ? _PhoneScreen(
                          lock: _look == _Look.lock,
                          size: Size(360, 360 * _frame.h / _frame.w),
                        )
                      : _frame == FrameSize.square
                      ? const SizedBox(width: 10, height: 10)
                      : _DesktopScreen(lock: _look == _Look.lock),
                ),
              ),
            ),
          ),
      ],
    );
    if (_phone) {
      return AspectRatio(
        aspectRatio: _frame.w / _frame.h,
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: const Color(0xff05090b),
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: const Color(0xff4b5a5c), width: 1.6),
            boxShadow: const [
              BoxShadow(
                color: Color(0x99000000),
                blurRadius: 40,
                offset: Offset(0, 22),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: screen,
          ),
        ),
      );
    }
    if (_frame == FrameSize.square) {
      return AspectRatio(
        aspectRatio: 1,
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: const BoxDecoration(
            color: paperHi,
            boxShadow: [
              BoxShadow(
                color: Color(0x99000000),
                blurRadius: 34,
                offset: Offset(0, 18),
              ),
            ],
          ),
          child: ClipRect(child: screen),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xff05090b),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: const Color(0xff4b5a5c), width: 1.6),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x99000000),
                    blurRadius: 40,
                    offset: Offset(0, 22),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: screen,
              ),
            ),
          ),
        ),
        const CustomPaint(size: Size(170, 46), painter: _Stand()),
      ],
    );
  }

  Widget _preview(bool wide, [double head = 14]) {
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const CustomPaint(painter: _Glow()),
          Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              wide ? 76 : head,
              24,
              wide ? 86 : 64,
            ),
            child: Center(child: _device()),
          ),
          if (_frame != FrameSize.square)
            Positioned(
              left: 8,
              right: 8,
              bottom: wide ? 22 : 8,
              child: Center(
                child: Floating(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final v in _Look.values)
                          Semantics(
                            selected: v == _look,
                            child: TextButton(
                              onPressed: () => setState(() => _look = v),
                              style: TextButton.styleFrom(
                                foregroundColor: v == _look ? night : chalkSoft,
                                backgroundColor: v == _look
                                    ? amber
                                    : Colors.transparent,
                                shape: const StadiumBorder(),
                                minimumSize: const Size(48, 44),
                              ),
                              child: Text(v.label),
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

  // --------------------------------------------------------------- Actions

  Widget _actions() {
    final png = 'Save PNG · ${_frame.w} × ${_frame.h}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_busy) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              _progress == null ? 'Working on it' : 'Drawing every frame',
              style: label,
            ),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: _progress,
            color: ember,
            backgroundColor: crease,
          ),
          if (_progress != null && _progress! < 1)
            TextButton(
              onPressed: _cancel ? null : () => setState(() => _cancel = true),
              child: Text(_cancel ? 'Cancelling' : 'Cancel Live Photo'),
            ),
          const SizedBox(height: 12),
        ],
        if (_result != null) ...[
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _error ? fade(berry, .1) : fade(leaf, .13),
                borderRadius: cardRadius,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _error
                        ? Icons.error_outline_rounded
                        : Icons.check_circle_rounded,
                    color: _error ? berry : leaf,
                    size: 21,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SelectableText(
                      _result!,
                      style: label.copyWith(color: _error ? berry : textColor),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (isAndroid || isWindows)
          FilledButton.icon(
            onPressed: _busy ? null : () => _perform(_apply),
            icon: const Icon(Icons.wallpaper_rounded),
            label: Text(
              isAndroid
                  ? 'Set live wallpaper'
                  : _running
                  ? 'Update my desktop'
                  : 'Run on my desktop',
            ),
          )
        else if (isIphone)
          FilledButton.icon(
            onPressed: _busy || !scene.moves
                ? null
                : () => _perform(_live, live: true),
            icon: const Icon(Icons.motion_photos_on_outlined),
            label: const Text('Save Live Photo'),
          )
        else
          FilledButton.icon(
            onPressed: _busy ? null : () => _perform(_save),
            icon: const Icon(Icons.download_rounded),
            label: Text(png),
          ),
        if (isIphone && !scene.moves)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'Turn on lights or weather and some motion first.',
              style: caption,
            ),
          ),
        if (_hasLive) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _perform(_save),
            icon: const Icon(Icons.download_rounded, size: 20),
            label: Text(png),
          ),
        ],
        if (_running)
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: berry),
            onPressed: _busy ? null : () => _perform(_stop),
            icon: const Icon(Icons.stop_circle_outlined, size: 20),
            label: const Text('Stop live wallpaper'),
          ),
      ],
    );
  }

  Widget _details() {
    final roomy = scene.height <= .72;
    final code = scene.encode().length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Ready to hang', style: display(34)),
        const SizedBox(height: 6),
        Text(
          isAndroid || isWindows
              ? '“${scene.name}” can live on your screen, or be saved as a crisp still.'
              : isIphone
              ? '“${scene.name}” can wake with your Lock Screen, or be saved as a crisp still.'
              : '“${scene.name}”, drawn at full size for your screen.',
          style: caption.copyWith(fontSize: 14.5),
        ),
        const Section('Where is it going?'),
        ChipGrid(
          minWidth: 104,
          gap: 8,
          children: [
            for (final v in FrameSize.values)
              Option(
                v.label,
                selected: _frame == v,
                onTap: () {
                  if (!_busy) setState(() => _frame = v);
                },
              ),
          ],
        ),
        if (_phone) ...[
          const SizedBox(height: 10),
          MergeSemantics(
            child: Row(
              children: [
                const Expanded(
                  child: Text('Leave room for the clock', style: label),
                ),
                Switch(value: roomy, onChanged: _busy ? null : _clockRoom),
              ],
            ),
          ),
        ],
        const Section('What happens next'),
        for (final (i, step) in _steps.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 26,
                  child: Text('${i + 1}', style: display(19, color: ember)),
                ),
                Expanded(
                  child: Text(step, style: caption.copyWith(color: textColor)),
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        // A postcard: the picture on one side, the code on the other.
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: paperHi,
            border: Border.all(color: crease),
            borderRadius: const BorderRadius.all(Radius.circular(6)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Send the design', style: display(18)),
                    const SizedBox(height: 4),
                    Text(
                      'A scene code is plain text, ${(code / 1024).ceil()} KB. Paste it on Boughlight’s start screen on any device to open and edit this design.',
                      style: caption,
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => copyCode(context, scene),
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Copy code'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Transform.rotate(
                angle: .05,
                child: CustomPaint(
                  painter: const StampEdge(),
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: SizedBox(
                      width: 62,
                      height: 78,
                      child: RepaintBoundary(
                        child: CustomPaint(painter: Miniature(scene)),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.editor,
    builder: (context, _) => PopScope(
      canPop: !_busy,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.maybePop(context),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: paper,
            body: LayoutBuilder(
              builder: (context, box) {
                final inset = MediaQuery.paddingOf(context);
                final wide = box.maxWidth >= 780;
                final back = Floating(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: chalk,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    onPressed: _busy ? null : () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back_rounded, size: 19),
                    label: const Text('Back'),
                  ),
                );
                final pinned = Container(
                  padding: EdgeInsets.fromLTRB(
                    wide ? 30 : 18,
                    14,
                    wide ? 30 : 18,
                    16 + inset.bottom,
                  ),
                  decoration: const BoxDecoration(
                    color: paper,
                    border: Border(top: BorderSide(color: crease)),
                  ),
                  child: _actions(),
                );
                if (wide) {
                  final pin = box.maxHeight >= 560;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _preview(true),
                            Positioned(
                              top: inset.top + 18,
                              left: 20,
                              child: back,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: math.min(440, box.maxWidth * .48),
                        child: Column(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(
                                  30,
                                  36,
                                  30,
                                  26,
                                ),
                                child: Column(
                                  children: [
                                    _details(),
                                    if (!pin) ...[
                                      const SizedBox(height: 20),
                                      _actions(),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            if (pin) pinned,
                          ],
                        ),
                      ),
                    ],
                  );
                }
                final pin = box.maxHeight >= 600;
                return Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            SizedBox(
                              height:
                                  inset.top +
                                  (box.maxHeight * .54).clamp(330.0, 540.0),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  _preview(
                                    false,
                                    inset.top + (_phone ? 20 : 66),
                                  ),
                                  Positioned(
                                    top: inset.top + 10,
                                    left: 10,
                                    child: back,
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                18,
                                24,
                                18,
                                24,
                              ),
                              child: Column(
                                children: [
                                  _details(),
                                  if (!pin) ...[
                                    const SizedBox(height: 20),
                                    _actions(),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (pin) pinned,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

// Neutral stand-ins for clocks and icons. Guides only; never exported.
class _PhoneScreen extends StatelessWidget {
  const _PhoneScreen({required this.lock, required this.size});
  final bool lock;
  final Size size;
  @override
  Widget build(BuildContext context) {
    const shadow = [Shadow(color: Color(0x66000000), blurRadius: 12)];
    Widget app(Color color) => Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(color, chalk, .28)!, color],
        ),
      ),
    );
    return SizedBox.fromSize(
      size: size,
      child: lock
          ? Column(
              children: [
                SizedBox(height: size.height * .085),
                Text(
                  'Thursday 24 December',
                  style: label.copyWith(
                    color: chalk,
                    fontSize: 17,
                    shadows: shadow,
                  ),
                ),
                const Text(
                  '9:41',
                  style: TextStyle(
                    fontSize: 92,
                    height: 1.08,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -3,
                    color: chalk,
                    shadows: shadow,
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final i in [
                        Icons.flashlight_on_rounded,
                        Icons.photo_camera_rounded,
                      ])
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: fade(night, .5),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(i, color: chalk, size: 21),
                        ),
                    ],
                  ),
                ),
                Container(
                  width: 128,
                  height: 5,
                  margin: const EdgeInsets.only(top: 20, bottom: 9),
                  decoration: const BoxDecoration(
                    color: chalk,
                    borderRadius: pill,
                  ),
                ),
              ],
            )
          : Padding(
              padding: const EdgeInsets.fromLTRB(26, 20, 26, 16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('9:41', style: label.copyWith(color: chalk)),
                      const Icon(
                        Icons.battery_full_rounded,
                        color: chalk,
                        size: 18,
                      ),
                    ],
                  ),
                  const Spacer(),
                  for (int row = 0; row < 2; row++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 22),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (int i = 0; i < 4; i++)
                            app(
                              const [
                                Color(0xff3e7d74),
                                Color(0xffc9862f),
                                Color(0xff9c3b49),
                                Color(0xff47657c),
                                Color(0xffd8c59c),
                                Color(0xff57805c),
                                Color(0xff705a7e),
                                Color(0xffb5603c),
                              ][row * 4 + i],
                            ),
                        ],
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: fade(chalk, .24),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final v in const [
                          Color(0xff2f7a68),
                          Color(0xffe0a645),
                          Color(0xff8e2f3b),
                          Color(0xff31506b),
                        ])
                          app(v),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _DesktopScreen extends StatelessWidget {
  const _DesktopScreen({required this.lock});
  final bool lock;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 1280,
    height: 720,
    child: lock
        ? const Align(
            alignment: Alignment(-.86, .8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '9:41',
                  style: TextStyle(
                    fontSize: 104,
                    height: 1,
                    fontWeight: FontWeight.w600,
                    color: chalk,
                    shadows: [Shadow(color: Color(0x66000000), blurRadius: 14)],
                  ),
                ),
                Text(
                  'Thursday 24 December',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    color: chalk,
                    shadows: [Shadow(color: Color(0x66000000), blurRadius: 14)],
                  ),
                ),
              ],
            ),
          )
        : Stack(
            children: [
              Positioned(
                left: 26,
                top: 26,
                child: Column(
                  children: [
                    for (final v in const [
                      Color(0xffd8a24a),
                      Color(0xff4b7f94),
                      Color(0xff9c3b49),
                      Color(0xff57805c),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 26),
                        child: Column(
                          children: [
                            Container(
                              width: 52,
                              height: 48,
                              decoration: BoxDecoration(
                                color: v,
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            Container(
                              width: 60,
                              height: 7,
                              margin: const EdgeInsets.only(top: 8),
                              decoration: BoxDecoration(
                                color: fade(chalk, .85),
                                borderRadius: pill,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  height: 54,
                  color: fade(night, .72),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final v in const [
                        Color(0xff8fdcc0),
                        Color(0xffe0a645),
                        Color(0xffd06a72),
                        Color(0xff7da3bd),
                        chalkSoft,
                      ])
                        Container(
                          width: 32,
                          height: 32,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: v,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
  );
}

class _Stand extends CustomPainter {
  const _Stand();
  @override
  void paint(Canvas c, Size size) {
    final w = size.width;
    c.drawPath(
      Path()
        ..moveTo(w * .36, 0)
        ..lineTo(w * .64, 0)
        ..lineTo(w * .69, 38)
        ..lineTo(w * .31, 38)
        ..close(),
      Paint()..color = const Color(0xff1b2a2d),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 36, w, 9),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xff304246),
    );
  }

  @override
  bool shouldRepaint(_Stand old) => false;
}

class _Glow extends CustomPainter {
  const _Glow();
  @override
  void paint(Canvas c, Size size) {
    final at = Offset(size.width / 2, size.height * .45);
    final r = size.longestSide * .62;
    c.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.radial(at, r, const [Color(0xff254a47), night]),
    );
  }

  @override
  bool shouldRepaint(_Glow old) => false;
}
