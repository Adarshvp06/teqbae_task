import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/constants/constants.dart';

import 'common_error_widget.dart';
import 'page_body.dart';

/// One place for a page's loading, error and data states. Once there is data
/// it stays on screen, even while a newer copy is loading or fails to load.
class DataPage<T> extends StatelessWidget {
  const DataPage({
    super.key,
    required this.title,
    required this.value,
    required this.onRetry,
    required this.onRefresh,
    required this.banner,
    required this.children,
    this.floatingActionButton,
    this.onTitleLongPress,
    this.header,
    this.leading,
  });

  final String title;
  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Future<void> Function() onRefresh;
  final Widget Function(T data) banner;
  final List<Widget> Function(T data) children;

  /// Shown only when there is data.
  final Widget? floatingActionButton;
  final VoidCallback? onTitleLongPress;
  final Widget? leading;

  /// Replaces the app bar once there is data. It stays in place while the page
  /// scrolls, except on short screens, where it would take most of the space.
  final Widget Function(T data)? header;

  @override
  Widget build(BuildContext context) {
    final data = value.value;
    final header = data == null ? null : this.header?.call(data);
    final isHeaderPinned = MediaQuery.sizeOf(context).height >= 500;

    final Widget body;
    if (data != null) {
      body = Column(
        children: [
          if (header != null && isHeaderPinned) header,
          banner(data),
          Expanded(
            child: PageBody(
              onRefresh: onRefresh,
              children: [
                if (header != null && !isHeaderPinned) header,
                ...children(data),
              ],
            ),
          ),
        ],
      );
    } else if (value.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(paddingLarge),
          child: CommonErrorWidget(error: value.error!, onRetry: onRetry),
        ),
      );
    }
    return Scaffold(
      appBar: header == null
          ? AppBar(
              leading: leading,
              title: GestureDetector(
                onLongPress: onTitleLongPress,
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            )
          : null,
      body: header == null
          ? body
          // Without an app bar, the status bar icons need their colour set.
          : AnnotatedRegion<SystemUiOverlayStyle>(
              value: Theme.of(context).brightness == Brightness.light
                  ? SystemUiOverlayStyle.dark
                  : SystemUiOverlayStyle.light,
              child: SafeArea(bottom: false, child: body),
            ),
      floatingActionButton: data == null ? null : floatingActionButton,
    );
  }
}
