import 'package:flutter/material.dart';

import '../services/database_service.dart';
import 'error_state.dart';
import 'skeleton_box.dart';

/// Shows a stream: skeleton placeholders while it loads, an error with Retry
/// when it fails, and [content] otherwise. Pulling down on a scrolling list
/// listens to the stream again.
class DataPanel<T> extends StatefulWidget {
  final Stream<T> stream;
  final Widget Function(BuildContext context, T data) content;

  /// Whether the loading placeholder cards have a photo area.
  final bool photoSkeleton;
  const DataPanel({
    super.key,
    required this.stream,
    required this.content,
    this.photoSkeleton = false,
  });

  @override
  State<DataPanel<T>> createState() => _DataPanelState<T>();
}

class _DataPanelState<T> extends State<DataPanel<T>> {
  int _attempt = 0;

  void _retry() => setState(() => _attempt++);

  Future<void> _refresh() async {
    _retry();
    await Future<void>.delayed(const Duration(milliseconds: 400));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<T>(
      key: ValueKey(_attempt),
      stream: widget.stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorState(
            message: describeError(snapshot.error!),
            onRetry: _retry,
          );
        }
        if (snapshot.data case final data?) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: widget.content(context, data),
          );
        }
        return SkeletonList(photo: widget.photoSkeleton);
      },
    );
  }
}

void showOperationError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(describeError(error))));
}
