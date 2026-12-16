import 'package:flutter/material.dart';

import '../../widgets/empty_state.dart';
import '../../models/stay_model.dart';
import '../../services/admin_repository.dart';
import '../../services/database_service.dart';
import '../../widgets/data_panel.dart';

/// Admin: hide or restore the guest reviews of one listing.
class ReviewModerationScreen extends StatefulWidget {
  final StayModel stay;
  const ReviewModerationScreen({super.key, required this.stay});

  @override
  State<ReviewModerationScreen> createState() => _ReviewModerationScreenState();
}

class _ReviewModerationScreenState extends State<ReviewModerationScreen> {
  late final _reviews = DatabaseService().watchReviews(widget.stay.id);
  final _admin = AdminRepository();
  String? _working;

  Future<void> _toggle(String id, bool hide) async {
    setState(() => _working = id);
    try {
      await _admin.setReviewHidden(widget.stay.id, id, hidden: hide);
    } catch (error) {
      if (mounted) showOperationError(context, error);
    } finally {
      if (mounted) setState(() => _working = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Reviews · ${widget.stay.name}')),
      body: DataPanel(
        stream: _reviews,
        content: (context, snapshot) {
          if (snapshot.docs.isEmpty) {
            return const EmptyState(message: 'No reviews yet.');
          }
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final doc in snapshot.docs)
                Card(
                  child: ListTile(
                    title: Text(
                      '${doc['userName']} · ★ ${doc['rating']}'
                      '${doc['hidden'] == true ? ' · hidden' : ''}',
                    ),
                    subtitle: Text('${doc['date']}\n${doc['comment']}'),
                    isThreeLine: true,
                    trailing: _working == doc.id
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : TextButton(
                            onPressed: _working != null
                                ? null
                                : () => _toggle(doc.id, doc['hidden'] != true),
                            child: Text(
                              doc['hidden'] == true ? 'Restore' : 'Hide',
                            ),
                          ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
