import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/constants.dart';

/// A scrolling page with pull-to-refresh. The width is limited so that cards
/// stay readable on tablets.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.onRefresh, required this.children});

  final Future<void> Function() onRefresh;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: onRefresh,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView.separated(
          // Lets a short page still be pulled down.
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(paddingLarge),
          itemCount: children.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, index) => children[index],
        ),
      ),
    ),
  );
}
