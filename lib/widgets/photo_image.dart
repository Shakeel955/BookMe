import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../services/photo_service.dart';
import 'skeleton_box.dart';

/// Shows a listing photo: an HTTPS link (cached on the device), or "fs:{id}"
/// for a photo stored in Firestore (loaded once, then served from the
/// on-device cache). Shows a shimmer while loading, fades in, and falls back
/// to [fallback] on any error.
class PhotoImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final WidgetBuilder fallback;
  const PhotoImage({
    super.key,
    required this.url,
    required this.fallback,
    this.fit = BoxFit.cover,
  });

  static bool isStored(String url) => url.startsWith('fs:');

  static const _shimmer = SkeletonBox(radius: BorderRadius.zero, height: 4000);

  @override
  Widget build(BuildContext context) {
    final fade = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250);
    if (!isStored(url)) {
      return CachedNetworkImage(
        imageUrl: url,
        fit: fit,
        fadeInDuration: fade,
        fadeOutDuration: Duration.zero,
        placeholder: (context, _) => _shimmer,
        errorWidget: (context, _, _) => fallback(context),
      );
    }
    return FutureBuilder(
      future: PhotoCache.load(url.substring(3)),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes != null) {
          return Image.memory(
            bytes,
            fit: fit,
            gaplessPlayback: true,
            frameBuilder: (context, child, frame, sync) => sync
                ? child
                : AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: fade,
                    child: child,
                  ),
            errorBuilder: (context, _, _) => fallback(context),
          );
        }
        if (snapshot.hasError ||
            snapshot.connectionState == ConnectionState.done) {
          return fallback(context);
        }
        return _shimmer;
      },
    );
  }
}
