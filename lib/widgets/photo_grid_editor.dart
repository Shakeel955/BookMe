import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/listing_repository.dart';
import '../services/photo_service.dart';
import 'data_panel.dart';
import 'photo_image.dart';

/// Edits the photo list of a listing: add from the gallery (resized and
/// compressed on the device), add by link, remove and reorder.
class PhotoGridEditor extends StatefulWidget {
  final List<ListingPhoto> photos;
  final ValueChanged<List<ListingPhoto>> onChanged;
  final bool enabled;
  const PhotoGridEditor({
    super.key,
    required this.photos,
    required this.onChanged,
    this.enabled = true,
  });

  static const maxPhotos = 8;

  @override
  State<PhotoGridEditor> createState() => _PhotoGridEditorState();
}

class _PhotoGridEditorState extends State<PhotoGridEditor> {
  int _processing = 0;
  int _processingTotal = 0;

  List<ListingPhoto> get _photos => widget.photos;

  Future<void> _pick() async {
    final room = PhotoGridEditor.maxPhotos - _photos.length;
    if (room <= 0) return;
    try {
      final files = await ImagePicker().pickMultiImage(
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 90,
        limit: room,
      );
      if (files.isEmpty) return;
      final chosen = files.take(room).toList();
      setState(() {
        _processing = 0;
        _processingTotal = chosen.length;
      });
      final next = [..._photos];
      for (final file in chosen) {
        final processed = await processPhoto(await file.readAsBytes());
        next.add(ListingPhoto.upload(processed));
        if (mounted) setState(() => _processing++);
      }
      widget.onChanged(next);
    } catch (error) {
      if (mounted) {
        showOperationError(
          context,
          error is FormatException ? error.message : error,
        );
      }
    } finally {
      if (mounted) setState(() => _processingTotal = 0);
    }
  }

  Future<void> _addLink() async {
    final controller = TextEditingController();
    final link = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add a photo link'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(labelText: 'Public HTTPS link'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (link == null || link.isEmpty || !mounted) return;
    final uri = Uri.tryParse(link);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        link.length > 1000 ||
        link.contains(RegExp(r'[\s@]'))) {
      showOperationError(
        context,
        const FormatException('Enter a public HTTPS image link.').message,
      );
      return;
    }
    widget.onChanged([..._photos, ListingPhoto.saved(link)]);
  }

  void _move(int index, int by) {
    final next = [..._photos];
    final item = next.removeAt(index);
    next.insert(index + by, item);
    widget.onChanged(next);
  }

  void _remove(int index) {
    final next = [..._photos]..removeAt(index);
    widget.onChanged(next);
  }

  Widget _thumb(ListingPhoto photo) {
    final fallback = Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.broken_image_outlined)),
    );
    final upload = photo.upload;
    return upload != null
        ? Image.memory(upload.bytes, fit: BoxFit.cover)
        : PhotoImage(url: photo.reference!, fallback: (_) => fallback);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && _processingTotal == 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Photos (${_photos.length}/${PhotoGridEditor.maxPhotos})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const Text('The first photo is the cover. Add 1 to 8 photos.'),
        const SizedBox(height: 8),
        if (_photos.isNotEmpty)
          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 1.25,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final (index, photo) in _photos.indexed)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _thumb(photo),
                      Positioned(
                        left: 4,
                        bottom: 4,
                        child: Row(
                          children: [
                            _chip(
                              Icons.arrow_back,
                              'Move earlier',
                              enabled && index > 0
                                  ? () => _move(index, -1)
                                  : null,
                            ),
                            _chip(
                              Icons.arrow_forward,
                              'Move later',
                              enabled && index < _photos.length - 1
                                  ? () => _move(index, 1)
                                  : null,
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        right: 4,
                        top: 4,
                        child: _chip(
                          Icons.delete_outline,
                          'Remove photo',
                          enabled ? () => _remove(index) : null,
                        ),
                      ),
                      if (index == 0)
                        const Positioned(
                          left: 8,
                          top: 8,
                          child: Chip(
                            label: Text('Cover'),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        if (_processingTotal > 0) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(value: _processing / _processingTotal),
          Text('Preparing photo ${_processing + 1} of $_processingTotal…'),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: enabled && _photos.length < PhotoGridEditor.maxPhotos
                  ? _pick
                  : null,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Add photos'),
            ),
            TextButton.icon(
              onPressed: enabled && _photos.length < PhotoGridEditor.maxPhotos
                  ? _addLink
                  : null,
              icon: const Icon(Icons.link),
              label: const Text('Add by link'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _chip(IconData icon, String tooltip, VoidCallback? onPressed) =>
      Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Material(
          color: Colors.black54,
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: tooltip,
            visualDensity: VisualDensity.compact,
            iconSize: 18,
            color: Colors.white,
            disabledColor: Colors.white30,
            onPressed: onPressed,
            icon: Icon(icon),
          ),
        ),
      );
}
