import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';

import 'export.dart';
import 'moods.dart';
import 'ornaments.dart';
import 'scene.dart';
import 'shelves.dart';
import 'stage.dart';
import 'storage.dart';
import 'studio.dart';
import 'style.dart';

// The front door. Your latest design is already lit; six moods wait below.
class Home extends StatefulWidget {
  const Home(this.editor, {super.key});
  final Editor editor;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Editor get editor => widget.editor;
  late final AppLifecycleListener _lifecycle;
  final _burst = GlobalKey<BurstState>();
  final _scroll = ScrollController();
  final _drift = ValueNotifier(Offset.zero);
  // Something new on offer. The working design is untouched until it is chosen.
  Scene? _offer;
  Mood? _mood;
  int _turn = 0;
  Scene get _shown => _offer ?? editor.scene;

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
    _scroll.addListener(() {
      final y = (_scroll.offset / 400).clamp(0.0, 1.0);
      _drift.value = Offset(_drift.value.dx, -y * 2);
    });
  }

  void _flush() {
    editor.end();
    unawaited(editor.flush());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _scroll.dispose();
    _drift.dispose();
    editor.dispose();
    super.dispose();
  }

  void _show(Scene? scene, [Mood? mood]) {
    setState(() {
      _offer = scene;
      _mood = mood;
      _turn++;
    });
    if (scene != null) _burst.currentState?.fire();
    if (_scroll.hasClients && _scroll.offset > 0) {
      if (still(context)) {
        _scroll.jumpTo(0);
      } else {
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  void _surprise() => _show(remix(freshSeed()));
  // First press shows the scene on the stamp; pressing again deals another.
  void _choose(Mood m) =>
      _show(_mood == m ? m.roll(freshSeed()) : presets[m.cover], m);
  void _another() {
    final m = _mood;
    m == null ? _surprise() : _show(m.roll(freshSeed()), m);
  }

  void _settle() {
    final next = _offer;
    if (next != null) editor.start(next);
  }

  Future<void> _enter() async {
    final first = editor.fresh;
    _settle();
    await Navigator.push(context, glide(context, Studio(editor, hint: first)));
    if (mounted) _show(null);
  }

  Future<void> _finish() async {
    _settle();
    await Navigator.push(context, glide(context, FinishPage(editor)));
    if (mounted) _show(null);
  }

  Future<void> _open(Scene s) async {
    editor.start(s);
    await _enter();
  }

  Future<void> _paste() async {
    final s = await pasteCode(context);
    if (s != null && mounted) _show(s);
  }

  // ----------------------------------------------------------------- Copy

  (String, String, String) get _words {
    final s = _shown;
    if (_mood case final m?) {
      return (m.name == s.name ? 'Tonight’s mood' : m.name, s.name, m.line);
    }
    if (_offer != null) {
      return (
        'A new one',
        s.name,
        '${s.tree.label}, ${s.sky.label.toLowerCase()}, ${s.charms.length} ornaments.',
      );
    }
    if (editor.fresh) {
      return (
        'Boughlight',
        'Light a little tree\nof your own',
        'Pick a shape, hang what you love, then put it on your screen.',
      );
    }
    return (
      'On your easel',
      s.name,
      '${s.tree.label}, ${s.sky.label.toLowerCase()}, ${s.charms.length} ornaments.',
    );
  }

  String get _primary => _offer != null
      ? 'Make it mine'
      : editor.fresh
      ? 'Start decorating'
      : 'Keep decorating';

  Widget _brand() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const CustomPaint(
        size: Size.square(36),
        painter: BoughMark(ink: Color(0xff8fdcc0)),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('Boughlight', style: display(24, color: chalk)),
        ),
      ),
    ],
  );

  Widget _headline(double size, {required bool line}) {
    final (kicker, title, detail) = _words;
    const shade = [Shadow(color: Color(0x99061014), blurRadius: 22)];
    return AnimatedSwitcher(
      duration: pace(context, 380),
      layoutBuilder: (current, old) =>
          Stack(alignment: Alignment.topLeft, children: [...old, ?current]),
      child: Column(
        key: ValueKey((kicker, title, _turn)),
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (kicker != 'Boughlight')
            Text(
              kicker,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: label.copyWith(
                color: amber,
                fontSize: size > 50 ? 18 : 15,
                shadows: shade,
              ),
            ),
          SizedBox(height: size * .12),
          Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: display(size, color: chalk).copyWith(shadows: shade),
            ),
          ),
          if (line) ...[
            SizedBox(height: size * .26),
            Text(
              detail,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: caption.copyWith(
                color: chalk,
                fontSize: 17,
                shadows: shade,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _living({required double shift, required double height}) {
    final s = _shown;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedSwitcher(
          duration: pace(context, 620),
          layoutBuilder: (current, old) =>
              Stack(fit: StackFit.expand, children: [...old, ?current]),
          child: Stage(
            // Composed for this page only. The saved design keeps its own.
            s.copy(shift: shift, height: height),
            key: ValueKey((_turn, editor.chapter)),
            drift: _drift,
          ),
        ),
        Burst(key: _burst),
      ],
    );
  }

  // --------------------------------------------------------------- Desktop

  Widget _wideHero(double width, double height) {
    final back = _offer != null && !editor.fresh;
    return MouseRegion(
      onHover: (e) => _drift.value = Offset(
        (e.localPosition.dx / width - .5) * -2,
        (e.localPosition.dy / height - .5) * -1.2,
      ),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _living(shift: .5, height: .93),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xe0071215),
                    Color(0xa0071215),
                    Color(0x00071215),
                  ],
                  stops: [0, .3, .56],
                ),
              ),
            ),
            Positioned(
              left: 56,
              top: 28,
              child: SizedBox(width: 220, child: _brand()),
            ),
            Positioned(
              left: 60,
              top: 86,
              bottom: 38,
              width: math.min(width * .43, 610),
              child: Align(
                alignment: Alignment.centerLeft,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _headline((width * .055).clamp(44, 82), line: true),
                      const SizedBox(height: 30),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          FilledButton.icon(
                            style: litButton.copyWith(
                              padding: const WidgetStatePropertyAll(
                                EdgeInsets.symmetric(
                                  horizontal: 26,
                                  vertical: 19,
                                ),
                              ),
                            ),
                            onPressed: _enter,
                            iconAlignment: IconAlignment.end,
                            icon: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 20,
                            ),
                            label: Text(_primary),
                          ),
                          OutlinedButton.icon(
                            style: ghostButton.copyWith(
                              padding: const WidgetStatePropertyAll(
                                EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 19,
                                ),
                              ),
                            ),
                            onPressed: _offer == null ? _surprise : _another,
                            icon: const GlyphIcon(
                              Glyph.dice,
                              size: 20,
                              color: chalk,
                            ),
                            label: Text(
                              _offer == null ? 'Surprise me' : 'Another',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: chalk,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: back ? () => _show(null) : _finish,
                        icon: Icon(
                          back ? Icons.undo_rounded : Icons.wallpaper_rounded,
                          size: 19,
                        ),
                        label: Text(
                          back
                              ? 'Back to ${editor.scene.name}'
                              : 'Use it as wallpaper',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------------- Phone

  Widget _narrowHero(double width, double height, EdgeInsets inset) {
    final type = math.min(width > 600 ? 58.0 : 37.0, width * .094);
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _living(
            shift: 0,
            // The star stops just short of the headline on any phone.
            height: ((height - inset.top - 106 - type * 2) / height).clamp(
              .42,
              .7,
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xb8071215),
                  Color(0x4d071215),
                  Color(0x00071215),
                ],
                stops: [0, .3, .5],
              ),
            ),
          ),
          Positioned(
            left: 18,
            right: 18,
            top: inset.top + 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _brand(),
                const SizedBox(height: 14),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: _headline(type, line: false),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _narrowActions() {
    final offer = _offer != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 56)),
          onPressed: _enter,
          iconAlignment: IconAlignment.end,
          icon: const Icon(Icons.arrow_forward_rounded, size: 20),
          label: Text(_primary),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: offer ? _another : _surprise,
                child: FittedBox(
                  child: Row(
                    children: [
                      const GlyphIcon(Glyph.dice, size: 22),
                      const SizedBox(width: 7),
                      Text(offer ? 'Another' : 'Surprise me'),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: offer && !editor.fresh ? () => _show(null) : _finish,
                child: FittedBox(
                  child: Row(
                    children: [
                      Icon(
                        offer && !editor.fresh
                            ? Icons.undo_rounded
                            : Icons.wallpaper_rounded,
                        size: 20,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        offer && !editor.fresh
                            ? 'Back to mine'
                            : 'Use wallpaper',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // --------------------------------------------------------------- Sections

  Widget _moods(double width, double edge) {
    final stamps = [
      for (final (i, m) in moods.indexed)
        Stamp(
          name: m.name,
          hint: m.line,
          tilt: const [-1.1, .8, -.5, 1.2, -.9, .6][i],
          selected: _mood == m,
          art: CustomPaint(
            painter: Miniature(presets[m.cover].copy(height: .94)),
          ),
          onTap: () => _choose(m),
        ),
    ];
    if (width >= 1000) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: edge),
        child: Row(
          children: [
            for (final (i, s) in stamps.indexed) ...[
              if (i > 0) const SizedBox(width: 22),
              Expanded(child: SizedBox(height: 196, child: s)),
            ],
          ],
        ),
      );
    }
    return SizedBox(
      height: 204,
      child: ListView.separated(
        clipBehavior: Clip.none,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: edge, vertical: 4),
        itemCount: stamps.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (_, i) => SizedBox(width: 146, child: stamps[i]),
      ),
    );
  }

  Widget _prints(
    List<Scene> scenes,
    double edge, {
    required void Function(int) drop,
    required String verb,
  }) => SizedBox(
    height: 216,
    child: ListView.separated(
      clipBehavior: Clip.none,
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: edge, vertical: 6),
      itemCount: scenes.length,
      separatorBuilder: (_, _) => const SizedBox(width: 16),
      itemBuilder: (context, i) => SizedBox(
        width: 142,
        child: Stamp(
          name: scenes[i].name,
          tilt: i.isEven ? -.5 : .5,
          art: scenes[i].images.isEmpty
              ? CustomPaint(painter: Miniature(scenes[i]))
              : Stage(scenes[i], paused: true),
          onTap: () => _open(scenes[i]),
          corner: IconButton(
            tooltip: '$verb ${scenes[i].name}',
            onPressed: () => drop(i),
            icon: Container(
              width: 27,
              height: 27,
              decoration: BoxDecoration(
                color: fade(night, .7),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.close_rounded, size: 16, color: chalk),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _head(String title, String detail, double edge) => Padding(
    padding: EdgeInsets.fromLTRB(edge, 0, edge, 14),
    child: Wrap(
      spacing: 14,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        Text(title, style: display(27)),
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Text(detail, style: caption),
        ),
      ],
    ),
  );

  Widget _shelf(double edge) {
    final saved = editor.saved, recent = editor.recent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (saved.isNotEmpty) ...[
          _head('Your shelf', '${saved.length} of $albumLimit kept', edge),
          _prints(
            saved,
            edge,
            verb: 'Delete',
            drop: (i) async {
              if (await confirm(
                    context,
                    'Delete “${saved[i].name}”?',
                    'Only the kept copy will be removed. Your open design will not change.',
                    'Delete',
                  ) &&
                  mounted) {
                editor.forget(i);
              }
            },
          ),
          const SizedBox(height: 34),
        ],
        if (recent.isNotEmpty) ...[
          _head('Set aside', 'Your last few designs, kept just in case', edge),
          _prints(recent, edge, verb: 'Remove', drop: editor.dropRecent),
          const SizedBox(height: 34),
        ],
        if (saved.isEmpty && recent.isEmpty) ...[
          _head('Your shelf', 'Nothing here yet', edge),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: edge),
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Row(
                  children: [
                    const CustomPaint(
                      size: Size(118, 104),
                      painter: _EmptyShelf(),
                    ),
                    const SizedBox(width: 22),
                    const Expanded(
                      child: Text(
                        'Designs you keep in the studio are pinned here. When you start something new, the last one is set aside for you too.',
                        style: caption,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 34),
        ],
        const Divider(),
        Padding(
          padding: EdgeInsets.fromLTRB(edge, 18, edge, 26),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 24,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: _paste,
                icon: const Icon(Icons.paste_rounded, size: 18),
                label: const Text('Paste a scene code'),
              ),
              const Text(
                'Everything stays on this device. Works offline.',
                style: caption,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: editor,
    builder: (context, _) => PopScope(
      canPop: _offer == null,
      onPopInvokedWithResult: (did, _) {
        if (!did) _show(null);
      },
      child: Scaffold(
        backgroundColor: paper,
        body: LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth < 240 || box.maxHeight < 200) {
              return const TooSmall();
            }
            final inset = MediaQuery.paddingOf(context);
            final wide = box.maxWidth >= 780 && box.maxWidth > box.maxHeight;
            final edge = wide ? 60.0 : 18.0;
            final hero = wide
                ? math.max(math.min(430.0, box.maxHeight), box.maxHeight - 292)
                : (box.maxHeight * .56).clamp(300.0, 620.0);
            return SingleChildScrollView(
              controller: _scroll,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wide)
                    _wideHero(box.maxWidth, hero)
                  else
                    _narrowHero(box.maxWidth, hero, inset),
                  Transform.translate(
                    offset: Offset(0, wide ? 0 : -22),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: paper,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(wide ? 0 : 24),
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.only(top: wide ? 24 : 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!wide)
                              Padding(
                                padding: EdgeInsets.fromLTRB(edge, 0, edge, 26),
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 560,
                                    ),
                                    child: _narrowActions(),
                                  ),
                                ),
                              ),
                            _head(
                              'Pick a mood',
                              'Choose to preview · choose again to reroll',
                              edge,
                            ),
                            _moods(box.maxWidth, edge),
                            const SizedBox(height: 44),
                            _shelf(edge),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _EmptyShelf extends CustomPainter {
  const _EmptyShelf();
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 118);
    final outline = StampEdge.outline(const Size(46, 56));
    for (final (x, turn) in const [(12.0, -.07), (62.0, .05)]) {
      c.save();
      c.translate(x, 28);
      c.rotate(turn);
      c.drawPath(outline, fill(tile));
      c.drawPath(outline, pen(crease, 1.4));
      c.restore();
    }
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(0, 87, 118, 95),
        const Radius.circular(3),
      ),
      fill(const Color(0xffa36a43)),
    );
    c.drawRect(
      const Rect.fromLTRB(3, 95, 115, 98),
      fill(const Color(0x33452d10)),
    );
    c.save();
    c.translate(59, 16);
    star(c, Offset.zero, 9, amber, inner: .3);
    c.restore();
  }

  @override
  bool shouldRepaint(_EmptyShelf old) => false;
}
