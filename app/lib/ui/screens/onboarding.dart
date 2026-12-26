import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../widgets/motion.dart';

class Onboarding extends StatefulWidget {
  const Onboarding({super.key, required this.state});
  final AppState state;
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  final _key = TextEditingController();

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      const Center(child: LockOn(size: 210, child: Logo(size: 160))),
      Text('Radar Locked', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
      const Text('Track beiged nations and declare the moment they open.', textAlign: TextAlign.center),
      TextField(
        controller: _key,
        obscureText: true,
        autocorrect: false,
        decoration: const InputDecoration(
          labelText: 'Your P&W API key',
          helperText: 'Bottom of your Account page in game. It stays on this device.',
          helperMaxLines: 2,
        ),
      ),
      FilledButton(
        onPressed: () {
          if (_key.text.trim().isNotEmpty) widget.state.setKey(_key.text);
        },
        child: const Text('Lock on'),
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              itemCount: children.length,
              separatorBuilder: (_, __) => const SizedBox(height: 18),
              itemBuilder: (_, i) => Entrance(index: i, child: children[i]),
            ),
          ),
        ),
      ),
    );
  }
}
