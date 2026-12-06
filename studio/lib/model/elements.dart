import 'catalog.dart';

/// Elementi della modalità libera: ognuno ha posizione (x, y), dimensione (s) e
/// rotazione (r) nello spazio del quadrante (466 punti, centro 233).
const double faceCenter = 233;
const int maxCounters = 4;

const markerStyles = [
  Choice('baton', 'Barra'),
  Choice('dot', 'Punto'),
  Choice('arabic', 'Numero arabo'),
  Choice('roman', 'Numero romano'),
  Choice('triangle', 'Triangolo'),
  Choice('arrowhead', 'Freccia'),
  Choice('trapeze', 'Trapezio'),
  Choice('diamond', 'Losanga'),
  Choice('double', 'Doppia barra'),
];

const romanNumbers = ['XII', 'I', 'II', 'III', 'IIII', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI'];

const counterData = [
  Choice('batt', 'Batteria'),
  Choice('steps', 'Passi'),
  Choice('day', 'Giorno'),
  Choice('date', 'Data'),
];

const counterShapes = [
  Choice('round', 'Rotondo'),
  Choice('fan', 'Ventaglio'),
];

const textFonts = [
  Choice('sans', 'Bastoni'),
  Choice('light', 'Sottile'),
  Choice('serif', 'Graziato'),
  Choice('italic', 'Corsivo'),
];

const medalStyles = [
  Choice('earthrise', 'Terra dalla Luna'),
  Choice('stars', 'Costellazione'),
  Choice('planet', 'Pianeta con anelli'),
];

const textColors = [
  Choice('ink', 'Come il quadrante'),
  Choice('white', 'Bianco', 0xFFF6F7FA),
  Choice('gold', 'Oro', 0xFFD9AD4F),
  Choice('metal', 'Metallo', 0xFFC9CFD8),
  Choice('red', 'Rosso', 0xFFC62F3A),
  Choice('blue', 'Blu', 0xFF16326B),
  Choice('black', 'Nero', 0xFF111214),
];

String elementName(Map<String, dynamic> e) {
  switch (e['t']) {
    case 'marker':
      final st = markerStyles.firstWhere((c) => c.value == e['style'], orElse: () => markerStyles.first).label;
      return e['label'] != null && (e['style'] == 'arabic' || e['style'] == 'roman') ? '$st ${e['label']}' : 'Indice: $st';
    case 'counter':
      return 'Contatore: ${counterData.firstWhere((c) => c.value == e['data'], orElse: () => counterData.first).label}';
    case 'moon':
      return 'Fase lunare';
    case 'medal':
      return 'Medaglione: ${medalStyles.firstWhere((c) => c.value == e['style'], orElse: () => medalStyles.first).label}';
    case 'text':
      return 'Testo: ${e['text'] ?? ''}';
  }
  return 'Elemento';
}

Map<String, dynamic> newElement(String type) {
  switch (type) {
    case 'counter':
      return {'t': 'counter', 'data': 'batt', 'shape': 'round', 'flip': false, 'x': faceCenter, 'y': faceCenter, 's': 0.9, 'r': 0.0};
    case 'moon':
      return {'t': 'moon', 'x': faceCenter, 'y': faceCenter - 68, 's': 1.0, 'r': 0.0};
    case 'medal':
      return {'t': 'medal', 'style': 'earthrise', 'x': faceCenter - 84, 'y': faceCenter, 's': 0.95, 'r': 0.0};
    case 'text':
      return {'t': 'text', 'text': 'Testo', 'font': 'sans', 'color': 'ink', 'x': faceCenter, 'y': faceCenter + 60, 's': 1.0, 'r': 0.0};
    default:
      return {'t': 'marker', 'style': 'baton', 'color': 'blued', 'x': faceCenter, 'y': faceCenter - 140, 's': 1.0, 'r': 0.0};
  }
}

List<Map<String, dynamic>> elementsOf(Map<String, dynamic> cfg) =>
    ((cfg['elements'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

int countOf(Map<String, dynamic> cfg, String type) => elementsOf(cfg).where((e) => e['t'] == type).length;
