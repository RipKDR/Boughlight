import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'scene.dart';

// A mood is a small art direction: a cast of shapes, worlds and colours that
// belong together. Rolling one always gives a composed scene, never a jumble.
class Mood {
  const Mood(
    this.name,
    this.line, {
    required this.cover,
    required this.trees,
    required this.skies,
    required this.foliage,
    required this.lights,
    required this.weather,
    required this.toppers,
    required this.garlands,
    required this.trim,
    required this.paint,
    required this.adjectives,
    required this.nouns,
  });
  final String name, line;
  final int cover;
  final List<Tree> trees;
  final List<Sky> skies;
  final List<int> foliage, paint;
  final List<Lights> lights;
  final List<Weather> weather;
  final List<Topper> toppers;
  final List<Garland> garlands;
  final List<(Kind, Pattern)> trim;
  final List<String> adjectives, nouns;

  Scene roll(int seed) {
    final r = math.Random(seed);
    T pick<T>(List<T> from) => from[r.nextInt(from.length)];
    final tree = pick(trees);
    // Three or four shapes and colours read as a set. More reads as clutter.
    final cast = (List.of(trim)..shuffle(r)).take(3 + r.nextInt(2)).toList();
    final colors = (List.of(paint)..shuffle(r)).take(3).toList();
    var scene = Scene(
      name: '${pick(adjectives)} ${pick(nouns)}',
      seed: seed,
      tree: tree,
      sky: pick(skies),
      foliage: pick(foliage),
      lights: pick(lights),
      weather: pick(weather),
      topper: pick(toppers),
      garland: pick(garlands),
      glow: .66 + r.nextDouble() * .3,
      amount: .3 + r.nextDouble() * .34,
      height: .86 + r.nextDouble() * .08,
    );
    final count = const [11, 15, 19][r.nextInt(3)];
    for (int i = 0; i < count; i++) {
      final (kind, pattern) = cast[i % cast.length];
      final spot = scene.nextSpot();
      scene = scene.add(
        Charm(
          kind,
          spot.dx,
          spot.dy,
          colors[(i * 2 + i ~/ 3) % colors.length],
          accent: colors.contains(cream) || i.isEven ? cream : 0xffffd378,
          pattern: kind.blown ? pattern : Pattern.plain,
          // Small at the crown, generous at the base, like a real tree.
          scale: .72 + spot.dy * .42 + r.nextDouble() * .16,
          angle: (r.nextDouble() - .5) * .3,
        ),
      );
    }
    return scene;
  }
}

const _red = 0xffb8323f, _gold = 0xffffd378, _amber = 0xffffae46;
const moods = <Mood>[
  Mood(
    'Hearthside',
    'Fir, brass and a fire that never goes out.',
    cover: 10,
    trees: [Tree.fir, Tree.candles, Tree.fir, Tree.frost],
    skies: [Sky.parlour, Sky.village, Sky.town],
    foliage: [0xff1e6757, 0xff396c39, 0xff24564a],
    lights: [Lights.honey],
    weather: [Weather.snow, Weather.spark],
    toppers: [Topper.star, Topper.bow],
    garlands: [Garland.bulbs, Garland.bow],
    trim: [
      (Kind.globe, Pattern.plain),
      (Kind.globe, Pattern.nordic),
      (Kind.orange, Pattern.plain),
      (Kind.bell, Pattern.plain),
      (Kind.bow, Pattern.plain),
      (Kind.pinecone, Pattern.plain),
      (Kind.tear, Pattern.candy),
    ],
    paint: [_red, _gold, cream, 0xff7d2230],
    adjectives: ['Copper', 'Slow', 'Candlelit', 'Woodsmoke', 'Velvet'],
    nouns: ['supper', 'evening', 'parlour', 'carol', 'embers'],
  ),
  Mood(
    'Sugar rush',
    'Gingerbread, gumdrops, absolutely no restraint.',
    cover: 7,
    trees: [Tree.manor, Tree.manor, Tree.ribbon],
    skies: [Sky.sugar, Sky.sugar, Sky.dawn],
    foliage: [0xffd8537a, 0xff58b8a4, 0xffc65469, 0xff8f6fd0],
    lights: [Lights.carnival, Lights.mint, Lights.berry],
    weather: [Weather.snow, Weather.petals],
    toppers: [Topper.star, Topper.bow],
    garlands: [Garland.bulbs, Garland.pearl],
    trim: [
      (Kind.cane, Pattern.plain),
      (Kind.ginger, Pattern.plain),
      (Kind.heart, Pattern.dots),
      (Kind.globe, Pattern.candy),
      (Kind.onion, Pattern.candy),
      (Kind.cocoa, Pattern.plain),
      (Kind.mushroom, Pattern.plain),
    ],
    paint: [0xffff8db9, 0xffed464c, 0xff51cda1, _gold, cream],
    adjectives: ['Pink', 'Frosted', 'Fizzy', 'Buttercream', 'Twice-iced'],
    nouns: ['riot', 'parade', 'pudding', 'daydream', 'chapel'],
  ),
  Mood(
    'Folk tale',
    'A stag, a fox, and the woods after dark.',
    cover: 9,
    trees: [Tree.stag, Tree.stag, Tree.fir, Tree.paper],
    skies: [Sky.aurora, Sky.dusk, Sky.village, Sky.noir],
    foliage: [0xff1e6757, 0xff396c39, 0xff326b89, 0xff24564a],
    lights: [Lights.honey, Lights.berry],
    weather: [Weather.snow, Weather.spark],
    toppers: [Topper.star, Topper.moon],
    garlands: [Garland.bulbs],
    trim: [
      (Kind.horse, Pattern.plain),
      (Kind.robin, Pattern.plain),
      (Kind.fox, Pattern.plain),
      (Kind.mitten, Pattern.plain),
      (Kind.pinecone, Pattern.plain),
      (Kind.soldier, Pattern.plain),
      (Kind.globe, Pattern.nordic),
      (Kind.acorn, Pattern.dots),
    ],
    paint: [_red, _amber, cream, 0xff3f7a8c],
    adjectives: ['Hollow', 'Wandering', 'Old', 'Antlered', 'Moonlit'],
    nouns: ['forest', 'fable', 'fox', 'crossing', 'winter'],
  ),
  Mood(
    'Night flight',
    'Above the rooftops, somewhere past midnight.',
    cover: 8,
    trees: [Tree.balloon, Tree.balloon, Tree.orbit],
    skies: [Sky.town, Sky.cosmos, Sky.dusk],
    foliage: [_red, 0xff326b89, 0xff8856a6, 0xffce9154],
    lights: [Lights.honey, Lights.plum, Lights.ice],
    weather: [Weather.stars, Weather.snow],
    toppers: [Topper.star, Topper.moon, Topper.planet],
    garlands: [Garland.bulbs, Garland.pearl],
    trim: [
      (Kind.star, Pattern.plain),
      (Kind.moon, Pattern.plain),
      (Kind.planet, Pattern.plain),
      (Kind.ufo, Pattern.plain),
      (Kind.globe, Pattern.stars),
      (Kind.tear, Pattern.stars),
    ],
    paint: [_gold, cream, 0xffae8aff, 0xff51dfec],
    adjectives: ['Late', 'Quiet', 'Runaway', 'High', 'Silver'],
    nouns: ['orbit', 'departure', 'altitude', 'comet', 'passage'],
  ),
  Mood(
    'Quiet glass',
    'Almost nothing, beautifully lit.',
    cover: 11,
    trees: [Tree.crystal, Tree.frost, Tree.paper, Tree.candles],
    skies: [Sky.noir, Sky.dawn, Sky.aurora],
    foliage: [0xff72b6b1, 0xffc0cce1, 0xff326b89],
    lights: [Lights.honey, Lights.ice],
    weather: [Weather.spark, Weather.snow],
    toppers: [Topper.star, Topper.snow],
    garlands: [Garland.pearl, Garland.none],
    trim: [
      (Kind.gem, Pattern.plain),
      (Kind.tear, Pattern.frost),
      (Kind.drop, Pattern.plain),
      (Kind.snow, Pattern.plain),
      (Kind.globe, Pattern.frost),
      (Kind.onion, Pattern.stars),
    ],
    paint: [cream, _gold, 0xffb9d6d4, 0xff5f8f98],
    adjectives: ['Still', 'Pale', 'Hushed', 'Clear', 'First'],
    nouns: ['hours', 'chapel', 'light', 'frost', 'silence'],
  ),
  Mood(
    'Merry and odd',
    'Cactus, coral, pickles. A summer Christmas, mostly.',
    cover: 4,
    trees: [Tree.cactus, Tree.coral, Tree.cactus, Tree.orbit, Tree.balloon],
    skies: [Sky.desert, Sky.tide, Sky.dusk, Sky.cosmos],
    foliage: [0xff51cda1, 0xffed6469, 0xffc65469, 0xff72b6b1],
    lights: [Lights.carnival, Lights.mint, Lights.plum],
    weather: [Weather.bubbles, Weather.spark, Weather.stars],
    toppers: [Topper.star, Topper.planet, Topper.bow],
    garlands: [Garland.bulbs],
    trim: [
      (Kind.pickle, Pattern.plain),
      (Kind.duck, Pattern.plain),
      (Kind.pizza, Pattern.plain),
      (Kind.ghost, Pattern.plain),
      (Kind.cat, Pattern.plain),
      (Kind.jelly, Pattern.plain),
      (Kind.record, Pattern.plain),
      (Kind.globe, Pattern.zigzag),
    ],
    paint: [0xffff8db9, 0xff51dfec, _amber, 0xffae8aff, 0xffed464c],
    adjectives: ['Sunburnt', 'Unlikely', 'Electric', 'Left-handed', 'Loud'],
    nouns: ['pickle', 'lagoon', 'disco', 'siesta', 'holiday'],
  ),
];

int freshSeed() => math.Random().nextInt(0x7fffffff);

// Surprise me. Mostly one mood; now and then a neighbour lends its sky.
Scene remix(int seed) {
  final r = math.Random(seed);
  final mood = moods[r.nextInt(moods.length)];
  final scene = mood.roll(seed);
  if (r.nextInt(4) != 0) return scene;
  final other = moods[r.nextInt(moods.length)];
  return scene.copy(sky: other.skies[r.nextInt(other.skies.length)]);
}

// A new scene that keeps the pictures and initials someone made by hand.
Scene keepingMine(Scene next, Scene from) {
  final mine = [
    for (final c in from.charms)
      if (c.image.isNotEmpty || c.text.isNotEmpty) c,
  ];
  if (mine.isEmpty) return next;
  final room = maxCharms - mine.length;
  return next.copy(
    charms: [
      ...next.charms.take(room),
      for (final c in mine)
        () {
          final p = from.tree.rehang(next.tree, Offset(c.x, c.y));
          return c.copy(x: p.dx, y: p.dy);
        }(),
    ],
  );
}

Scene shuffleTree(Scene s, int seed) {
  final next = remix(seed);
  return s.onTree(next.tree).copy(foliage: next.foliage, topper: next.topper);
}

Scene shuffleTrim(Scene s, int seed) {
  final next = remix(seed);
  final hung = s.copy(
    charms: [
      for (final c in next.charms)
        () {
          final p = next.tree.rehang(s.tree, Offset(c.x, c.y));
          return c.copy(x: p.dx, y: p.dy);
        }(),
    ],
  );
  return keepingMine(hung, s);
}

Scene shuffleLight(Scene s, int seed) {
  final r = math.Random(seed);
  final others = Lights.values.where((l) => l != s.lights).toList();
  return s.copy(
    lights: others[r.nextInt(others.length)],
    garland: Garland.values[r.nextInt(3)],
    glow: .6 + r.nextDouble() * .4,
  );
}

Scene shuffleWorld(Scene s, int seed) {
  final r = math.Random(seed);
  final others = Sky.values.where((v) => v != s.sky).toList();
  return s.copy(
    sky: others[r.nextInt(others.length)],
    weather: Weather.values[r.nextInt(5)],
    seed: seed,
  );
}
