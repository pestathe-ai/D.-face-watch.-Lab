import 'package:flutter/material.dart';

/// Catalogo dei componenti della modalità guidata.
///
/// Ogni gruppo modifica un valore della configurazione (percorso a punti, es. "dial.color")
/// letta dal motore di disegno (assets/renderer/renderer.js).
class Choice {
  const Choice(this.value, this.label, [this.color]);
  final String value;
  final String label;

  /// Colore del pallino mostrato accanto alla scelta (0xAARRGGBB), se ha senso.
  final int? color;
}

class OptionGroup {
  const OptionGroup(this.path, this.title, this.choices);
  final String path;
  final String title;
  final List<Choice> choices;
}

class Section {
  const Section(this.title, this.icon, this.groups);
  final String title;
  final IconData icon;
  final List<OptionGroup> groups;
}

const materials = [
  Choice('blued', 'Azzurrato', 0xFF2A5FD0),
  Choice('metal', 'Metallo', 0xFFC9CFD8),
  Choice('black', 'Nero', 0xFF111214),
  Choice('lume', 'Luminescente', 0xFFF4F2EA),
];

List<Choice> _counterTypes({bool moon = false}) => [
      if (moon) const Choice('moon', 'Fase lunare'),
      const Choice('batt', 'Batteria'),
      const Choice('steps', 'Passi'),
      const Choice('day', 'Giorno'),
      const Choice('date', 'Data'),
      const Choice('none', 'Nessuno'),
    ];

final List<Section> sections = [
  const Section('Quadrante', Icons.watch_outlined, [
    OptionGroup('dial.color', 'Colore', [
      Choice('white', 'Bianco', 0xFFF6F7FA),
      Choice('silver', 'Argento', 0xFFD3D8DF),
      Choice('champagne', 'Champagne', 0xFFE6D2A2),
      Choice('salmon', 'Salmone', 0xFFEBB6A0),
      Choice('blue', 'Blu', 0xFF183C88),
      Choice('black', 'Nero', 0xFF1B1D21),
      Choice('green', 'Verde', 0xFF1C4A35),
      Choice('burgundy', 'Bordeaux', 0xFF621A29),
    ]),
    OptionGroup('dial.finish', 'Finitura', [
      Choice('guilloche', 'Guilloché'),
      Choice('sunray', 'Soleil'),
      Choice('opaline', 'Opalino'),
      Choice('grain', 'Granulato'),
      Choice('aventurine', 'Avventurina'),
      Choice('clous', 'Clous de Paris'),
      Choice('cotes', 'Côtes de Genève'),
      Choice('fume', 'Fumé'),
      Choice('sector', 'A settori'),
    ]),
    OptionGroup('track', 'Scala dei minuti', [
      Choice('fine', 'Fine'),
      Choice('railway', 'Ferroviaria'),
      Choice('none', 'Nessuna'),
    ]),
  ]),
  const Section('Ghiera', Icons.radio_button_unchecked, [
    OptionGroup('bezel.type', 'Tipo', [
      Choice('date', 'Data 1-31'),
      Choice('h24', '24 ore'),
      Choice('minutes', 'Minuti'),
      Choice('none', 'Nessuna'),
    ]),
    OptionGroup('bezel.color', 'Colore', [
      Choice('navy', 'Blu notte', 0xFF16326B),
      Choice('blue', 'Blu elettrico', 0xFF1D4FB0),
      Choice('black', 'Nera', 0xFF16181B),
      Choice('green', 'Verde', 0xFF17402D),
      Choice('burgundy', 'Bordeaux', 0xFF5C1624),
      Choice('metal', 'Metallo', 0xFFC9CFD8),
    ]),
    OptionGroup('metal', 'Metallo delle finiture', [
      Choice('steel', 'Acciaio', 0xFFC9CFD8),
      Choice('gold', 'Oro', 0xFFD9AD4F),
      Choice('rose', 'Oro rosa', 0xFFE3A891),
    ]),
  ]),
  const Section('Indici', Icons.linear_scale, [
    OptionGroup('indices.style', 'Stile', [
      Choice('baton', 'Barre'),
      Choice('arabic', 'Numeri arabi'),
      Choice('roman', 'Numeri romani'),
      Choice('dots', 'Punti'),
      Choice('pilot', 'Aviatore'),
      Choice('arrowhead', 'Frecce'),
      Choice('trapeze', 'Trapezi'),
      Choice('diamond', 'Losanghe'),
      Choice('double', 'Doppie barre'),
      Choice('none', 'Nessuno'),
    ]),
    OptionGroup('indices.color', 'Materiale', materials),
  ]),
  const Section('Lancette', Icons.schedule, [
    OptionGroup('hands.style', 'Forma', [
      Choice('leaf', 'Foglia'),
      Choice('sword', 'Spada'),
      Choice('baton', 'Bastone'),
      Choice('dauphine', 'Dauphine'),
      Choice('breguet', 'A mela'),
      Choice('alpha', 'Alpha'),
      Choice('syringe', 'A siringa'),
      Choice('arrow', 'A freccia'),
      Choice('cathedral', 'Cattedrale'),
    ]),
    OptionGroup('hands.color', 'Materiale', materials),
    OptionGroup('seconds.style', 'Lancetta dei secondi', [
      Choice('moon', 'Coda a luna'),
      Choice('lollipop', 'Cerchio'),
      Choice('plain', 'Classica'),
      Choice('none', 'Nessuna'),
    ]),
    OptionGroup('seconds.color', 'Colore dei secondi', [
      Choice('blued', 'Azzurrato', 0xFF16326B),
      Choice('red', 'Rosso', 0xFFC62F3A),
      Choice('orange', 'Arancio', 0xFFFF7A1A),
      Choice('yellow', 'Giallo', 0xFFF2C230),
      Choice('green', 'Verde', 0xFF3FAE6A),
      Choice('metal', 'Metallo', 0xFFC9CFD8),
      Choice('black', 'Nero', 0xFF111214),
    ]),
  ]),
  Section('Contatori', Icons.speed, [
    OptionGroup('slots.top', 'In alto', _counterTypes(moon: true)),
    OptionGroup('slots.left', 'A sinistra', _counterTypes()),
    OptionGroup('slots.right', 'A destra', _counterTypes()),
    OptionGroup('slots.bottom', 'In basso', _counterTypes()),
    const OptionGroup('subs.style', 'Forma dei contatori laterali', [
      Choice('fan', 'Ventaglio'),
      Choice('round', 'Rotondi'),
    ]),
    const OptionGroup('subs.color', 'Colore dei contatori', [
      Choice('blue', 'Blu', 0xFF173A85),
      Choice('black', 'Neri', 0xFF1B1D21),
      Choice('silver', 'Argento', 0xFFD3D8DF),
      Choice('match', 'Come il quadrante'),
    ]),
  ]),
];

/// Configurazione di partenza (il quadrante blu e acciaio).
Map<String, dynamic> defaultConfig() => {
      'dial': {'color': 'white', 'finish': 'guilloche'},
      'bezel': {'type': 'date', 'color': 'navy'},
      'metal': 'steel',
      'track': 'fine',
      'indices': {'style': 'baton', 'color': 'blued'},
      'hands': {'style': 'leaf', 'color': 'blued'},
      'seconds': {'style': 'moon', 'color': 'blued'},
      'subs': {'style': 'fan', 'color': 'blue'},
      'slots': {'top': 'moon', 'left': 'batt', 'right': 'day', 'bottom': 'steps'},
    };

/// Modelli di partenza per genere di orologio, tutti disegnati per D. Face Studio.
Map<String, dynamic> _cfg(Map<String, dynamic> over) {
  final c = defaultConfig();
  for (final e in over.entries) {
    c[e.key] = e.value is Map ? {...(c[e.key] as Map? ?? {}), ...(e.value as Map)} : e.value;
  }
  return c;
}

final Map<String, Map<String, dynamic>> presets = {
  'Blu acciaio': defaultConfig(),
  'Subacqueo': _cfg({
    'dial': {'color': 'black', 'finish': 'sunray'},
    'bezel': {'type': 'minutes', 'color': 'black'},
    'indices': {'style': 'dots', 'color': 'lume'},
    'hands': {'style': 'sword', 'color': 'lume'},
    'seconds': {'style': 'lollipop', 'color': 'orange'},
    'subs': {'style': 'round', 'color': 'black'},
    'slots': {'top': 'none', 'left': 'none', 'right': 'date', 'bottom': 'none'},
  }),
  'Subacqueo blu': _cfg({
    'dial': {'color': 'blue', 'finish': 'grain'},
    'bezel': {'type': 'minutes', 'color': 'blue'},
    'indices': {'style': 'dots', 'color': 'lume'},
    'hands': {'style': 'baton', 'color': 'lume'},
    'seconds': {'style': 'lollipop', 'color': 'yellow'},
    'subs': {'style': 'round', 'color': 'blue'},
    'slots': {'top': 'none', 'left': 'none', 'right': 'none', 'bottom': 'date'},
  }),
  'Aviatore': _cfg({
    'dial': {'color': 'black', 'finish': 'grain'},
    'bezel': {'type': 'none'},
    'track': 'railway',
    'indices': {'style': 'pilot', 'color': 'lume'},
    'hands': {'style': 'sword', 'color': 'lume'},
    'seconds': {'style': 'plain', 'color': 'metal'},
    'subs': {'style': 'round', 'color': 'black'},
    'slots': {'top': 'none', 'left': 'none', 'right': 'none', 'bottom': 'none'},
  }),
  'Da campo': _cfg({
    'dial': {'color': 'green', 'finish': 'opaline'},
    'bezel': {'type': 'none'},
    'track': 'railway',
    'indices': {'style': 'arabic', 'color': 'lume'},
    'hands': {'style': 'baton', 'color': 'lume'},
    'seconds': {'style': 'plain', 'color': 'red'},
    'subs': {'style': 'round', 'color': 'match'},
    'slots': {'top': 'none', 'left': 'none', 'right': 'day', 'bottom': 'none'},
  }),
  'Cronografo sportivo': _cfg({
    'dial': {'color': 'silver', 'finish': 'sunray'},
    'bezel': {'type': 'h24', 'color': 'black'},
    'indices': {'style': 'baton', 'color': 'metal'},
    'hands': {'style': 'baton', 'color': 'metal'},
    'seconds': {'style': 'plain', 'color': 'red'},
    'subs': {'style': 'round', 'color': 'black'},
    'slots': {'top': 'none', 'left': 'batt', 'right': 'day', 'bottom': 'steps'},
  }),
  'Elegante oro': _cfg({
    'dial': {'color': 'champagne', 'finish': 'opaline'},
    'bezel': {'type': 'none'},
    'metal': 'gold',
    'track': 'railway',
    'indices': {'style': 'roman', 'color': 'black'},
    'hands': {'style': 'dauphine', 'color': 'metal'},
    'seconds': {'style': 'plain', 'color': 'metal'},
    'subs': {'style': 'round', 'color': 'match'},
    'slots': {'top': 'moon', 'left': 'day', 'right': 'batt', 'bottom': 'none'},
  }),
  'Elegante salmone': _cfg({
    'dial': {'color': 'salmon', 'finish': 'sunray'},
    'bezel': {'type': 'none'},
    'metal': 'rose',
    'indices': {'style': 'baton', 'color': 'metal'},
    'hands': {'style': 'leaf', 'color': 'metal'},
    'seconds': {'style': 'moon', 'color': 'metal'},
    'subs': {'style': 'round', 'color': 'match'},
    'slots': {'top': 'moon', 'left': 'none', 'right': 'none', 'bottom': 'none'},
  }),
  'Bordeaux 24 ore': _cfg({
    'dial': {'color': 'burgundy', 'finish': 'guilloche'},
    'bezel': {'type': 'h24', 'color': 'metal'},
    'metal': 'rose',
    'indices': {'style': 'arabic', 'color': 'metal'},
    'hands': {'style': 'leaf', 'color': 'metal'},
    'seconds': {'style': 'moon', 'color': 'metal'},
    'subs': {'style': 'fan', 'color': 'silver'},
    'slots': {'top': 'steps', 'left': 'batt', 'right': 'day', 'bottom': 'date'},
  }),
};

String readPath(Map<String, dynamic> cfg, String path) {
  dynamic cur = cfg;
  for (final k in path.split('.')) {
    if (cur is! Map) return '';
    cur = cur[k];
  }
  return cur?.toString() ?? '';
}

Map<String, dynamic> writePath(Map<String, dynamic> cfg, String path, String value) {
  final copy = deepCopy(cfg);
  final keys = path.split('.');
  Map<String, dynamic> cur = copy;
  for (final k in keys.take(keys.length - 1)) {
    cur = (cur[k] ??= <String, dynamic>{}) as Map<String, dynamic>;
  }
  cur[keys.last] = value;
  return copy;
}

Map<String, dynamic> deepCopy(Map<String, dynamic> m) => {
      for (final e in m.entries) e.key: e.value is Map ? deepCopy(Map<String, dynamic>.from(e.value as Map)) : e.value,
    };
