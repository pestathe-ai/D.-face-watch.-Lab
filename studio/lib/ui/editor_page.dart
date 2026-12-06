import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../model/catalog.dart';
import '../model/elements.dart';
import '../services/face_builder.dart';
import 'free_panel.dart';

/// Modalità guidata (scegli i componenti) e libera (sposta i pezzi a mano), anteprima, creazione.
class EditorPage extends StatefulWidget {
  const EditorPage({super.key});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  late final WebViewController _web;
  Map<String, dynamic> _cfg = defaultConfig();
  int _section = 0;
  bool _ready = false;
  String? _error;
  Completer<Map<String, dynamic>>? _export;
  int _sel = -1;
  bool _showHands = true;

  /// Vero se nella modalità guidata sono cambiati indici o contatori dall'ultima volta
  /// in quella libera: in quel caso, passando alla libera, si riparte dalla guidata.
  bool _guidedDirty = false;

  bool get _free => _cfg['mode'] == 'free';

  List<Section> get _sections =>
      _free ? sections.where((s) => s.title != 'Indici' && s.title != 'Contatori').toList() : sections;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0B0F1A))
      ..addJavaScriptChannel('FlutterBridge', onMessageReceived: (m) => _onMessage(m.message))
      ..loadFlutterAsset('assets/renderer/renderer.html');
    _restore();
  }

  Future<void> _restore() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString('ultimo_quadrante');
    if (s != null) {
      try {
        setState(() => _cfg = Map<String, dynamic>.from(jsonDecode(s) as Map));
      } catch (_) {}
    }
    _refresh();
  }

  void _onMessage(String raw) {
    final msg = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    switch (msg['type']) {
      case 'ready':
        _ready = true;
        _refresh();
      case 'preview':
        if (_error != null) setState(() => _error = null);
      case 'elements':
        setState(() {
          _cfg = {..._cfg, 'mode': 'free', 'elements': msg['elements']};
          _sel = (msg['sel'] as num?)?.toInt() ?? -1;
          _section = 0;
        });
        _save();
      case 'select':
        setState(() {
          _sel = (msg['sel'] as num?)?.toInt() ?? -1;
          if (_sel >= 0) _section = 0;
        });
      case 'export':
        _export?.complete(msg);
      case 'error':
        if (_export != null && !_export!.isCompleted) {
          _export!.completeError(msg['message'] ?? 'errore');
        } else {
          setState(() => _error = msg['message'] as String?);
        }
    }
  }

  void _refresh() {
    if (!_ready) return;
    final json = jsonEncode(jsonEncode(_cfg));
    if (_free) {
      _web.runJavaScript('window.__free = true; window.__sel = $_sel; window.__cfg = $json; edit(window.__cfg, $_sel);');
    } else {
      _web.runJavaScript('window.__free = false; window.__cfg = $json; preview(window.__cfg);');
    }
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('ultimo_quadrante', jsonEncode(_cfg));
  }

  Future<void> _set(String path, String value) async {
    setState(() {
      _cfg = writePath(_cfg, path, value);
      if (!_free && (path.startsWith('indices') || path.startsWith('slots') || path.startsWith('subs'))) _guidedDirty = true;
    });
    _refresh();
    await _save();
  }

  void _applyPreset(Map<String, dynamic> preset) {
    setState(() {
      _cfg = deepCopy(preset);
      _sel = -1;
      _guidedDirty = true;
    });
    _refresh();
    _save();
  }

  void _setMode(bool free) {
    if (free == _free) return;
    setState(() {
      _cfg = Map<String, dynamic>.from(_cfg)..['mode'] = free ? 'free' : 'guided';
      // la libera riparte dalla guidata se non ci sono elementi o se nel frattempo è cambiata
      if (free && (_guidedDirty || (_cfg['elements'] as List?)?.isEmpty != false)) _cfg.remove('elements');
      if (free) _guidedDirty = false;
      _sel = -1;
      _section = 0;
    });
    _refresh();
    _save();
  }

  void _onElements(List<Map<String, dynamic>> els, int sel) {
    setState(() {
      _cfg = {..._cfg, 'mode': 'free', 'elements': els};
      _sel = sel;
    });
    _refresh();
    _save();
  }

  Future<void> _restartFromGuided() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ricominciare?'),
        content: const Text('Gli elementi spostati a mano vengono sostituiti da quelli della modalità guidata.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ricomincia')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      _cfg = Map<String, dynamic>.from(_cfg)..remove('elements');
      _sel = -1;
    });
    _refresh();
  }

  // ---------------- creazione ----------------
  Future<void> _create() async {
    final choice = await showDialog<(int, String)>(context: context, builder: (_) => const _CreateDialog());
    if (choice == null || !mounted) return;
    final (slot, name) = choice;
    final firstKey = !await KeyStore.exists();
    if (!mounted) return;
    final progress = ValueNotifier<String>(firstKey
        ? 'Preparo la chiave di firma del telefono (solo la prima volta, qualche secondo)…'
        : 'Disegno i livelli del quadrante…');
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 20),
            Expanded(child: ValueListenableBuilder<String>(valueListenable: progress, builder: (_, v, __) => Text(v))),
          ]),
        ),
      ),
    );
    try {
      if (firstKey) await KeyStore.load();
      progress.value = 'Disegno i livelli del quadrante…';
      _export = Completer<Map<String, dynamic>>();
      final title = name.replaceAll('"', '').replaceAll('<', '').replaceAll('>', '');
      await _web.runJavaScript('exportFace(${jsonEncode(jsonEncode(_cfg))}, ${jsonEncode(title)});');
      final msg = await _export!.future.timeout(const Duration(minutes: 2));
      progress.value = 'Creo e firmo il file da installare…';
      final file = await buildFaceApk(FaceExport.fromMessage(msg), slot, 'D-Face-Mio-$slot.apk');
      progress.value = 'Salvo il file nella cartella Download…';
      String? saved;
      String? saveError;
      try {
        saved = await _files.invokeMethod<String>('saveToDownloads', {'path': file.path, 'name': 'D-Face-Mio-$slot.apk'});
      } on PlatformException catch (e) {
        saveError = e.message;
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      await _showDone(file.path, slot, name, saved, saveError);
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Non sono riuscito a creare il quadrante: $e')));
    } finally {
      _export = null;
    }
  }

  static const _files = MethodChannel('dfacestudio/files');

  Future<void> _showDone(String path, int slot, String name, String? saved, String? saveError) async {
    final where = saved != null
        ? 'Il file è salvato in:\n$saved\n\n'
            'Apri Wear Installer 2, tocca la scelta del file APK e cercalo nella cartella Download → D Face Studio.'
        : 'Non sono riuscito a salvarlo in Download${saveError != null ? ' ($saveError)' : ''}. '
            'Usa Condividi e salvalo nei file del telefono, poi aprilo da Wear Installer 2.';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quadrante pronto'),
        content: Text(
          '$where\n\n'
          'Se nel posto $slot c\'era già un quadrante, viene sostituito. '
          'Sull\'orologio lo trovi tra i quadranti con il nome "D. Face Mio $slot".',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Chiudi')),
          FilledButton.icon(
            icon: const Icon(Icons.share),
            label: const Text('Condividi'),
            onPressed: () async {
              await SharePlus.instance.share(ShareParams(files: [XFile(path, mimeType: 'application/octet-stream')], title: name));
            },
          ),
        ],
      ),
    );
  }

  // ---------------- interfaccia ----------------
  @override
  Widget build(BuildContext context) {
    final secs = _sections;
    // in modalità libera la prima scheda è "Elementi"
    final tabs = _free ? ['Elementi', ...secs.map((s) => s.title)] : secs.map((s) => s.title).toList();
    final icons = _free ? [Icons.open_with, ...secs.map((s) => s.icon)] : secs.map((s) => s.icon).toList();
    final idx = _section.clamp(0, tabs.length - 1);
    final Section? sec = _free ? (idx == 0 ? null : secs[idx - 1]) : secs[idx];
    return Scaffold(
      appBar: AppBar(
        title: const Text('D. Face Studio'),
        actions: [
          if (!_free)
          PopupMenuButton<String>(
            icon: const Icon(Icons.auto_awesome),
            tooltip: 'Modelli di partenza',
            onSelected: (k) => _applyPreset(presets[k]!),
            itemBuilder: (_) => [for (final k in presets.keys) PopupMenuItem(value: k, child: Text(k))],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, icon: Icon(Icons.tune), label: Text('Guidata')),
                ButtonSegment(value: true, icon: Icon(Icons.pan_tool_alt), label: Text('Libera')),
              ],
              selected: {_free},
              onSelectionChanged: (v) => _setMode(v.first),
            ),
          ),
        ),
      ),
      body: Column(children: [
        AspectRatio(
          aspectRatio: _free ? 1.05 : 1.25,
          child: Stack(children: [
            WebViewWidget(
              controller: _web,
              gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())},
            ),
            if (_error != null)
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                child: Text('Errore anteprima: $_error',
                    maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.redAccent, fontSize: 11)),
              ),
          ]),
        ),
        SizedBox(
          height: 52,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            itemCount: tabs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ChoiceChip(
              avatar: Icon(icons[i], size: 18),
              label: Text(tabs[i]),
              selected: i == idx,
              onSelected: (_) => setState(() => _section = i),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              if (sec == null)
                FreePanel(
                  config: _cfg,
                  selected: _sel,
                  showHands: _showHands,
                  onElements: _onElements,
                  onShowHands: (v) {
                    setState(() => _showHands = v);
                    _web.runJavaScript('showHands(${v ? 'true' : 'false'});');
                  },
                  onRestart: _restartFromGuided,
                ),
              if (sec != null)
              for (final g in sec.groups) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 6),
                  child: Text(g.title, style: Theme.of(context).textTheme.titleSmall),
                ),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final c in g.choices)
                    ChoiceChip(
                      avatar: c.color == null
                          ? null
                          : CircleAvatar(backgroundColor: Color(c.color!), radius: 8),
                      label: Text(c.label),
                      selected: readPath(_cfg, g.path) == c.value,
                      onSelected: (_) => _set(g.path, c.value),
                    ),
                ]),
              ],
              const SizedBox(height: 24),
              Center(
                child: Text("un'app Dom Studio",
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white38)),
              ),
            ],
          ),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            icon: const Icon(Icons.watch),
            label: const Text('Crea quadrante'),
            onPressed: _ready ? _create : null,
          ),
        ),
      ),
    );
  }
}

class _CreateDialog extends StatefulWidget {
  const _CreateDialog();

  @override
  State<_CreateDialog> createState() => _CreateDialogState();
}

class _CreateDialogState extends State<_CreateDialog> {
  int _slot = 1;
  final _name = TextEditingController(text: 'Il mio quadrante');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Crea quadrante'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Nome')),
        const SizedBox(height: 16),
        const Text('Posto sull\'orologio'),
        const SizedBox(height: 6),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 1, label: Text('1')),
            ButtonSegment(value: 2, label: Text('2')),
            ButtonSegment(value: 3, label: Text('3')),
          ],
          selected: {_slot},
          onSelectionChanged: (s) => setState(() => _slot = s.first),
        ),
        const SizedBox(height: 8),
        Text('Puoi tenere fino a 3 quadranti tuoi installati insieme.',
            style: Theme.of(context).textTheme.bodySmall),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annulla')),
        FilledButton(onPressed: () => Navigator.pop(context, (_slot, _name.text.trim())), child: const Text('Crea')),
      ],
    );
  }
}
