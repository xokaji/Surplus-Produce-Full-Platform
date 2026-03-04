import 'package:flutter/material.dart';

class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key, this.onFallback, this.tooltip});

  final VoidCallback? onFallback;
  final String? tooltip;

  Future<void> _handlePressed(BuildContext context) async {
    final didPop = await Navigator.of(context).maybePop();
    if (!didPop) {
      onFallback?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back_outlined),
      onPressed: () => _handlePressed(context),
      tooltip: tooltip ?? 'Back',
    );
  }
}
