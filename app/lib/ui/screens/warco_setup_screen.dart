import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../data/warco/providers.dart';
import '../widgets/page.dart';

class WarcoSetupScreen extends StatefulWidget {
  const WarcoSetupScreen({super.key, required this.state});
  final AppState state;
  @override
  State<WarcoSetupScreen> createState() => _WarcoSetupScreenState();
}

class _WarcoSetupScreenState extends State<WarcoSetupScreen> {
  late AiKind _kind = widget.state.warco.kind;
  late final _key = TextEditingController(text: widget.state.warco.keyFor(_kind));
  late final _model = TextEditingController(text: widget.state.settings.model);
  late final _base = TextEditingController(text: widget.state.settings.baseUrl);
  List<String> _models = [];
  String? _status;
  bool _busy = false;

  @override
  void dispose() {
    _key.dispose();
    _model.dispose();
    _base.dispose();
    super.dispose();
  }

  void _pick(AiKind kind) => setState(() {
        _kind = kind;
        _key.text = widget.state.warco.keyFor(kind);
        _model.text = '';
        _models = [];
        _status = null;
      });

  Future<void> _save() async {
    final state = widget.state;
    state.settings
      ..provider = _kind.name
      ..model = _model.text.trim()
      ..baseUrl = _base.text.trim();
    await state.saveQuietly();
    await state.warco.setKey(_kind, _key.text);
  }

  /// Saves, then asks the service for its models: this also checks the key.
  Future<void> _test() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _status = null;
    });
    await _save();
    AiProvider? ai;
    String status;
    var models = <String>[];
    try {
      ai = widget.state.warco.provider();
      models = await ai.models();
      status = 'Connected. ${models.length} models available.';
    } on AiException catch (e) {
      status = e.message;
    } catch (_) {
      status = 'Could not read the reply from the service.';
    } finally {
      ai?.close();
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = status;
      _models = models;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
      const Heading('Warco setup'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final kind in AiKind.values)
              ChoiceChip(label: Text(kind.label), selected: _kind == kind, onSelected: (_) => _pick(kind)),
          ]),
          const SizedBox(height: 16),
          TextField(
            controller: _key,
            obscureText: true,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'API key'),
          ),
          if (_kind == AiKind.openai) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              for (final e in baseUrlPresets.entries)
                ActionChip(label: Text(e.key), onPressed: () => setState(() => _base.text = e.value)),
            ]),
            const SizedBox(height: 8),
            TextField(
                controller: _base,
                autocorrect: false,
                decoration: const InputDecoration(labelText: 'API address')),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _model,
            autocorrect: false,
            decoration: InputDecoration(labelText: 'Model', hintText: _kind.defaultModel),
          ),
          if (_models.isNotEmpty)
            SizedBox(
              height: 180,
              child: ListView(children: [
                for (final m in _models)
                  ListTile(dense: true, title: Text(m), onTap: () => setState(() => _model.text = m)),
              ]),
            ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _busy ? null : _test, child: Text(_busy ? 'Testing…' : 'Save and test')),
          TextButton(
            onPressed: () async {
              await _save();
              if (mounted) setState(() => _status = 'Saved');
            },
            child: const Text('Save without testing'),
          ),
          if (_status != null) Text(_status!, textAlign: TextAlign.center),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Tips on Home and target pages'),
            subtitle: const Text('Each new tip uses a little of your quota'),
            value: widget.state.settings.warcoTips,
            onChanged: (v) async {
              widget.state.settings.warcoTips = v;
              await widget.state.saveQuietly();
              if (mounted) setState(() {});
            },
          ),
          const Text(
            'Your key is stored on this device. Each question sends the service a summary of your nation, '
            'filters, targets and wars. Keys, webhooks and your do-not-raid list are never sent.',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ]),
      ),
    ]);
  }
}
