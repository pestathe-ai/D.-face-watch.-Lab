import 'package:flutter/material.dart';

import '../model/catalog.dart';
import '../model/elements.dart';

/// Pannello della modalità libera: aggiungi elementi e modifica quello selezionato.
class FreePanel extends StatefulWidget {
  const FreePanel({
    super.key,
    required this.config,
    required this.selected,
    required this.showHands,
    required this.onElements,
    required this.onShowHands,
    required this.onRestart,
  });

  final Map<String, dynamic> config;
  final int selected;
  final bool showHands;

  /// Nuova lista di elementi e indice selezionato.
  final void Function(List<Map<String, dynamic>> elements, int selected) onElements;
  final ValueChanged<bool> onShowHands;
  final VoidCallback onRestart;

  @override
  State<FreePanel> createState() => _FreePanelState();
}

class _FreePanelState extends State<FreePanel> {
  final _text = TextEditingController();
  int _textFor = -1;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _els => elementsOf(widget.config);

  void _update(Map<String, dynamic> Function(Map<String, dynamic> e) change) {
    final els = _els;
    final i = widget.selected;
    if (i < 0 || i >= els.length) return;
    els[i] = change(Map<String, dynamic>.from(els[i]));
    widget.onElements(els, i);
  }

  void _set(String key, dynamic value) => _update((e) => e..[key] = value);

  void _add(String type) {
    final els = _els..add(newElement(type));
    widget.onElements(els, els.length - 1);
  }

  void _duplicate() {
    final els = _els;
    final i = widget.selected;
    if (i < 0) return;
    final e = Map<String, dynamic>.from(els[i]);
    if (e['t'] == 'moon' || (e['t'] == 'counter' && countOf(widget.config, 'counter') >= maxCounters)) return;
    e['x'] = (e['x'] as num) + 14;
    e['y'] = (e['y'] as num) + 14;
    els.add(e);
    widget.onElements(els, els.length - 1);
  }

  void _delete() {
    final els = _els;
    final i = widget.selected;
    if (i < 0) return;
    els.removeAt(i);
    widget.onElements(els, -1);
  }

  void _nudge(double dx, double dy) => _update((e) => e
    ..['x'] = (e['x'] as num) + dx
    ..['y'] = (e['y'] as num) + dy);

  Widget _chips(String title, List<Choice> choices, String current, ValueChanged<String> onPick) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 6),
        child: Text(title, style: Theme.of(context).textTheme.titleSmall),
      ),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final c in choices)
          ChoiceChip(
            avatar: c.color == null ? null : CircleAvatar(backgroundColor: Color(c.color!), radius: 8),
            label: Text(c.label),
            selected: current == c.value,
            onSelected: (_) => onPick(c.value),
          ),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final els = _els;
    final sel = widget.selected;
    final e = sel >= 0 && sel < els.length ? els[sel] : null;
    final counters = countOf(widget.config, 'counter');
    final hasMoon = countOf(widget.config, 'moon') > 0;
    final theme = Theme.of(context);

    if (e != null && e['t'] == 'text' && _textFor != sel) {
      _textFor = sel;
      _text.text = (e['text'] ?? '').toString();
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Tocca un elemento per selezionarlo, trascinalo con un dito, '
          'ingrandiscilo e ruotalo con due dita.',
          style: theme.textTheme.bodySmall?.copyWith(color: Colors.white60)),
      const SizedBox(height: 10),
      Text('Aggiungi', style: theme.textTheme.titleSmall),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: [
        ActionChip(avatar: const Icon(Icons.linear_scale, size: 18), label: const Text('Indice'), onPressed: () => _add('marker')),
        ActionChip(
          avatar: const Icon(Icons.speed, size: 18),
          label: Text('Contatore ($counters/$maxCounters)'),
          onPressed: counters >= maxCounters ? null : () => _add('counter'),
        ),
        ActionChip(avatar: const Icon(Icons.nightlight_round, size: 18), label: const Text('Fase lunare'), onPressed: hasMoon ? null : () => _add('moon')),
        ActionChip(avatar: const Icon(Icons.text_fields, size: 18), label: const Text('Testo'), onPressed: () => _add('text')),
        ActionChip(avatar: const Icon(Icons.public, size: 18), label: const Text('Medaglione'), onPressed: () => _add('medal')),
      ]),
      const SizedBox(height: 4),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: const Text('Mostra le lancette mentre lavori'),
        value: widget.showHands,
        onChanged: widget.onShowHands,
      ),
      const Divider(height: 20),
      if (e == null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text('Nessun elemento selezionato.', style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white60)),
        )
      else ...[
        Row(children: [
          Expanded(child: Text(elementName(e), style: theme.textTheme.titleMedium)),
          IconButton(tooltip: 'Duplica', icon: const Icon(Icons.copy), onPressed: _duplicate),
          IconButton(tooltip: 'Elimina', icon: const Icon(Icons.delete_outline), onPressed: _delete),
        ]),
        if (e['t'] == 'marker') ...[
          _chips('Forma', markerStyles, '${e['style']}', (v) => _update((m) {
                m['style'] = v;
                if (v == 'arabic' && !RegExp(r'^\d+$').hasMatch('${m['label'] ?? ''}')) m['label'] = '12';
                if (v == 'roman' && !romanNumbers.contains(m['label'])) m['label'] = 'XII';
                return m;
              })),
          if (e['style'] == 'arabic')
            _chips('Numero', [for (var n = 1; n <= 12; n++) Choice('$n', '$n')], '${e['label']}', (v) => _set('label', v)),
          if (e['style'] == 'roman')
            _chips('Numero', [for (final r in romanNumbers) Choice(r, r)], '${e['label']}', (v) => _set('label', v)),
          _chips('Materiale', materials, '${e['color']}', (v) => _set('color', v)),
        ],
        if (e['t'] == 'counter') ...[
          _chips('Dato', counterData, '${e['data']}', (v) => _set('data', v)),
          _chips('Forma', counterShapes, '${e['shape']}', (v) => _set('shape', v)),
          if (e['shape'] == 'fan')
            _chips('Verso', const [Choice('false', 'Aperto a destra'), Choice('true', 'Aperto a sinistra')], '${e['flip'] == true}',
                (v) => _set('flip', v == 'true')),
        ],
        if (e['t'] == 'medal') _chips('Soggetto', medalStyles, '${e['style']}', (v) => _set('style', v)),
        if (e['t'] == 'text') ...[
          const SizedBox(height: 8),
          TextField(
            controller: _text,
            maxLength: 24,
            decoration: const InputDecoration(labelText: 'Testo'),
            onChanged: (v) => _set('text', v),
          ),
          _chips('Carattere', textFonts, '${e['font'] ?? 'sans'}', (v) => _set('font', v)),
          _chips('Colore', textColors, '${e['color'] ?? 'ink'}', (v) => _set('color', v)),
        ],
        const SizedBox(height: 8),
        Text('Dimensione', style: theme.textTheme.titleSmall),
        Slider(
          min: 0.3,
          max: 3,
          value: ((e['s'] as num?) ?? 1).toDouble().clamp(0.3, 3),
          label: '${(((e['s'] as num?) ?? 1) * 100).round()}%',
          divisions: 54,
          onChanged: (v) => _set('s', double.parse(v.toStringAsFixed(2))),
        ),
        if (e['t'] != 'moon') ...[
          Text('Rotazione', style: theme.textTheme.titleSmall),
          Slider(
            min: -180,
            max: 180,
            value: ((e['r'] as num?) ?? 0).toDouble().clamp(-180, 180),
            label: '${((e['r'] as num?) ?? 0).round()}°',
            divisions: 72,
            onChanged: (v) => _set('r', v.roundToDouble()),
          ),
        ],
        Text('Spostamento fine', style: theme.textTheme.titleSmall),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => _nudge(-2, 0)),
          IconButton(icon: const Icon(Icons.arrow_upward), onPressed: () => _nudge(0, -2)),
          IconButton(icon: const Icon(Icons.arrow_downward), onPressed: () => _nudge(0, 2)),
          IconButton(icon: const Icon(Icons.arrow_forward), onPressed: () => _nudge(2, 0)),
          TextButton(onPressed: () => _update((m) => m..['x'] = faceCenter), child: const Text('Centra')),
        ]),
      ],
      const Divider(height: 24),
      TextButton.icon(
        icon: const Icon(Icons.restart_alt),
        label: const Text('Ricomincia dalla modalità guidata'),
        onPressed: widget.onRestart,
      ),
    ]);
  }
}
