import 'package:flutter/material.dart';

import '../../services/booking_repository.dart';
import '../../widgets/data_panel.dart';

class WriteReviewScreen extends StatefulWidget {
  final String bookingCode;
  const WriteReviewScreen({super.key, required this.bookingCode});

  @override
  State<WriteReviewScreen> createState() => _WriteReviewScreenState();
}

class _WriteReviewScreenState extends State<WriteReviewScreen> {
  final _comment = TextEditingController();
  final _form = GlobalKey<FormState>();
  int _rating = 0;
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _rating == 0 || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await BookingRepository().submitReview(
        widget.bookingCode,
        _rating,
        _comment.text.trim(),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) showOperationError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Review your stay')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(
              children: [
                for (var stars = 1; stars <= 5; stars++)
                  IconButton(
                    tooltip: '$stars stars',
                    icon: Icon(
                      stars <= _rating ? Icons.star : Icons.star_border,
                    ),
                    onPressed: _busy
                        ? null
                        : () => setState(() => _rating = stars),
                  ),
              ],
            ),
            TextFormField(
              controller: _comment,
              enabled: !_busy,
              maxLength: 1000,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'What was your stay like?',
              ),
              validator: (value) =>
                  value!.trim().isEmpty ? 'Write a short review.' : null,
            ),
            FilledButton(
              onPressed: _busy || _rating == 0 ? null : _submit,
              child: Text(_busy ? 'Submitting…' : 'Submit review'),
            ),
          ],
        ),
      ),
    );
  }
}
