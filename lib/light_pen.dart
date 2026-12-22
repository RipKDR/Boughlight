import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'scene.dart';
import 'stage.dart';
import 'style.dart';
import 'trees.dart';

// Anchoring to the tree instead of the screen keeps handwriting on the branches.
class LightPen extends StatefulWidget {
  const LightPen(this.scene, {super.key});
  final Scene scene;
  @override
  State<LightPen> createState() => _LightPenState();
}

class _LightPenState extends State<LightPen> {
  late final List<List<Offset>> _trails = [
    for (final line in widget.scene.trails) List.of(line),
  ];
  int get count => _trails.fold(0, (n, line) => n + line.length);
  bool _drawing = false;
  Scene get _result => widget.scene.copy(
    trails: _trails,
    glow: _trails.isNotEmpty && widget.scene.glow == 0
        ? .85
        : widget.scene.glow,
  );
  void _point(Offset point, bool start) {
    if (count >= maxLightDots) return;
    final to = Offset(point.dx.clamp(-370, 370), point.dy.clamp(12, 988));
    if (start) {
      setState(() => _trails.add([to]));
      return;
    }
    if (!_drawing || _trails.isEmpty) return;
    final line = _trails.last;
    final delta = to - line.last;
    if (delta.distance < 22) return;
    final step = delta / delta.distance * 22;
    final n = math.min(maxLightDots - count, (delta.distance / 22).floor());
    setState(() {
      for (int i = 0; i < n; i++) {
        line.add(line.last + step);
      }
    });
  }

  void _heart() {
    final path = <Offset>[];
    for (int i = 0; i <= 66; i++) {
      final a = i * math.pi / 33;
      final x = 16 * math.pow(math.sin(a), 3) * 15.0;
      final y =
          13 * math.cos(a) -
          5 * math.cos(2 * a) -
          2 * math.cos(3 * a) -
          math.cos(4 * a);
      path.add(Offset(x.toDouble(), 525 - y * 15));
    }
    setState(() => _trails.add(path));
  }

  @override
  Widget build(BuildContext context) {
    final preview = _result.copy(height: .95, shift: 0);
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 490, maxHeight: 805),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Cancel light drawing',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                  Expanded(child: Text('Light pen', style: display(21))),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, _result),
                    child: const Text('Apply'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: .81,
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final frame = TreeFrame(box.biggest, preview);
                      Offset local(Offset p) =>
                          (p - frame.origin) / frame.scale;
                      return GestureDetector(
                        key: const Key('light-pad'),
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (d) => _point(local(d.localPosition), true),
                        onPanStart: (d) {
                          _drawing = count < maxLightDots;
                          _point(local(d.localPosition), true);
                        },
                        onPanUpdate: (d) =>
                            _point(local(d.localPosition), false),
                        onPanEnd: (_) => _drawing = false,
                        onPanCancel: () {
                          if (_drawing && _trails.isNotEmpty) {
                            setState(_trails.removeLast);
                          }
                          _drawing = false;
                        },
                        child: Stage(preview),
                      );
                    },
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Text(
                count == maxLightDots
                    ? 'All lights used. Undo a line to make room.'
                    : 'Pick for a bulb or draw a trail  ·  $count/$maxLightDots',
                style: caption,
                textAlign: TextAlign.center,
              ),
            ),
            Wrap(
              spacing: 9,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Undo light trail',
                  onPressed: _trails.isEmpty
                      ? null
                      : () => setState(_trails.removeLast),
                  icon: const Icon(Icons.undo_rounded),
                ),
                IconButton(
                  tooltip: 'Add a heart of lights',
                  onPressed: count + 67 <= maxLightDots ? _heart : null,
                  icon: const Icon(Icons.favorite_border_rounded),
                ),
                TextButton(
                  onPressed: _trails.isEmpty
                      ? null
                      : () => setState(_trails.clear),
                  child: const Text('Clear'),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}
