import 'package:flutter/material.dart';

import '../../widgets/photo_image.dart';

class GalleryScreen extends StatelessWidget {
  final List<String> photos;
  final String stayName;

  const GalleryScreen({
    super.key,
    required this.photos,
    required this.stayName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(stayName, style: const TextStyle(color: Colors.white)),
      ),
      body: PageView.builder(
        itemCount: photos.length,
        itemBuilder: (context, index) {
          return Center(
            child: InteractiveViewer(
              child: PhotoImage(
                url: photos[index],
                fit: BoxFit.contain,
                fallback: (_) => const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Photo unavailable',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
