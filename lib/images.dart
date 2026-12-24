import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;

import 'config.dart';
import 'theme.dart';

const transferImageBucket = 'transfer-images';

class PickedImage {
  PickedImage(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

String imageExt(String name) {
  final i = name.lastIndexOf('.');
  final x = i < 0 ? '' : name.substring(i + 1).toLowerCase();
  return (x == 'png' || x == 'webp') ? x : 'jpg';
}

String imageMime(String ext) => ext == 'png' ? 'image/png' : (ext == 'webp' ? 'image/webp' : 'image/jpeg');

Future<Map<String, String>> signedUrlsFor(String bucket, List<String> paths) async {
  if (paths.isEmpty) return <String, String>{};
  try {
    final res = await db.storage.from(bucket).createSignedUrls(paths, 3600);
    return {for (final r in res) r.path: r.signedUrl};
  } catch (_) {
    return <String, String>{};
  }
}

void showImageDialog(BuildContext context, String url) => showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(10),
        child: Stack(children: [
          InteractiveViewer(child: Center(child: Image.network(url))),
          Positioned(top: 4, right: 4, child: IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close, color: Colors.white))),
        ]),
      ),
    );

class ImageEditController extends ChangeNotifier {
  ImageEditController(this.bucket, List<String> existing, {this.max = 4}) : paths = [...existing];

  final String bucket;
  final int max;
  final List<String> paths;
  final List<PickedImage> added = [];
  final List<String> removed = [];
  Map<String, String> urls = <String, String>{};
  String? error;
  final ImagePicker _picker = ImagePicker();

  int get count => paths.length + added.length;
  bool get changed => added.isNotEmpty || removed.isNotEmpty;

  Future<void> loadUrls() async {
    urls = await signedUrlsFor(bucket, paths);
    notifyListeners();
  }

  Future<void> pick() async {
    final room = max - count;
    if (room <= 0) {
      error = 'Es sind höchstens $max Bilder möglich.';
      notifyListeners();
      return;
    }
    try {
      final files = await _picker.pickMultiImage(maxWidth: 2000, maxHeight: 2000, imageQuality: 85);
      var tooBig = false;
      for (final f in files.take(room)) {
        final bytes = await f.readAsBytes();
        if (bytes.length > 5 * 1024 * 1024) {
          tooBig = true;
          continue;
        }
        added.add(PickedImage(f.name, bytes));
      }
      error = tooBig ? 'Ein Bild ist größer als 5 MB und wurde übersprungen.' : null;
    } catch (_) {
      error = 'Die Bilder konnten nicht geladen werden.';
    }
    notifyListeners();
  }

  void removePath(String p) {
    paths.remove(p);
    removed.add(p);
    error = null;
    notifyListeners();
  }

  void removeAdded(PickedImage i) {
    added.remove(i);
    error = null;
    notifyListeners();
  }

  /// Lädt neue Bilder hoch, schreibt die Pfadliste über [saveDb] und löscht entfernte Dateien.
  /// Gibt false zurück, wenn etwas nicht geklappt hat.
  Future<bool> commit(String id, Future<void> Function(List<String> all) saveDb) async {
    if (!changed) return true;
    var ok = true;
    final up = <String>[];
    for (var i = 0; i < added.length; i++) {
      try {
        final ext = imageExt(added[i].name);
        final path = '$id/${DateTime.now().millisecondsSinceEpoch}_$i.$ext';
        await db.storage.from(bucket).uploadBinary(path, added[i].bytes, fileOptions: FileOptions(contentType: imageMime(ext)));
        up.add(path);
      } catch (_) {
        ok = false;
      }
    }
    try {
      await saveDb([...paths, ...up]);
    } catch (_) {
      if (up.isNotEmpty) {
        try {
          await db.storage.from(bucket).remove(up);
        } catch (_) {}
      }
      return false;
    }
    if (removed.isNotEmpty) {
      try {
        await db.storage.from(bucket).remove(removed);
      } catch (_) {}
    }
    return ok;
  }
}

class ImageEditor extends StatelessWidget {
  const ImageEditor({super.key, required this.controller, required this.title, required this.hint});
  final ImageEditController controller;
  final String title;
  final String hint;

  Widget _thumb(Widget child, VoidCallback onRemove) => Stack(children: [
        ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 96, height: 96, child: child)),
        Positioned(
          top: 3,
          right: 3,
          child: GestureDetector(onTap: onRemove, child: const CircleAvatar(radius: 12, backgroundColor: Colors.black87, child: Icon(Icons.close, size: 14, color: Colors.white))),
        ),
      ]);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(hint, style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.35)),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final p in controller.paths)
              _thumb(controller.urls[p] == null ? const Center(child: Icon(Icons.image_outlined)) : Image.network(controller.urls[p]!, fit: BoxFit.cover), () => controller.removePath(p)),
            for (final n in controller.added) _thumb(Image.memory(n.bytes, fit: BoxFit.cover), () => controller.removeAdded(n)),
            if (controller.count < controller.max)
              InkWell(
                onTap: controller.pick,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(border: Border.all(color: AppColors.muted), borderRadius: BorderRadius.circular(12)),
                  child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_photo_alternate_outlined, size: 30), SizedBox(height: 4), Text('Bild', style: TextStyle(fontSize: 12))]),
                ),
              ),
          ]),
          if (controller.error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(controller.error!, style: const TextStyle(color: Color(0xFFE5534B), fontSize: 13))),
          const SizedBox(height: 8),
        ]),
      );
}

class ImageStrip extends StatelessWidget {
  const ImageStrip({super.key, required this.paths, required this.urls});
  final List<String> paths;
  final Map<String, String> urls;

  @override
  Widget build(BuildContext context) {
    final shown = [for (final p in paths) if (urls[p] != null) p];
    if (shown.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 160,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final p in shown)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: GestureDetector(
                onTap: () => showImageDialog(context, urls[p]!),
                child: ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.network(urls[p]!, height: 160, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
              ),
            ),
        ]),
      ),
      const Padding(padding: EdgeInsets.only(top: 4), child: Text('Tippe auf ein Bild, um es groß zu sehen.', style: TextStyle(color: AppColors.muted, fontSize: 12))),
    ]);
  }
}
