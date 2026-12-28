import 'dart:async';

import 'package:flutter/material.dart';

import '../top_nav.dart' show isWide;

/// Opens a page the way each screen expects: full on a phone, and in a panel
/// on a computer. Pages opened from it stay in the same panel.
Future<T?> openPanel<T>(BuildContext context, Widget page) {
  if (!isWide(context)) {
    return Navigator.of(
      context,
    ).push<T>(MaterialPageRoute<T>(builder: (_) => page));
  }
  // It would cover the buttons in the panel.
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  return showDialog<T>(
    context: context,
    // A stray click can't lose what was typed.
    barrierDismissible: false,
    builder: (_) => Panel<T>(page: page),
  );
}

/// The panel itself, which fills a small window.
class Panel<T> extends StatefulWidget {
  const Panel({super.key, required this.page});
  final Widget page;

  @override
  State<Panel<T>> createState() => _PanelState<T>();
}

class _PanelState<T> extends State<Panel<T>> {
  final _inside = GlobalKey<NavigatorState>();

  late final _first = MaterialPageRoute<T>(builder: (_) => widget.page);

  @override
  void initState() {
    super.initState();
    unawaited(
      _first.popped.then((result) {
        if (mounted) Navigator.of(context).pop(result);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    return PopScope(
      canPop: false,
      // Back goes through the pages in the panel, and then closes it.
      onPopInvokedWithResult: (popped, _) {
        if (!popped) unawaited(_inside.currentState?.maybePop());
      },
      child: Dialog(
        clipBehavior: Clip.antiAlias,
        insetPadding: wide ? const EdgeInsets.all(24) : EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(wide ? 34 : 0),
        ),
        child: ConstrainedBox(
          constraints: wide
              ? const BoxConstraints(maxWidth: 520, maxHeight: 760)
              : const BoxConstraints(),
          child: Navigator(
            key: _inside,
            onGenerateInitialRoutes: (_, _) => [
              // Something to go back to, so the first page can close itself.
              PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => const SizedBox(),
              ),
              _first,
            ],
          ),
        ),
      ),
    );
  }
}
