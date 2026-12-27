// LEDDMX-03 mode index, in wire order. Each entry is category (hex),
// direction and palette. 7 = rainbow, 6 = six colors, _ = background.
// LED LAMP 4.3.7 has an unspecified second color for 82.
const _entries = '''
017 027 017 027 01rgb 02rgb 01ycv 02ycv 016r 026r
016g 026g 016b 026b 016c 026c 016y 026y 016v 026v
016w 026w 117 127 11r 12r 11g 12g 11b 12b
11y 12y 11c 12c 11v 12v 11w 12w 217 227
21rgb 22rgb 21ycv 22ycv 21rg 22rg 21gb 22gb 21yb 22yb
21yc 22yc 21cv 22cv 21kw 22kw 337 347 33rgb 34rgb
33ycv 34ycv 417 427 41rgb 42rgb 41ycv 42ycv 517 527
51rgb 52rgb 51ycv 52ycv 607 60rgb 60rgb 707 70rgb 70ycv
807 80r? 80rv 80gc 80gy 80bv 34r 34g 34b 34y
34c 34v 34w 33r 33g 33b 33y 33c 33v 33w
90r 90g 90b 90y 90c 90v 90w a1r a2r a1g
a2g a1b a2b a1y a2y a1c a2c a1v a2v a1w
a2w a17 a27 a1rgb a2rgb a1ycv a2ycv a1byv a1gby a2byv
a1r_w a2r_w a1g_r a2g_r a1b_g a2b_g a1y_b a2y_b a1c_y a2c_y
a1v_c a2v_c a1w_v a2w_v a1w_r a2w_r a17_r a27_r a17_g a27_g
a17_b a27_b a17_y a27_y a17_c a27_c a17_v a27_v a17_w a27_w
b1wrw b2wrw b1wgw b2wgw b1wbw b2wbw b1wyw b2wyw b1wcw b2wcw
b1wvw b2wvw b1rwr b2rwr b1gwg b2gwg b1bwb b2bwb b1ywy b2ywy
b1cwc b2cwc b1vwv b2vwv a1g_b a2g_b a1g_r a2g_r a1r_b a2r_b
a1c_y a2c_y a1y_v a2y_v a1w_y a2w_y a1y_w a2y_w c17 c27
c1rgb c2rgb c1ycv c2ycv c37 c47 c3rgb c4rgb c3ycv c4ycv
d07
''';
final catalog = _entries
    .trim()
    .split(RegExp(r'\s+'))
    .asMap()
    .entries
    .map((e) => StripEffect(e.key == 210 ? 255 : e.key + 1, e.value))
    .toList();

class StripEffect {
  final int id;
  final String code;
  const StripEffect(this.id, this.code);
  int get group => int.parse(code[0], radix: 16);
  int get direction => int.parse(code[1]);
  String get palette => code.substring(2);
}

// MELK-OC21 and MELK-OA00 use a different mode catalog from LEDDMX-03.
final melkCatalog = () {
  final codes = <String>[
    for (final e in catalog.take(54)) e.code,
    '21w',
    '22w',
  ];
  void pairs(String group, List<String> palettes, [String directions = '12']) {
    for (final palette in palettes) {
      for (final direction in directions.split('')) {
        codes.add('$group$direction$palette');
      }
    }
  }

  const mixed = ['7', 'rgb', 'ycv'];
  final single = 'rgbycvw'.split('');
  pairs('3', [...mixed, ...single], '43');
  pairs('9', mixed);
  pairs('b', mixed);
  pairs('a', [...single, ...mixed, 'bvcy', 'bgcy']);
  codes.addAll(catalog.skip(130).take(68).map((e) => e.code));
  pairs('c', mixed);
  pairs('c', mixed, '43');
  pairs('6', mixed, '0');
  pairs('7', mixed, '0');
  pairs('8', ['7', 'ry', 'rv', 'gc', 'gy', 'bv'], '0');
  pairs('9', single, '0');
  codes.add('507');
  return [
    for (final (i, code) in codes.indexed) StripEffect(i + 1, code),
    const StripEffect(0, 'd07'),
  ];
}();

Map<String, int> _uniqueModesByCode(List<StripEffect> modes) {
  final byCode = <String, int>{};
  final duplicates = <String>{};
  for (final mode in modes) {
    if (byCode.containsKey(mode.code)) duplicates.add(mode.code);
    byCode[mode.code] = mode.id;
  }
  return byCode..removeWhere((code, _) => duplicates.contains(code));
}

// Match only unambiguous combinations of animation, direction and palette.
final _dmxModeByMelkMode = () {
  final dmx = _uniqueModesByCode(catalog);
  return {
    for (final entry in _uniqueModesByCode(melkCatalog).entries)
      if (dmx[entry.key] case final id?) entry.value: id,
  };
}();
final _melkModeByDmxMode = {
  for (final entry in _dmxModeByMelkMode.entries) entry.value: entry.key,
};

int? translateStripMode(
  int id, {
  required bool fromMelk,
  required bool toMelk,
}) {
  if (fromMelk == toMelk) return id;
  return (fromMelk ? _dmxModeByMelkMode : _melkModeByDmxMode)[id];
}

List<StripEffect> stripModeCatalog({required bool melk, required bool common}) {
  if (melk) return common ? _commonMelkModes : melkCatalog;
  return common ? _commonDmxModes : catalog;
}

final _commonMelkModes = melkCatalog
    .where((mode) => _dmxModeByMelkMode.containsKey(mode.id))
    .toList(growable: false);
final _commonDmxModes = catalog
    .where((mode) => _melkModeByDmxMode.containsKey(mode.id))
    .toList(growable: false);
