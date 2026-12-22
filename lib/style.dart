import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ornaments.dart';

const shell = Color(0xff0b181d);
const panel = Color(0xff102126);
const raised = Color(0xff1b3035);
const outline = Color(0xff32484b);
const textColor = Color(0xfffbf6e8);
const soft = Color(0xffb5c7c7);
const butter = Color(0xffffd596);
const mint = Color(0xff85e3c7);
const rose = Color(0xffffa7a3);
const cardRadius = BorderRadius.all(Radius.circular(16));
const pill = BorderRadius.all(Radius.circular(44));
const caption = TextStyle(
  fontSize: 13,
  color: soft,
  fontWeight: FontWeight.w500,
  height: 1.4,
);
const label = TextStyle(
  fontSize: 14,
  color: textColor,
  fontWeight: FontWeight.w600,
);
TextStyle display(double size) => TextStyle(
  fontFamily: 'Fraunces',
  fontSize: size,
  height: 1.12,
  fontWeight: FontWeight.w500,
  letterSpacing: -.55,
  color: textColor,
);
ThemeData boughTheme() {
  final colors =
      ColorScheme.fromSeed(
        seedColor: mint,
        brightness: Brightness.dark,
      ).copyWith(
        primary: butter,
        onPrimary: shell,
        secondary: mint,
        surface: panel,
        onSurface: textColor,
        onSurfaceVariant: soft,
        outline: outline,
        error: rose,
      );
  const hit = Size(48, 48);
  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    fontFamily: 'DM Sans',
    scaffoldBackgroundColor: shell,
    iconTheme: const IconThemeData(color: textColor, size: 22),
    focusColor: fade(mint, .31),
    dividerTheme: const DividerThemeData(color: outline, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: hit,
        padding: const EdgeInsets.symmetric(horizontal: 19),
        textStyle: label.copyWith(
          fontFamily: 'DM Sans',
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: hit,
        side: const BorderSide(color: outline),
        foregroundColor: textColor,
        padding: const EdgeInsets.symmetric(horizontal: 15),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: hit,
        foregroundColor: textColor,
        iconSize: 22,
        disabledForegroundColor: fade(soft, .48),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: hit),
    ),
    sliderTheme: const SliderThemeData(
      trackHeight: 4,
      activeTrackColor: butter,
      inactiveTrackColor: outline,
      thumbColor: butter,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7.5),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(26)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: textColor,
      contentTextStyle: TextStyle(
        fontFamily: 'DM Sans',
        color: shell,
        fontSize: 14,
      ),
      behavior: SnackBarBehavior.floating,
      actionTextColor: Color(0xff1d5449),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: shell,
      border: OutlineInputBorder(
        borderRadius: cardRadius,
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: cardRadius,
        borderSide: const BorderSide(color: butter),
      ),
    ),
  );
}

class BoughMark extends CustomPainter {
  const BoughMark();
  @override
  void paint(Canvas c, Size size) {
    c.translate(size.width / 2, size.height / 2);
    c.scale(size.shortestSide / 48);
    star(c, const Offset(0, -16), 7.8, butter, inner: .31);
    for (int i = 0; i < 3; i++) {
      final w = 9 + i * 4.7, y = 1.3 + i * 7.0;
      c.drawPath(
        Path()
          ..moveTo(-w, y)
          ..quadraticBezierTo(-4, y + 1, 0, y - 8)
          ..quadraticBezierTo(5, y + 1, w, y),
        pen(i == 1 ? mint : butter, 3.1),
      );
    }
    c.drawCircle(const Offset(0, 19), 2.3, fill(butter));
  }

  @override
  bool shouldRepaint(BoughMark old) => false;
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

class Option extends StatelessWidget {
  const Option(
    this.name, {
    super.key,
    required this.onTap,
    this.selected = false,
    this.art,
    this.full = false,
    this.height = 65,
  });
  final String name;
  final bool selected, full;
  final Widget? art;
  final VoidCallback onTap;
  final double height;
  @override
  Widget build(BuildContext context) {
    final edge = selected ? butter : Colors.transparent;
    return Semantics(
      button: true,
      onTap: onTap,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: Tooltip(
        message: name,
        child: Material(
          color: selected ? const Color(0xff33423e) : raised,
          shape: RoundedRectangleBorder(
            borderRadius: cardRadius,
            side: BorderSide(color: edge, width: 1.6),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (art != null)
                      Padding(
                        padding: EdgeInsets.all(full ? 2 : 6),
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(14),
                          ),
                          child: SizedBox(
                            height: height,
                            child: RepaintBoundary(child: art!),
                          ),
                        ),
                      ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        4,
                        art == null ? 14 : 2,
                        4,
                        art == null ? 14 : 9,
                      ),
                      child: Text(
                        name,
                        style: label.copyWith(
                          color: selected ? butter : textColor,
                          fontSize: 13,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
                if (selected && art != null)
                  const Positioned(
                    top: 6,
                    right: 6,
                    child: CircleAvatar(
                      backgroundColor: butter,
                      radius: 9,
                      child: Icon(Icons.check_rounded, color: shell, size: 14),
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

class Section extends StatelessWidget {
  const Section(this.title, {super.key, this.trailing, this.top = 20});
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
        Text(title, style: label),
        ?trailing,
      ],
    ),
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
            width: 82,
            child: Text(title, style: label.copyWith(fontSize: 13)),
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
            width: 55,
            child: Text(
              shown,
              textAlign: TextAlign.end,
              maxLines: 1,
              style: caption.copyWith(
                color: butter,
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
  });
  final List<int> palette;
  final int value;
  final ValueChanged<int> onChange;
  final bool custom;
  @override
  Widget build(BuildContext context) {
    final choices = [...palette, if (!palette.contains(value)) value];
    return Wrap(
      spacing: 1,
      runSpacing: 3,
      children: [
        for (final v in choices)
          Semantics(
            selected: v == value,
            child: IconButton(
              tooltip:
                  'Colour #${v.toRadixString(16).substring(2).toUpperCase()}',
              padding: EdgeInsets.zero,
              onPressed: () => onChange(v),
              icon: Container(
                width: 33,
                height: 33,
                decoration: BoxDecoration(
                  color: Color(v),
                  shape: BoxShape.circle,
                  border: Border.all(
                    width: v == value ? 2.5 : 1,
                    color: v == value ? textColor : fade(white, .25),
                  ),
                ),
                child: v == value
                    ? Icon(
                        Icons.check_rounded,
                        size: 19,
                        color: Color(v).computeLuminance() > .35
                            ? shell
                            : white,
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
      ],
    );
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
              'Saturation',
              hsv.saturation,
              (v) => adjust(hsv.withSaturation(v)),
            ),
            Tune('Light', hsv.value, (v) => adjust(hsv.withValue(v))),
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
