import 'package:flutter/material.dart';

import '../data/store.dart';

/// Rebuilds whenever saved data changes. Renders nothing while there is no
/// athlete profile (e.g. in the moment after a reset).
class StoreBuilder extends StatelessWidget {
  final WidgetBuilder builder;

  const StoreBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => store.hasProfile ? builder(context) : const SizedBox.shrink(),
    );
  }
}
