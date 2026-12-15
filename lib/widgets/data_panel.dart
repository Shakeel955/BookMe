import 'package:flutter/material.dart';

import '../services/database_service.dart';

class DataPanel<T> extends StatelessWidget {
  final Stream<T> stream;
  final Widget Function(BuildContext context, T data) content;
  const DataPanel({super.key, required this.stream, required this.content});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<T>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Center(child: Text(describeError(snapshot.error!))),
          );
        }
        if (snapshot.data case final data?) return content(context, data);
        return const Center(child: CircularProgressIndicator());
      },
    );
  }
}

void showOperationError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(describeError(error))));
}
