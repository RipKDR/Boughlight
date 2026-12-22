import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

enum Tree {
  fir('Alpine fir'),
  frost('Snow pine'),
  ribbon('Silk spiral'),
  orbit('Orrery'),
  paper('Origami'),
  cactus('Cactus'),
  crystal('Prism'),
  coral('Sea fan'),
  manor('Sugar house'),
  balloon('Night balloon'),
  stag('Evergreen stag'),
  candles('Candelabra');

  const Tree(this.label);
  final String label;

  // Every centrepiece shares one ornament map: u runs across (-1 to 1) and v
  // runs down (0 to 1). Switching shape rehangs the same trimmings to fit.
  Offset place(double u, double v) {
    switch (this) {
      case balloon:
        final y = .135 + .43 * v;
        return Offset(.5 + u * _girth(y), y);
      case stag:
        if (v > .74) return Offset(.5 + u * .2, .8 + (v - .74) * .4);
        final side = u < 0 ? -1 : 1;
        return Offset(.5 + side * (.13 + .31 * u.abs()), .17 + .4 * v);
      default:
        final y = .19 + .665 * v;
        return Offset(.5 + u * (.06 + .38 * y), y);
    }
  }

  (double, double) _locate(double x, double y) {
    final dx = x - .5;
    final (u, v) = switch (this) {
      balloon => (dx / math.max(.08, _girth(y)), (y - .135) / .43),
      stag =>
        y > .7
            ? (dx / .2, .74 + (y - .8) / .4)
            : ((dx.abs() - .13) / .31 * (dx < 0 ? -1 : 1), (y - .17) / .4),
      _ => (dx / (.06 + .38 * y), (y - .19) / .665),
    };
    return (u.clamp(-1.0, 1.0), v.clamp(0.0, 1.0));
  }

  static double _girth(double y) =>
      .37 * math.sqrt(math.max(.04, 1 - math.pow((y - .35) / .3, 2)));

  bool get _cone => this != balloon && this != stag;
  Offset rehang(Tree next, Offset p) {
    if (_cone && next._cone || next == this) return p;
    final (u, v) = _locate(p.dx, p.dy);
    return next.place(u, v);
  }
}

enum Sky {
  village('First snow', 0xff07182b, 0xff42698b, 0xffd5b6af),
  aurora('Northern lights', 0xff06132a, 0xff146375, 0xff70c6b1),
  dusk('Apricot dusk', 0xff452c62, 0xffe57982, 0xffffd298),
  cosmos('Stardust', 0xff0a0828, 0xff473878, 0xffb485ad),
  desert('Canyon', 0xff192642, 0xffb64c50, 0xfff8c174),
  tide('Under the ice', 0xff063e51, 0xff095571, 0xff04233b),
  noir('Velvet night', 0xff080f14, 0xff142e31, 0xff41635b),
  dawn('Blush morning', 0xff817db6, 0xffe7b3bb, 0xffffdfb6),
  town('Rooftops', 0xff0b1430, 0xff2c3f6e, 0xffe49a6a),
  sugar('Sugar hills', 0xff6d64b4, 0xfff0a3c0, 0xffffe6cd),
  parlour('Fireside', 0xff10231f, 0xff1d4038, 0xffc77f45);

  const Sky(this.label, this.zenith, this.mid, this.rim);
  final String label;
  final int zenith, mid, rim;
}

enum Garland {
  bulbs('Firefly'),
  pearl('Pearls'),
  bow('Satin'),
  none('Bare');

  const Garland(this.label);
  final String label;
}

enum Topper {
  star('Star'),
  moon('Moon'),
  bow('Bow'),
  planet('Planet'),
  snow('Snowflake'),
  none('None');

  const Topper(this.label);
  final String label;
}

enum Weather {
  snow('Snow'),
  spark('Fireflies'),
  petals('Petals'),
  stars('Meteors'),
  bubbles('Bubbles'),
  clear('Clear');

  const Weather(this.label);
  final String label;
}

enum Lights {
  honey('Candlelight', [0xffffca68, 0xffffedb3, 0xffff9e4e]),
  carnival('Carnival', [
    0xffff5856,
    0xffffd365,
    0xff62efc7,
    0xffa9a2ff,
    0xffff88a8,
  ]),
  ice('Glacier', [0xff8cecff, 0xffdcf3ff, 0xffa5bcff]),
  berry('Cranberry', [0xffff576d, 0xffffa1ad, 0xffffdb84]),
  plum('Ultraviolet', [0xff9e75ff, 0xffff88ef, 0xff78ebff]),
  mint('Peppermint', [0xff5fffb6, 0xfffff8cb, 0xff80ffd5]);

  const Lights(this.label, this.colors);
  final String label;
  final List<int> colors;
}

enum Kind {
  globe('Glass'),
  stripe('Ribbon ball'),
  drop('Finial'),
  star('Star'),
  snow('Snowflake'),
  cane('Candy cane'),
  present('Present'),
  bell('Bell'),
  bow('Bow'),
  heart('Heart'),
  ginger('Gingerbread'),
  lantern('Lantern'),
  mushroom('Toadstool'),
  moon('Moon'),
  planet('Saturn'),
  ufo('Flying saucer'),
  ghost('Ghost'),
  pickle('Pickle'),
  pizza('Pizza'),
  duck('Rubber duck'),
  cat('Cat'),
  jelly('Jellyfish'),
  eye('Evil eye'),
  record('Vinyl'),
  locket('Keepsake'),
  tear('Teardrop'),
  onion('Onion dome'),
  gem('Faceted drop'),
  acorn('Acorn'),
  horse('Dala horse'),
  robin('Robin'),
  mitten('Mitten'),
  orange('Orange slice'),
  soldier('Nutcracker'),
  fox('Sleepy fox'),
  pinecone('Pine cone'),
  cocoa('Cocoa');

  const Kind(this.label);
  final String label;

  // Glass that can carry a painted pattern, a second colour and initials.
  bool get blown => switch (this) {
    globe || drop || heart || bell || tear || onion || gem || acorn => true,
    _ => false,
  };
}

enum Pattern {
  plain('Plain'),
  candy('Candy stripe'),
  dots('Polka dot'),
  zigzag('Zigzag'),
  stars('Starry'),
  check('Gingham'),
  sprig('Sprig'),
  nordic('Fair Isle'),
  frost('Snow cap');

  const Pattern(this.label);
  final String label;
}

const swatches = <int>[
  0xffed464c,
  0xffffae46,
  0xffffd378,
  0xfffff2d4,
  0xff51cda1,
  0xff51dfec,
  0xff5593ee,
  0xffae8aff,
  0xffff8db9,
  0xff804033,
  0xff172344,
];
const greens = <int>[
  0xff1e6757,
  0xff326b89,
  0xff72b6b1,
  0xff8856a6,
  0xffc65469,
  0xffce9154,
  0xffc0cce1,
  0xff396c39,
];
const int cream = 0xfffff2d4;
const int maxLightDots = 150;
const int maxCharms = 96;
const int maxPictures = 8;
const int maxSceneBytes = 3 * 1024 * 1024;

// Positions are fractions of the tree's width and height, not screen pixels.
class Charm {
  const Charm(
    this.kind,
    this.x,
    this.y,
    this.color, {
    this.scale = 1,
    this.angle = 0,
    this.text = '',
    this.image = '',
    this.pattern = Pattern.plain,
    this.accent = cream,
  });
  final Kind kind;
  final double x, y, scale, angle;
  final int color, accent;
  final Pattern pattern;
  final String text;
  // A cropped, metadata-free PNG. Drawing and photo lockets share this format.
  final String image;
  String get label => text.isEmpty ? kind.label : '$text ${kind.label}';
  Charm copy({
    Kind? kind,
    double? x,
    double? y,
    double? scale,
    double? angle,
    int? color,
    String? text,
    String? image,
    Pattern? pattern,
    int? accent,
  }) => Charm(
    kind ?? this.kind,
    (x ?? this.x).clamp(.045, .955),
    (y ?? this.y).clamp(.045, .955),
    color ?? this.color,
    scale: (scale ?? this.scale).clamp(.45, 2.3),
    angle: (angle ?? this.angle).clamp(-math.pi, math.pi),
    text: text ?? this.text,
    image: image ?? this.image,
    pattern: pattern ?? this.pattern,
    accent: accent ?? this.accent,
  );

  Map<String, Object> toMap(Map<String, int> images) => {
    'kind': kind.name,
    'x': x,
    'y': y,
    'size': scale,
    'angle': angle,
    'color': color,
    if (text.isNotEmpty) 'text': text,
    if (pattern != Pattern.plain) 'pattern': pattern.name,
    if (accent != cream) 'accent': accent,
    if (image.isNotEmpty) 'image': images[image]!,
  };

  factory Charm.read(Map<String, dynamic> data, List<String> images) {
    final index = data['image'];
    if (index != null &&
        (index is! int || index < 0 || index >= images.length)) {
      throw const FormatException('Broken picture reference');
    }
    return Charm(
      Kind.values.byName(data['kind'] as String),
      _number(data, 'x', .045, .955),
      _number(data, 'y', .045, .955),
      _rgb(data['color']),
      scale: _number(data, 'size', .45, 2.3),
      angle: _number(data, 'angle', -math.pi, math.pi),
      text: _line(data['text'] ?? '', 24),
      image: index == null ? '' : images[index as int],
      // Added in 2.0. Older codes simply have plain glass.
      pattern: data['pattern'] == null
          ? Pattern.plain
          : Pattern.values.byName(data['pattern'] as String),
      accent: data['accent'] == null ? cream : _rgb(data['accent']),
    );
  }
}

double _number(Map<String, dynamic> data, String key, double min, double max) {
  final v = data[key];
  if (v is! num || !v.isFinite || v < min || v > max) {
    throw FormatException('Invalid $key');
  }
  return v.toDouble();
}

int _rgb(Object? v) {
  if (v is! int || v < 0xff000000 || v > 0xffffffff) {
    throw const FormatException('Invalid color');
  }
  return v;
}

// Editor fields and pasted scene codes use the same caption boundary.
bool isValidText(Object? value, int limit) =>
    value is String &&
    value.length <= limit &&
    !value.contains(RegExp(r'[\x00-\x1f]'));

String _line(Object? v, int limit) {
  if (!isValidText(v, limit)) throw const FormatException('Invalid label');
  return v as String;
}

class Scene {
  const Scene({
    this.name = 'First snow',
    this.tree = Tree.fir,
    this.sky = Sky.village,
    this.foliage = 0xff1e6757,
    this.garland = Garland.bulbs,
    this.lights = Lights.honey,
    this.weather = Weather.snow,
    this.topper = Topper.star,
    this.glow = .82,
    this.amount = .56,
    this.speed = .65,
    this.height = .88,
    this.shift = 0,
    this.seed = 42,
    this.trails = const [],
    this.charms = const [],
  });
  final String name;
  final Tree tree;
  final Sky sky;
  final int foliage, seed;
  final Lights lights;
  final Weather weather;
  final Topper topper;
  final Garland garland;
  final double glow, amount, speed, height, shift;
  final List<Charm> charms;
  final List<List<Offset>> trails;
  bool get moves =>
      speed > 0 &&
      ((amount > 0 && weather != Weather.clear) ||
          (glow > 0 &&
              (tree == Tree.candles ||
                  tree == Tree.balloon ||
                  garland != Garland.none ||
                  topper != Topper.none ||
                  trails.isNotEmpty)));

  Scene copy({
    String? name,
    Tree? tree,
    Sky? sky,
    int? foliage,
    int? seed,
    Lights? lights,
    Weather? weather,
    Topper? topper,
    Garland? garland,
    double? glow,
    double? amount,
    double? speed,
    double? height,
    double? shift,
    List<List<Offset>>? trails,
    List<Charm>? charms,
  }) => Scene(
    name: name ?? this.name,
    tree: tree ?? this.tree,
    sky: sky ?? this.sky,
    foliage: foliage ?? this.foliage,
    seed: seed ?? this.seed,
    lights: lights ?? this.lights,
    weather: weather ?? this.weather,
    topper: topper ?? this.topper,
    garland: garland ?? this.garland,
    glow: glow ?? this.glow,
    amount: amount ?? this.amount,
    speed: speed ?? this.speed,
    height: height ?? this.height,
    shift: shift ?? this.shift,
    trails: trails == null
        ? this.trails
        : List.unmodifiable(
            trails.map((line) => List<Offset>.unmodifiable(line)),
          ),
    charms: charms == null ? this.charms : List.unmodifiable(charms),
  );

  Scene onTree(Tree next) => copy(
    tree: next,
    charms: [
      for (final c in charms)
        () {
          final p = tree.rehang(next, Offset(c.x, c.y));
          return c.copy(x: p.dx, y: p.dy);
        }(),
    ],
  );

  Scene replace(int index, Charm charm) =>
      copy(charms: List.of(charms)..[index] = charm);
  Scene remove(int index) => copy(charms: List.of(charms)..removeAt(index));
  Set<String> get images => {
    for (final c in charms)
      if (c.image.isNotEmpty) c.image,
  };

  Scene add(Charm charm) {
    if (charms.length >= maxCharms) {
      throw const FormatException('Make room by removing an ornament.');
    }
    if (charm.image.isNotEmpty &&
        {...images, charm.image}.length > maxPictures) {
      throw const FormatException(
        'Eight unique pictures per scene. Reuse one or remove a picture.',
      );
    }
    return copy(charms: [...charms, charm]);
  }

  // Prefer open branches. Repeated taps never stack new charms at one point.
  Offset nextSpot() {
    final rng = math.Random(seed + charms.length);
    var best = const Offset(.5, .5);
    var distance = -1.0;
    for (int i = 0; i < 55; i++) {
      final v = rng.nextDouble();
      final p = tree.place(rng.nextDouble() * 2 - 1, v);
      final d = charms.fold(
        1.0,
        (double d, c) => math.min(d, (p - Offset(c.x, c.y)).distanceSquared),
      );
      if (d > distance) {
        best = p;
        distance = d;
      }
    }
    return best;
  }

  String encode() {
    final atlas = <String, int>{};
    for (final key in images) {
      atlas[key] = atlas.length;
    }
    final text = jsonEncode({
      'v': 1,
      'name': name,
      'seed': seed,
      'tree': tree.name,
      'sky': sky.name,
      'foliage': foliage,
      'lights': lights.name,
      'weather': weather.name,
      'topper': topper.name,
      'garland': garland.name,
      'glow': glow,
      'amount': amount,
      'speed': speed,
      'height': height,
      'shift': shift,
      if (trails.isNotEmpty)
        'trails': [
          for (final line in trails)
            [
              for (final p in line) [p.dx, p.dy],
            ],
        ],
      'pictures': atlas.keys.toList(),
      'charms': [for (final c in charms) c.toMap(atlas)],
    });
    if (utf8.encode(text).length > maxSceneBytes) {
      throw const FormatException('Scene is too large.');
    }
    return text;
  }

  factory Scene.decode(String raw) {
    if (raw.length > maxSceneBytes || utf8.encode(raw).length > maxSceneBytes) {
      throw const FormatException('Scene is too large.');
    }
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (data['v'] != 1) {
        throw const FormatException('Unsupported scene format');
      }
      final pictures = (data['pictures'] as List).cast<String>();
      final items = data['charms'] as List;
      if (pictures.length > maxPictures || items.length > maxCharms) {
        throw const FormatException('Too many items');
      }
      for (final s in pictures) {
        if (s.length > 350000 || !s.startsWith('iVBORw0KGgo')) {
          throw const FormatException('Invalid locket');
        }
        final bytes = base64Decode(s);
        if (bytes.length < 32 ||
            bytes.buffer.asByteData().getUint32(16) != portraitSize ||
            bytes.buffer.asByteData().getUint32(20) != portraitSize) {
          throw const FormatException('Unexpected locket size');
        }
      }
      final trails = <List<Offset>>[];
      int dots = 0;
      for (final line in (data['trails'] ?? const []) as List) {
        if (line is! List ||
            line.isEmpty ||
            (dots += line.length) > maxLightDots) {
          throw const FormatException('Invalid light trail');
        }
        final points = <Offset>[];
        for (final point in line) {
          if (point is! List || point.length != 2) {
            throw const FormatException('Invalid fairy light');
          }
          final p = Offset(
            (point[0] as num).toDouble(),
            (point[1] as num).toDouble(),
          );
          if (!p.isFinite || p.dx.abs() > 380 || p.dy < 0 || p.dy > 1000) {
            throw const FormatException('Fairy light out of range');
          }
          points.add(p);
        }
        trails.add(List.unmodifiable(points));
      }
      return Scene(
        trails: List.unmodifiable(trails),
        name: _line(data['name'], 80),
        seed: _number(data, 'seed', 0, 0x7fffffff).toInt(),
        tree: Tree.values.byName(data['tree']),
        sky: Sky.values.byName(data['sky']),
        foliage: _rgb(data['foliage']),
        lights: Lights.values.byName(data['lights']),
        weather: Weather.values.byName(data['weather']),
        garland: Garland.values.byName(data['garland']),
        topper: Topper.values.byName(data['topper']),
        glow: _number(data, 'glow', 0, 1),
        amount: _number(data, 'amount', 0, 1),
        speed: _number(data, 'speed', 0, 1.5),
        height: _number(data, 'height', .5, 1),
        shift: _number(data, 'shift', -1, 1),
        charms: List.unmodifiable(
          items.map((m) => Charm.read(m as Map<String, dynamic>, pictures)),
        ),
      );
    } on FormatException {
      rethrow;
    } on Object {
      throw const FormatException('Invalid scene');
    }
  }
}

const portraitSize = 224;

const _positions = [
  (.47, .19),
  (.41, .30),
  (.60, .325),
  (.50, .40),
  (.33, .465),
  (.65, .492),
  (.435, .56),
  (.567, .61),
  (.275, .635),
  (.752, .659),
  (.345, .715),
  (.485, .755),
  (.675, .775),
  (.185, .827),
  (.59, .841),
  (.765, .812),
  (.39, .852),
];
const _looks = [
  Scene(),
  Scene(
    name: 'Polar express',
    tree: Tree.frost,
    sky: Sky.aurora,
    foliage: 0xff326b89,
    lights: Lights.ice,
    topper: Topper.snow,
    garland: Garland.pearl,
    seed: 11,
  ),
  Scene(
    name: 'Sugar plum',
    tree: Tree.ribbon,
    sky: Sky.dusk,
    foliage: 0xffc65469,
    lights: Lights.berry,
    weather: Weather.petals,
    topper: Topper.bow,
    seed: 26,
  ),
  Scene(
    name: 'Small universe',
    tree: Tree.orbit,
    sky: Sky.cosmos,
    foliage: 0xff8856a6,
    lights: Lights.plum,
    weather: Weather.stars,
    topper: Topper.planet,
    seed: 83,
    glow: .55,
    amount: .39,
  ),
  Scene(
    name: 'Cactus club',
    tree: Tree.cactus,
    sky: Sky.desert,
    foliage: 0xff51cda1,
    lights: Lights.carnival,
    weather: Weather.spark,
    topper: Topper.star,
    seed: 57,
    glow: .69,
  ),
  Scene(
    name: 'Folded wishes',
    tree: Tree.paper,
    sky: Sky.dawn,
    foliage: 0xff72b6b1,
    garland: Garland.bow,
    weather: Weather.petals,
    seed: 7,
  ),
  Scene(
    name: 'The deep',
    tree: Tree.coral,
    sky: Sky.tide,
    foliage: 0xffed6469,
    weather: Weather.bubbles,
    lights: Lights.mint,
    topper: Topper.star,
    seed: 74,
    glow: .54,
    amount: .35,
  ),
  Scene(
    name: 'Sugar house',
    tree: Tree.manor,
    sky: Sky.sugar,
    foliage: 0xffd8537a,
    lights: Lights.carnival,
    topper: Topper.star,
    seed: 38,
    glow: .74,
  ),
  Scene(
    name: 'Night flight',
    tree: Tree.balloon,
    sky: Sky.town,
    foliage: 0xffb8323f,
    lights: Lights.honey,
    topper: Topper.star,
    seed: 63,
    height: .93,
  ),
  Scene(
    name: 'The old forest',
    tree: Tree.stag,
    sky: Sky.aurora,
    foliage: 0xff1e6757,
    lights: Lights.honey,
    topper: Topper.star,
    seed: 19,
    height: .94,
  ),
  Scene(
    name: 'Midnight supper',
    tree: Tree.candles,
    sky: Sky.parlour,
    foliage: 0xff396c39,
    lights: Lights.honey,
    garland: Garland.none,
    weather: Weather.spark,
    amount: .22,
    seed: 5,
  ),
  Scene(
    name: 'Glass chapel',
    tree: Tree.crystal,
    sky: Sky.noir,
    foliage: 0xff72b6b1,
    lights: Lights.honey,
    garland: Garland.pearl,
    weather: Weather.spark,
    seed: 91,
  ),
];
const _classic = [
  Kind.globe,
  Kind.stripe,
  Kind.globe,
  Kind.star,
  Kind.bow,
  Kind.drop,
  Kind.globe,
  Kind.bell,
  Kind.cane,
  Kind.globe,
  Kind.stripe,
  Kind.globe,
  Kind.snow,
  Kind.drop,
  Kind.globe,
  Kind.present,
  Kind.globe,
];
const _groups = [
  _classic,
  [Kind.snow, Kind.globe, Kind.drop, Kind.star],
  [Kind.heart, Kind.stripe, Kind.bow, Kind.globe],
  [Kind.planet, Kind.star, Kind.ufo, Kind.moon],
  [Kind.pickle, Kind.bell, Kind.star, Kind.cat, Kind.stripe, Kind.cane],
  [Kind.present, Kind.cane, Kind.ginger, Kind.mushroom],
  [Kind.jelly, Kind.globe, Kind.drop, Kind.star],
  [Kind.cane, Kind.ginger, Kind.heart, Kind.stripe, Kind.mushroom],
  [Kind.star, Kind.tear, Kind.globe, Kind.moon],
  [Kind.robin, Kind.pinecone, Kind.globe, Kind.orange, Kind.bell],
  [Kind.gem, Kind.drop, Kind.orange, Kind.tear],
  [Kind.drop, Kind.lantern, Kind.snow, Kind.star],
];
const _palettes = [
  [0, 2, 0, 3, 0, 2, 0, 2, 3, 0, 2, 0, 3, 2, 0, 0, 2],
  [5, 3, 6, 2],
  [8, 3, 0, 2],
  [7, 2, 5, 8],
  [4, 1, 8, 5],
  [0, 2, 8, 3],
  [8, 5, 2, 4],
  [0, 8, 4, 3, 2],
  [2, 3, 0, 2],
  [0, 2, 0, 1, 2],
  [2, 3, 0, 2],
  [4, 2, 5, 3],
];
final presets = List<Scene>.unmodifiable(
  List.generate(_looks.length, (i) {
    final kinds = _groups[i];
    final colors = _palettes[i];
    return _looks[i].copy(
      charms: [
        for (final (j, p) in _positions.indexed)
          if (!(i == 4 || i == 6) || ![3, 6, 9, 12, 16].contains(j))
            Charm(
              kinds[j % kinds.length],
              Tree.fir.rehang(_looks[i].tree, Offset(p.$1, p.$2)).dx,
              Tree.fir.rehang(_looks[i].tree, Offset(p.$1, p.$2)).dy,
              swatches[colors[j % colors.length]],
              scale: j == 0 ? .78 : .91 + .14 * math.sin(j * 8.1 + i),
              angle: math.sin(j * 3.9 + i) * .17,
            ),
      ],
    );
  }),
);
