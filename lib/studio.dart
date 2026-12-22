import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'export.dart';
import 'ornaments.dart';
import 'scene.dart';
import 'shelves.dart';
import 'stage.dart';
import 'storage.dart';
import 'style.dart';

enum _Dock {
  scenes('Scenes', 'Scene library', Icons.dashboard_outlined),
  trees('Trees', 'Choose a tree', Icons.park_outlined),
  charms('Charms', 'Ornaments', Icons.interests_outlined),
  lights('Lights', 'Light palette', Icons.lightbulb_outline_rounded),
  sky('Sky', 'Worlds', Icons.landscape_outlined);

  const _Dock(this.label, this.title, this.icon);
  final String label, title;
  final IconData icon;
}

class Studio extends StatefulWidget {
  const Studio(this.editor, {super.key});
  final Editor editor;
  @override
  State<Studio> createState() => _StudioState();
}

class _StudioState extends State<Studio> {
  Editor get editor => widget.editor;
  Scene get scene => editor.scene;
  final _scroll = ScrollController(keepScrollOffset: false);
  late final AppLifecycleListener _lifecycle;
  _Dock _dock = _Dock.trees;
  int? _selected;
  bool _paused = false, _full = false, _tools = true;
  Timer? _fade;
  bool _portrait = false, _expanded = false;
  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: _flush,
      onPause: _flush,
      onExitRequested: () async {
        editor.end();
        await editor.flush();
        if (!mounted || !editor.saveFailed) return AppExitResponse.exit;
        final lose = await confirm(
          context,
          'Changes are not saved',
          editor.saveMessage,
          'Close anyway',
        );
        return lose ? AppExitResponse.exit : AppExitResponse.cancel;
      },
    );
    if (editor.notice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) tell(context, editor.notice!);
      });
    }
  }

  void _flush() {
    editor.end();
    unawaited(editor.flush());
  }

  @override
  void dispose() {
    _fade?.cancel();
    _lifecycle.dispose();
    _scroll.dispose();
    editor.dispose();
    super.dispose();
  }

  void _startPanel() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _pick(_Dock d) {
    setState(() {
      _selected = null;
      _dock = d;
    });
    _startPanel();
  }

  void _select(int? i) {
    if (_selected == i) return;
    setState(() {
      _selected = i;
      if (i != null) _dock = _Dock.charms;
    });
    _startPanel();
  }

  void _undo() {
    _select(null);
    editor.undo();
  }

  void _redo() {
    _select(null);
    editor.redo();
  }

  void _open(Scene s) {
    _select(null);
    editor.apply(s);
  }

  void _move(int i, Offset p) {
    if (i >= scene.charms.length) return;
    editor.preview(scene.replace(i, scene.charms[i].copy(x: p.dx, y: p.dy)));
  }

  void _nudge(double dx, double dy) {
    final i = _selected;
    if (i == null) return;
    final c = scene.charms[i];
    editor.apply(scene.replace(i, c.copy(x: c.x + dx, y: c.y + dy)));
  }

  void _delete() {
    final i = _selected;
    if (i == null) return;
    _select(null);
    editor.apply(scene.remove(i));
  }

  void _showExport() {
    editor.end();
    showDialog<void>(context: context, builder: (_) => ExportPanel(scene));
  }

  void _reveal() {
    if (!_full) return;
    if (!_tools) setState(() => _tools = true);
    _fade?.cancel();
    if (!MediaQuery.accessibleNavigationOf(context)) {
      _fade = Timer(const Duration(seconds: 3), () {
        if (mounted && _full) setState(() => _tools = false);
      });
    }
  }

  void _toggleFull() {
    _fade?.cancel();
    setState(() {
      _full = !_full;
      _tools = true;
    });
    if (_full) _reveal();
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
    _reveal();
  }

  Widget _header(double width) {
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final roomy = width >= 970 * math.max(1.0, textScale);
    return Container(
      height: roomy ? 73 : 58,
      padding: EdgeInsets.symmetric(horizontal: roomy ? 25 : 8),
      decoration: const BoxDecoration(
        color: shell,
        border: Border(bottom: BorderSide(color: outline)),
      ),
      child: Row(
        children: [
          const CustomPaint(size: Size.square(37), painter: BoughMark()),
          const SizedBox(width: 7),
          if (roomy)
            Text('Boughlight', style: display(26))
          else
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Boughlight', style: display(22)),
                ),
              ),
            ),
          if (roomy) ...[
            const SizedBox(width: 25),
            const SizedBox(height: 28, child: VerticalDivider()),
            const SizedBox(width: 16),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _pick(_Dock.scenes),
                  style: TextButton.styleFrom(foregroundColor: soft),
                  icon: const Icon(Icons.folder_outlined, size: 20),
                  label: Text(
                    scene.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
          IconButton(
            tooltip: 'Undo',
            icon: const Icon(Icons.undo_rounded),
            onPressed: editor.canUndo ? _undo : null,
          ),
          IconButton(
            tooltip: 'Redo',
            icon: const Icon(Icons.redo_rounded),
            onPressed: editor.canRedo ? _redo : null,
          ),
          if (roomy) ...[
            const SizedBox(width: 14),
            OutlinedButton.icon(
              onPressed: () => keepScene(context, editor),
              icon: const Icon(Icons.bookmark_add_outlined, size: 19),
              label: const Text('Save copy'),
            ),
            const SizedBox(width: 12),
          ] else if (width > 425)
            IconButton(
              tooltip: 'Save copy',
              onPressed: () => keepScene(context, editor),
              icon: const Icon(Icons.bookmark_add_outlined),
            ),
          if (width >= 570 * math.max(1.0, textScale))
            FilledButton.icon(
              onPressed: _showExport,
              icon: const Icon(Icons.wallpaper_rounded, size: 20),
              label: const Text('Use wallpaper'),
            )
          else
            Tooltip(
              message: 'Use wallpaper',
              child: FilledButton(
                onPressed: _showExport,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.wallpaper_rounded, size: 18),
                    SizedBox(width: 5),
                    Text('Use'),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _navigation() {
    return Container(
      decoration: const BoxDecoration(
        color: panel,
        border: Border(
          top: BorderSide(color: outline),
          bottom: BorderSide(color: outline),
        ),
      ),
      child: Row(
        children: [
          for (final d in _Dock.values)
            Expanded(
              child: Semantics(
                selected: _dock == d,
                button: true,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _pick(d),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 2,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 160),
                            width: 46,
                            height: 28,
                            decoration: BoxDecoration(
                              color: _dock == d
                                  ? fade(butter, .13)
                                  : Colors.transparent,
                              borderRadius: pill,
                            ),
                            child: Icon(
                              d.icon,
                              size: 21,
                              color: _dock == d ? butter : soft,
                            ),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            height: 17,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                d.label,
                                style: label.copyWith(
                                  fontSize: 12,
                                  color: _dock == d ? butter : soft,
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
            ),
        ],
      ),
    );
  }

  Widget _drawer(bool wide) {
    final index = _selected;
    return Material(
      color: panel,
      child: Column(
        children: [
          if (wide) _navigation(),
          Expanded(
            child: Scrollbar(
              thumbVisibility: true,
              thickness: 4,
              radius: const Radius.circular(4),
              controller: _scroll,
              child: SingleChildScrollView(
                controller: _scroll,
                padding: EdgeInsets.fromLTRB(
                  wide ? 22 : 17,
                  wide ? 22 : 5,
                  wide ? 22 : 17,
                  30,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: index == null
                              ? Text(
                                  _dock.title,
                                  style: display(wide ? 25 : 22),
                                )
                              : Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    onPressed: () => _select(null),
                                    icon: const Icon(
                                      Icons.arrow_back_rounded,
                                      size: 17,
                                    ),
                                    label: const Text('Ornaments'),
                                  ),
                                ),
                        ),
                        if (!wide && _dock != _Dock.charms)
                          IconButton(
                            tooltip: _expanded
                                ? 'More preview'
                                : 'More controls',
                            icon: Icon(
                              _expanded
                                  ? Icons.keyboard_arrow_down
                                  : Icons.keyboard_arrow_up,
                            ),
                            onPressed: () =>
                                setState(() => _expanded = !_expanded),
                          ),
                        if (_dock == _Dock.charms && scene.charms.isNotEmpty)
                          TextButton.icon(
                            onPressed: () =>
                                chooseLayer(context, scene, _select),
                            icon: const Icon(Icons.layers_outlined, size: 18),
                            label: Text('${scene.charms.length} layers'),
                          )
                        else if (_dock == _Dock.trees)
                          IconButton(
                            tooltip: 'Surprise me',
                            icon: const Icon(
                              Icons.casino_outlined,
                              color: butter,
                            ),
                            onPressed: () =>
                                _open(remix(math.Random().nextInt(0x7fffffff))),
                          ),
                      ],
                    ),
                    SizedBox(height: wide ? 12 : 5),
                    switch (_dock) {
                      _Dock.scenes => Looks(editor, _open),
                      _Dock.trees => Trees(editor),
                      _Dock.charms => Charms(editor, index, _select),
                      _Dock.lights => Illumination(editor),
                      _Dock.sky => Skies(editor),
                    },
                  ],
                ),
              ),
            ),
          ),
          if (!wide) _navigation(),
        ],
      ),
    );
  }

  Widget _canvas(bool wide) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final still = reduced || !scene.moves;
    final stage = Stage(
      scene,
      key: const Key('stage'),
      selection: _full ? null : _selected,
      paused: _paused,
      onSelect: _full ? null : _select,
      onMove: _move,
      onMoveEnd: editor.end,
      onMoveCancel: editor.cancel,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_portrait && !_full)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: AspectRatio(
                aspectRatio: 1440 / 3120,
                child: ClipRRect(borderRadius: cardRadius, child: stage),
              ),
            ),
          )
        else
          stage,
        if (_full)
          MouseRegion(
            onHover: (_) => _reveal(),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (_tools) {
                  _fade?.cancel();
                  setState(() => _tools = false);
                } else {
                  _reveal();
                }
              },
              onDoubleTap: _toggleFull,
            ),
          ),
        if (!_full || _tools)
          Positioned(
            top: wide ? 20 : 8,
            right: wide ? 20 : 8,
            child: SafeArea(
              child: Material(
                color: fade(shell, .82),
                shape: const StadiumBorder(
                  side: BorderSide(color: Color(0x33ffffff)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!_full)
                      IconButton(
                        tooltip: _portrait
                            ? 'Fill workspace'
                            : 'Preview tall phone',
                        icon: Icon(
                          _portrait
                              ? Icons.fit_screen_outlined
                              : Icons.phone_iphone_rounded,
                        ),
                        onPressed: () => setState(() => _portrait = !_portrait),
                      ),
                    if (!still)
                      IconButton(
                        tooltip: _paused ? 'Resume preview' : 'Pause preview',
                        icon: Icon(
                          _paused
                              ? Icons.play_arrow_rounded
                              : Icons.pause_rounded,
                        ),
                        onPressed: _togglePause,
                      ),
                    IconButton(
                      tooltip: _full ? 'Exit preview' : 'Full-screen preview',
                      icon: Icon(
                        _full
                            ? Icons.fullscreen_exit_rounded
                            : Icons.fullscreen_rounded,
                      ),
                      onPressed: _toggleFull,
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (!_full)
          Positioned(
            top: wide ? 22 : 9,
            left: wide ? 20 : 10,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fade(shell, .69),
                  borderRadius: pill,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: _paused || still ? soft : mint,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        _paused
                            ? 'Paused'
                            : still
                            ? 'Still'
                            : 'Live',
                        style: label.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (!_full && _selected == null && wide)
          Positioned(
            bottom: 17,
            left: 18,
            child: Material(
              shape: const StadiumBorder(),
              color: fade(shell, .74),
              child: TextButton.icon(
                onPressed: () => _pick(_Dock.charms),
                style: TextButton.styleFrom(foregroundColor: textColor),
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text('Add ornament'),
              ),
            ),
          ),
      ],
    );
  }

  Widget _layout(BuildContext context, BoxConstraints box) {
    if (box.maxWidth < 240 || box.maxHeight < 160) {
      return const ColoredBox(
        color: shell,
        child: Center(
          child: Text(
            'Boughlight',
            style: TextStyle(
              fontFamily: 'Fraunces',
              fontSize: 22,
              color: textColor,
            ),
          ),
        ),
      );
    }
    final wide =
        box.maxWidth >= 780 || box.maxWidth >= 570 && box.maxHeight < 490;
    final width = math.min(
      410.0,
      math.max(math.min(338.0, box.maxWidth * .49), box.maxWidth * .306),
    );
    if (_full) return _canvas(wide);
    final preview = _expanded
        ? 29
        : box.maxHeight < 690
        ? 44
        : 50;
    return Column(
      children: [
        _header(box.maxWidth),
        if (editor.saveFailed)
          Material(
            color: const Color(0xff562c31),
            child: Row(
              children: [
                const SizedBox(width: 12),
                Expanded(child: Text(editor.saveMessage, style: label)),
                TextButton(onPressed: editor.flush, child: const Text('Retry')),
              ],
            ),
          ),
        Expanded(
          child: wide
              ? Row(
                  children: [
                    Expanded(child: _canvas(wide)),
                    SizedBox(width: width, child: _drawer(true)),
                  ],
                )
              : Column(
                  children: [
                    Expanded(flex: preview, child: _canvas(false)),
                    Expanded(flex: 100 - preview, child: _drawer(false)),
                  ],
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: editor,
    builder: (context, child) {
      return PopScope(
        canPop: !_full && _selected == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            if (_full) {
              _toggleFull();
            } else {
              _select(null);
            }
          }
        },
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () {
              if (_full) {
                _toggleFull();
              } else {
                _select(null);
              }
            },
            if (!_full) ...{
              const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
                  _undo,
              const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _undo,
              const SingleActivator(LogicalKeyboardKey.keyY, control: true):
                  _redo,
              const SingleActivator(
                LogicalKeyboardKey.keyZ,
                control: true,
                shift: true,
              ): _redo,
              const SingleActivator(
                LogicalKeyboardKey.keyZ,
                meta: true,
                shift: true,
              ): _redo,
              const SingleActivator(
                LogicalKeyboardKey.keyS,
                control: true,
              ): () =>
                  keepScene(context, editor),
              if (_selected != null) ...{
                const SingleActivator(LogicalKeyboardKey.delete): _delete,
                const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                    _nudge(-.01, 0),
                const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                    _nudge(.01, 0),
                const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                    _nudge(0, -.01),
                const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                    _nudge(0, .01),
              },
            },
          },
          child: Focus(
            autofocus: true,
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              body: SafeArea(
                top: !_full,
                bottom: !_full,
                left: !_full,
                right: !_full,
                child: LayoutBuilder(builder: _layout),
              ),
            ),
          ),
        ),
      );
    },
  );
}
