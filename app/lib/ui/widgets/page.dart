import 'package:flutter/material.dart';

import 'ambient.dart';
import 'motion.dart';

/// A tab-style screen pushed on top, with a back button and the background.
Future<void> openPage(BuildContext context, WidgetBuilder builder) => Navigator.of(context).push(
      smoothRoute<void>(Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(),
          body: Ambient(
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: builder(context)),
              ),
            ),
          ),
        ),
      )),
    );

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.action});
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 8, 12),
        child: Row(children: [
          Expanded(child: Text(text, style: Theme.of(context).textTheme.headlineSmall)),
          if (action != null) action!,
        ]),
      );
}
