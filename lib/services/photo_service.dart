import 'dart:io' show Directory, File;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// A photo ready to be stored in Firestore: JPEG, at most 1280 px on the long
/// side and at most [maxBytes] (firestore.rules allows 200,000).
class ProcessedPhoto {
  final Uint8List bytes;
  final int width;
  final int height;
  const ProcessedPhoto(this.bytes, this.width, this.height);
}

const maxPhotoBytes = 180 * 1000;
const maxPhotoSide = 1280;

/// Resizes and compresses [raw] off the UI thread.
Future<ProcessedPhoto> processPhoto(Uint8List raw) => compute(_process, raw);

ProcessedPhoto _process(Uint8List raw) {
  final decoded = img.decodeImage(raw);
  if (decoded == null) {
    throw const FormatException('This file is not a supported image.');
  }
  var image = img.bakeOrientation(decoded);
  if (image.width > maxPhotoSide || image.height > maxPhotoSide) {
    image = image.width >= image.height
        ? img.copyResize(image, width: maxPhotoSide)
        : img.copyResize(image, height: maxPhotoSide);
  }
  for (var attempt = 0; attempt < 6; attempt++) {
    for (final quality in const [85, 75, 65, 55, 45, 35]) {
      final bytes = Uint8List.fromList(img.encodeJpg(image, quality: quality));
      if (bytes.length <= maxPhotoBytes) {
        return ProcessedPhoto(bytes, image.width, image.height);
      }
    }
    image = image.width >= image.height
        ? img.copyResize(image, width: (image.width * 0.85).round())
        : img.copyResize(image, height: (image.height * 0.85).round());
  }
  throw const FormatException('This photo could not be made small enough.');
}

/// Loads photos stored as `stay_photos/{id}` ("fs:{id}" in a listing).
/// A photo never changes once saved, so it is cached in memory and, on
/// phones, on disk: viewing it again costs no Firestore reads.
class PhotoCache {
  PhotoCache._();

  static const _memoryLimit = 40;
  static final _memory = <String, Uint8List>{};
  static final _loading = <String, Future<Uint8List?>>{};
  static Directory? _folder;

  static Future<Uint8List?> load(String id) {
    final cached = _memory.remove(id);
    if (cached != null) {
      _memory[id] = cached; // most recently used goes last
      return SynchronousFuture(cached);
    }
    return _loading[id] ??= _fetch(id).whenComplete(() => _loading.remove(id));
  }

  static Future<Uint8List?> _fetch(String id) async {
    final file = await _file(id);
    if (file != null && await file.exists()) {
      try {
        return _remember(id, await file.readAsBytes());
      } on Exception {
        // Fall through to the network copy.
      }
    }
    final snapshot = await FirebaseFirestore.instance
        .collection('stay_photos')
        .doc(id)
        .get();
    final data = snapshot.data()?['data'];
    if (data is! Blob) return null;
    final bytes = Uint8List.fromList(data.bytes);
    if (file != null) {
      try {
        await file.writeAsBytes(bytes, flush: true);
      } on Exception {
        // The disk copy is only an optimisation.
      }
    }
    return _remember(id, bytes);
  }

  static Uint8List _remember(String id, Uint8List bytes) {
    _memory[id] = bytes;
    while (_memory.length > _memoryLimit) {
      _memory.remove(_memory.keys.first);
    }
    return bytes;
  }

  static Future<File?> _file(String id) async {
    if (kIsWeb) return null;
    try {
      _folder ??= await Directory(
        '${(await getApplicationCacheDirectory()).path}/stay_photos',
      ).create(recursive: true);
      return File('${_folder!.path}/$id.jpg');
    } on Exception {
      return null;
    }
  }
}
