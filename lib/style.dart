import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ornaments.dart';

// Two materials. Night holds the artwork; paper holds everything you touch.
const night = Color(0xff0a171b);
const nightHi = Color(0xff16292e);
const chalk = Color(0xfffbf3e1);
const chalkSoft = Color(0xffc9d3cb);
const amber = Color(0xffffc76b);

const paper = Color(0xfff8f0e0);
const paperHi = Color(0xfffffaf0);
const tile = Color(0xffede1ca);
const crease = Color(0xffd6c6a7);
const textColor = Color(0xff1a2b2c);
const soft = Color(0xff56635d);
const pine = Color(0xff163b35);
const leaf = Color(0xff2a6a54);
const ember = Color(0xff93480c);
const berry = Color(0xffa5283a);

const cardRadius = BorderRadius.all(Radius.circular(14));
const pill = BorderRadius.all(Radius.circular(44));
const caption = TextStyle(
  fontSize: 13.5,
  color: soft,
  fontWeight: FontWeight.w500,
  height: 1.42,
);
const label = TextStyle(
  fontSize: 14,
  color: textColor,
  fontWeight: FontWeight.w600,
);
TextStyle display(double size, {Color color = textColor}) => TextStyle(
  fontFamily: 'Fraunces',
  fontSize: size,
  height: 1.08,
  fontWeight: FontWeight.w500,
  letterSpacing: -size * .018,
  color: color,
);

bool still(BuildContext context) => MediaQuery.disableAnimationsOf(context);
Duration pace(BuildContext context, int ms) =>
    still(context) ? Duration.zero : Duration(milliseconds: ms);

ThemeData boughTheme() {
  final colors =
      ColorScheme.fromSeed(
        seedColor: pine,
        brightness: Brightness.light,
      ).copyWith(
        primary: pine,
        onPrimary: chalk,
        secondary: leaf,
        surface: paper,
        onSurface: textColor,
        onSurfaceVariant: soft,
        outline: crease,
        error: berry,
      );
  const hit = Size(48, 48);
  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    fontFamily: 'DM Sans',
    scaffoldBackgroundColor: night,
    iconTheme: const IconThemeData(color: textColor, size: 22),
    focusColor: fade(amber, .4),
    hoverColor: fade(pine, .06),
    dividerTheme: const DividerThemeData(color: crease, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: hit,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        disabledBackgroundColor: fade(pine, .16),
        disabledForegroundColor: fade(textColor, .5),
        textStyle: label.copyWith(
          fontFamily: 'DM Sans',
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: hit,
        side: const BorderSide(color: crease, width: 1.4),
        foregroundColor: textColor,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: hit,
        foregroundColor: textColor,
        iconSize: 22,
        disabledForegroundColor: fade(soft, .42),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: hit, foregroundColor: pine),
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 3,
      activeTrackColor: pine,
      inactiveTrackColor: crease,
      disabledActiveTrackColor: crease,
      thumbColor: pine,
      overlayColor: fade(amber, .38),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? amber : paperHi,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? pine : crease,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(22)),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 450),
      decoration: const BoxDecoration(color: pine, borderRadius: pill),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      textStyle: label.copyWith(color: chalk, fontSize: 13),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: pine,
      contentTextStyle: label.copyWith(fontFamily: 'DM Sans', color: chalk),
      behavior: SnackBarBehavior.floating,
      shape: const StadiumBorder(),
      actionTextColor: amber,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: paperHi,
      labelStyle: caption,
      hintStyle: caption,
      border: const OutlineInputBorder(
        borderRadius: cardRadius,
        borderSide: BorderSide(color: crease),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: cardRadius,
        borderSide: BorderSide(color: crease),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: cardRadius,
        borderSide: BorderSide(color: pine, width: 2),
      ),
    ),
  );
}

// Buttons that sit directly on the artwork.
final ButtonStyle litButton = FilledButton.styleFrom(
  backgroundColor: amber,
  foregroundColor: night,
  disabledBackgroundColor: fade(amber, .4),
);
final ButtonStyle ghostButton = OutlinedButton.styleFrom(
  foregroundColor: chalk,
  backgroundColor: fade(night, .42),
  side: BorderSide(color: fade(chalk, .42), width: 1.3),
);
final ButtonStyle artIcon = IconButton.styleFrom(
  foregroundColor: chalk,
  disabledForegroundColor: fade(chalk, .34),
);

// A dark capsule for controls that float over the scene.
class Floating extends StatelessWidget {
  const Floating({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: fade(night, .74),
    shape: StadiumBorder(side: BorderSide(color: fade(chalk, .16))),
    clipBehavior: Clip.antiAlias,
    child: IconButtonTheme(
      data: IconButtonThemeData(style: artIcon),
      child: child,
    ),
  );
}

class BoughMark extends CustomPainter {
  const BoughMark({this.ink = leaf});
  final Color ink;
  @override
  void paint(Canvas c, Size size) {
    c.translate(size.width / 2, size.height / 2);
    c.scale(size.shortestSide / 48);
    star(c, const Offset(0, -16), 7.8, amber, inner: .31);
    for (int i = 0; i < 3; i++) {
      final w = 9 + i * 4.7, y = 1.3 + i * 7.0;
      c.drawPath(
        Path()
          ..moveTo(-w, y)
          ..quadraticBezierTo(-4, y + 1, 0, y - 8)
          ..quadraticBezierTo(5, y + 1, w, y),
        pen(i == 1 ? ink : amber, 3.1),
      );
    }
    c.drawCircle(const Offset(0, 19), 2.3, fill(amber));
  }

  @override
  bool shouldRepaint(BoughMark old) => old.ink != ink;
}

enum Glyph { tree, trim, light, world, finish, dice }

// Hand-drawn mode marks in the same line as the wordmark.
class GlyphPainter extends CustomPainter {
  const GlyphPainter(this.glyph, this.color, {this.spark = amber});
  final Glyph glyph;
  final Color color, spark;
  @override
  void paint(Canvas c, Size size) {
    c.translate(size.width / 2, size.height / 2);
    c.scale(size.shortestSide / 24);
    final p = pen(color, 1.7);
    switch (glyph) {
      case Glyph.tree:
        for (int i = 0; i < 3; i++) {
          final w = 3.6 + i * 2.2, y = -3.4 + i * 4.6;
          c.drawPath(
            Path()
              ..moveTo(-w, y)
              ..quadraticBezierTo(-1.6, y, 0, y - 4)
              ..quadraticBezierTo(1.6, y, w, y),
            p,
          );
        }
        c.drawLine(const Offset(0, 6), const Offset(0, 9.5), p);
        c.drawCircle(const Offset(0, -9.4), 1.6, fill(spark));
      case Glyph.trim:
        c.drawCircle(const Offset(0, 2.2), 7, p);
        c.drawLine(
          const Offset(-2, -5.4),
          const Offset(2, -5.4),
          pen(color, 3),
        );
        c.drawArc(const Rect.fromLTRB(-1.8, -10, 1.8, -6.4), 0, 6.3, false, p);
        c.drawPath(
          Path()
            ..moveTo(-6.6, 2)
            ..quadraticBezierTo(0, 5.4, 6.6, 2),
          pen(spark, 1.9),
        );
      case Glyph.light:
        c.drawPath(
          Path()
            ..moveTo(-10, -6)
            ..quadraticBezierTo(0, 2, 10, -6),
          p,
        );
        for (final (x, y) in const [(-6.4, -3.6), (0.0, -1.8), (6.4, -3.6)]) {
          c.drawPath(
            Path()
              ..moveTo(x - 2, y + 2.6)
              ..quadraticBezierTo(x - 3, y + 7.4, x, y + 9.6)
              ..quadraticBezierTo(x + 3, y + 7.4, x + 2, y + 2.6)
              ..close(),
            x == 0 ? fill(spark) : p,
          );
        }
      case Glyph.world:
        c.drawCircle(const Offset(4.6, -4.6), 2.9, fill(spark));
        c.drawPath(
          Path()
            ..moveTo(-10, 5)
            ..lineTo(-3.6, -5)
            ..lineTo(3, 5),
          p,
        );
        c.drawPath(
          Path()
            ..moveTo(0, 1)
            ..lineTo(3, -1.6)
            ..lineTo(10, 5),
          p,
        );
        c.drawLine(const Offset(-10, 8.6), const Offset(10, 8.6), p);
      case Glyph.finish:
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(-6, -9.6, 6, 9.6),
            const Radius.circular(3),
          ),
          p,
        );
        star(c, const Offset(0, -1), 4.4, spark, inner: .3);
        c.drawLine(const Offset(-1.6, 6.8), const Offset(1.6, 6.8), p);
      case Glyph.dice:
        c.rotate(-.16);
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(-7.6, -7.6, 7.6, 7.6),
            const Radius.circular(3.4),
          ),
          p,
        );
        star(c, Offset.zero, 4.6, spark, inner: .3);
        for (final o in const [Offset(-4, -4), Offset(4, 4)]) {
          c.drawCircle(o, 1.2, fill(color));
        }
    }
  }

  @override
  bool shouldRepaint(GlyphPainter old) =>
      old.glyph != glyph || old.color != color || old.spark != spark;
}

class GlyphIcon extends StatelessWidget {
  const GlyphIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    this.color,
    this.spark,
  });
  final Glyph glyph;
  final double size;
  final Color? color, spark;
  @override
  Widget build(BuildContext context) {
    final tint = color ?? IconTheme.of(context).color ?? textColor;
    return CustomPaint(
      size: Size.square(size),
      painter: GlyphPainter(
        glyph,
        tint,
        spark: spark ?? (tint.computeLuminance() > .5 ? amber : ember),
      ),
    );
  }
}

// Anything you can press answers physically: it lifts, then gives a little.
class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.name,
    required this.onTap,
    required this.child,
    this.selected,
    this.radius = cardRadius,
    this.tilt = 0,
    this.hint,
  });
  final String name;
  final String? hint;
  final bool? selected;
  final VoidCallback? onTap;
  final Widget child;
  final BorderRadius radius;
  final double tilt;
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool _over = false, _down = false, _focus = false;
  @override
  Widget build(BuildContext context) {
    final lifted = _over || _focus;
    Widget body = AnimatedRotation(
      turns: lifted ? 0 : widget.tilt / 360,
      duration: pace(context, 180),
      curve: Curves.easeOut,
      child: AnimatedScale(
        scale: _down
            ? .965
            : lifted
            ? 1.02
            : 1,
        duration: pace(context, _down ? 70 : 170),
        curve: Curves.easeOutCubic,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: widget.radius,
            border: _focus ? Border.all(color: ember, width: 2.5) : null,
          ),
          child: widget.child,
        ),
      ),
    );
    if (widget.hint != null) body = Tooltip(message: widget.hint!, child: body);
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      selected: widget.selected,
      label: widget.name,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: widget.radius,
          splashFactory: NoSplash.splashFactory,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          highlightColor: Colors.transparent,
          onHover: (v) => setState(() => _over = v),
          onHighlightChanged: (v) => setState(() => _down = v),
          onFocusChange: (v) => setState(
            () => _focus =
                v &&
                FocusManager.instance.highlightMode ==
                    FocusHighlightMode.traditional,
          ),
          child: body,
        ),
      ),
    );
  }
}

// Perforated edge, so every finished scene looks like a printed stamp.
class StampEdge extends CustomPainter {
  const StampEdge({this.selected = false, this.shadow = true});
  final bool selected, shadow;
  static const tooth = 4.2;
  static Path outline(Size size) {
    Path side(Path p, Offset from, Offset to) {
      final length = (to - from).distance;
      final n = math.max(3, (length / (tooth * 2.7)).round());
      final dir = (to - from) / length;
      final step = length / n;
      for (int i = 0; i < n; i++) {
        final mid = from + dir * (step * (i + .5));
        p
          ..lineTo((mid - dir * tooth).dx, (mid - dir * tooth).dy)
          ..arcToPoint(
            mid + dir * tooth,
            radius: const Radius.circular(tooth),
            clockwise: false,
          );
      }
      return p..lineTo(to.dx, to.dy);
    }

    final p = Path()..moveTo(0, 0);
    side(p, Offset.zero, Offset(size.width, 0));
    side(p, Offset(size.width, 0), Offset(size.width, size.height));
    side(p, Offset(size.width, size.height), Offset(0, size.height));
    side(p, Offset(0, size.height), Offset.zero);
    return p..close();
  }

  @override
  void paint(Canvas c, Size size) {
    if (size.shortestSide < 30) return;
    final shape = outline(size);
    if (shadow) {
      c.drawPath(
        shape.shift(const Offset(0, 5)),
        Paint()
          ..color = const Color(0x3d2a1c0c)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
    }
    c.drawPath(shape, fill(selected ? amber : paperHi));
    c.drawPath(shape, pen(selected ? ember : const Color(0x24452d10), 1));
  }

  @override
  bool shouldRepaint(StampEdge old) => old.selected != selected;
}

class Stamp extends StatelessWidget {
  const Stamp({
    super.key,
    required this.name,
    required this.art,
    required this.onTap,
    this.selected = false,
    this.tilt = 0,
    this.hint,
    this.corner,
  });
  final String name;
  final String? hint;
  final Widget art;
  final Widget? corner;
  final bool selected;
  final double tilt;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: Press(
          name: name,
          hint: hint,
          selected: selected,
          onTap: onTap,
          tilt: tilt,
          child: CustomPaint(
            painter: StampEdge(selected: selected),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(9, 9, 9, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: const BorderRadius.all(Radius.circular(2)),
                      child: RepaintBoundary(child: art),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 22,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 190),
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: TextScaler.noScaling,
                          style: display(16),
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
      if (corner != null) Positioned(top: 3, right: 3, child: corner!),
    ],
  );
}

class ChipGrid extends StatelessWidget {
  const ChipGrid({
    super.key,
    required this.children,
    this.minWidth = 85,
    this.gap = 9,
  });
  final List<Widget> children;
  final double minWidth, gap;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final n = math.max(1, ((box.maxWidth + gap) / (minWidth + gap)).floor());
      final width = (box.maxWidth - gap * (n - 1)) / n;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final w in children) SizedBox(width: width, child: w)],
      );
    },
  );
}

// One choice. Art sits in a small night window; its name stays on paper.
class Option extends StatelessWidget {
  const Option(
    this.name, {
    super.key,
    required this.onTap,
    this.selected = false,
    this.art,
    this.height = 65,
    this.backdrop = const [Color(0xff1f4348), night],
  });
  final String name;
  final bool selected;
  final Widget? art;
  final VoidCallback onTap;
  final double height;
  final List<Color> backdrop;
  @override
  Widget build(BuildContext context) => Press(
    name: name,
    selected: selected,
    onTap: onTap,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (art != null)
          AnimatedContainer(
            duration: pace(context, 160),
            height: height,
            padding: EdgeInsets.all(selected ? 3 : 0),
            decoration: BoxDecoration(
              color: selected ? amber : Colors.transparent,
              borderRadius: cardRadius,
              border: Border.all(
                color: selected ? ember : Colors.transparent,
                width: 1.6,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(selected ? 9 : 12),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: backdrop,
                  ),
                ),
                child: RepaintBoundary(child: art!),
              ),
            ),
          ),
        Container(
          decoration: art == null
              ? BoxDecoration(
                  color: selected ? pine : tile,
                  borderRadius: cardRadius,
                )
              : null,
          padding: EdgeInsets.symmetric(
            horizontal: 2,
            vertical: art == null ? 14 : 5,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              name,
              maxLines: 1,
              style: label.copyWith(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: art == null && selected ? chalk : textColor,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class Section extends StatelessWidget {
  const Section(this.title, {super.key, this.trailing, this.top = 22});
  final String title;
  final Widget? trailing;
  final double top;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: 10),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 9,
      runSpacing: 4,
      children: [
        Text(title, style: display(18)),
        ?trailing,
      ],
    ),
  );
}

// Finer controls stay folded, but say what they are set to.
class Fold extends StatefulWidget {
  const Fold(
    this.title, {
    super.key,
    required this.value,
    required this.child,
    this.open = false,
  });
  final String title, value;
  final Widget child;
  final bool open;
  @override
  State<Fold> createState() => _FoldState();
}

class _FoldState extends State<Fold> {
  late bool _open = widget.open;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 10),
      const Divider(),
      Semantics(
        expanded: _open,
        button: true,
        child: InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(widget.title, style: display(18)),
                      Text(widget.value, style: caption),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: _open ? .5 : 0,
                  duration: pace(context, 180),
                  child: const Icon(Icons.keyboard_arrow_down_rounded),
                ),
              ],
            ),
          ),
        ),
      ),
      ClipRect(
        child: AnimatedSize(
          duration: still(context)
              ? const Duration(milliseconds: 1)
              : const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: widget.child,
                )
              : const SizedBox(width: double.infinity),
        ),
      ),
    ],
  );
}

class Tune extends StatelessWidget {
  const Tune(
    this.title,
    this.value,
    this.onChange, {
    super.key,
    this.onEnd,
    this.low = 0,
    this.high = 1,
    this.unit,
    this.disabled = false,
  });
  final double low, high, value;
  final String title;
  final String? unit;
  final bool disabled;
  final ValueChanged<double> onChange;
  final VoidCallback? onEnd;
  @override
  Widget build(BuildContext context) {
    final shown = unit ?? '${(value * 100).round()}%';
    return Semantics(
      label: title,
      child: Row(
        children: [
          SizedBox(
            width: 74,
            child: Text(title, style: label.copyWith(fontSize: 13.5)),
          ),
          Expanded(
            child: Slider(
              value: value.clamp(low, high),
              min: low,
              max: high,
              onChanged: disabled ? null : onChange,
              onChangeEnd: onEnd == null ? null : (_) => onEnd!(),
              semanticFormatterCallback: (_) => shown,
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(
              shown,
              textAlign: TextAlign.end,
              maxLines: 1,
              style: caption.copyWith(
                color: ember,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Paints extends StatelessWidget {
  const Paints(
    this.palette,
    this.value,
    this.onChange, {
    super.key,
    this.custom = true,
    this.strip = false,
  });
  final List<int> palette;
  final int value;
  final ValueChanged<int> onChange;
  final bool custom, strip;
  @override
  Widget build(BuildContext context) {
    final choices = [...palette, if (!palette.contains(value)) value];
    final wells = [
      for (final v in choices)
        Semantics(
          selected: v == value,
          child: IconButton(
            tooltip:
                'Colour #${v.toRadixString(16).substring(2).toUpperCase()}',
            padding: EdgeInsets.zero,
            onPressed: () => onChange(v),
            icon: AnimatedContainer(
              duration: pace(context, 150),
              width: v == value ? 38 : 32,
              height: v == value ? 38 : 32,
              // A dab of enamel, not a flat dot.
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-.35, -.45),
                  radius: .95,
                  colors: [
                    blend(Color(v), white, .42),
                    Color(v),
                    blend(Color(v), ink, .2),
                  ],
                ),
                border: Border.all(
                  width: v == value ? 3 : 1,
                  color: v == value ? textColor : const Color(0x33000000),
                ),
              ),
              child: v == value
                  ? Icon(
                      Icons.check_rounded,
                      size: 19,
                      color: Color(v).computeLuminance() > .35 ? night : white,
                    )
                  : null,
            ),
          ),
        ),
      if (custom)
        IconButton(
          tooltip: 'Mix a colour',
          icon: const Icon(Icons.colorize_rounded),
          onPressed: () async {
            final chosen = await showDialog<int>(
              context: context,
              builder: (_) => _Mix(value),
            );
            if (context.mounted && chosen != null) onChange(chosen);
          },
        ),
    ];
    if (strip) {
      return SizedBox(
        height: 50,
        child: ListView(scrollDirection: Axis.horizontal, children: wells),
      );
    }
    return Wrap(spacing: 1, runSpacing: 3, children: wells);
  }
}

class _Mix extends StatefulWidget {
  const _Mix(this.start);
  final int start;
  @override
  State<_Mix> createState() => _MixState();
}

class _MixState extends State<_Mix> {
  late HSVColor hsv = HSVColor.fromColor(Color(widget.start));
  String get hex =>
      hsv.toColor().toARGB32().toRadixString(16).substring(2).toUpperCase();
  late final field = TextEditingController(text: hex);
  void adjust(HSVColor next) {
    setState(() {
      hsv = next;
      field.text = hex;
    });
  }

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.all(12),
    title: Text('Mix a colour', style: display(24)),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 350,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 62,
              decoration: BoxDecoration(
                color: hsv.toColor(),
                borderRadius: cardRadius,
              ),
            ),
            const SizedBox(height: 10),
            Tune(
              'Hue',
              hsv.hue,
              (v) => adjust(hsv.withHue(v)),
              high: 360,
              unit: '${hsv.hue.round()}°',
            ),
            Tune(
              'Richness',
              hsv.saturation,
              (v) => adjust(hsv.withSaturation(v)),
            ),
            Tune('Light', hsv.value, (v) => adjust(hsv.withValue(v))),
            const SizedBox(height: 8),
            TextField(
              controller: field,
              decoration: const InputDecoration(
                labelText: 'Colour hex',
                prefixText: '#',
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F]')),
                LengthLimitingTextInputFormatter(6),
              ],
              onChanged: (v) => setState(() {
                if (v.length == 6) {
                  hsv = HSVColor.fromColor(Color(int.parse('ff$v', radix: 16)));
                }
              }),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: field.text.length != 6
            ? null
            : () => Navigator.pop(context, hsv.toColor().toARGB32()),
        child: const Text('Use colour'),
      ),
    ],
  );
}

// A handful of sparks for the moments that earn them.
class Burst extends StatefulWidget {
  const Burst({super.key});
  @override
  State<Burst> createState() => BurstState();
}

class BurstState extends State<Burst> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );
  Offset? _at;
  int _seed = 0;
  bool _small = false;
  // Without a point, sparks rise across the whole scene.
  void fire([Offset? at]) {
    if (!mounted || still(context)) return;
    setState(() {
      _at = at;
      _small = at != null;
      _seed++;
    });
    _run.forward(from: 0);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _Sparks(_run, _at, _seed, _small),
      ),
    ),
  );
}

class _Sparks extends CustomPainter {
  _Sparks(this.run, this.at, this.seed, this.small) : super(repaint: run);
  final Animation<double> run;
  final Offset? at;
  final int seed;
  final bool small;
  @override
  void paint(Canvas c, Size size) {
    if (run.value == 0 || run.value == 1) return;
    final t = Curves.easeOutCubic.transform(run.value);
    final r = math.Random(seed);
    final from = at ?? Offset(size.width / 2, size.height * .56);
    final reach = small ? 74.0 : size.shortestSide * .62;
    for (int i = 0; i < (small ? 14 : 46); i++) {
      final angle = r.nextDouble() * math.pi * 2;
      final far = reach * (.35 + r.nextDouble() * .75) * t;
      final p =
          from +
          Offset.fromDirection(angle, far) +
          Offset(0, (small ? 16 : 46) * run.value * run.value);
      final life = (1 - run.value) * (.5 + r.nextDouble() * .5);
      final s = (small ? 5 : 9) * (.4 + r.nextDouble()) * life;
      star(
        c,
        p,
        s + 1,
        fade(i % 3 == 0 ? white : amber, life * 1.5),
        inner: .24,
      );
    }
  }

  @override
  bool shouldRepaint(_Sparks old) => old.seed != seed || old.at != at;
}
