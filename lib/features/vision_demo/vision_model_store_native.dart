import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_app/features/vision_demo/vision_models.dart';
import 'package:path_provider/path_provider.dart';

Future<File> _modelFile(DownloadableModel model) async {
  final support = await getApplicationSupportDirectory();
  return File('${support.path}/models/${model.fileName}');
}

/// Path of a completely downloaded model, or null.
Future<String?> findDownloadedModel(DownloadableModel model) async {
  final file = await _modelFile(model);
  // Only verified downloads get this name, so checking the size is enough.
  return file.existsSync() && file.lengthSync() == model.sizeBytes ? file.path : null;
}

/// Downloads [model] after an explicit user action and verifies its SHA-256.
Future<String> downloadModel(
  DownloadableModel model, {
  void Function(double progress)? onProgress,
  bool Function()? isCancelled,
}) async => downloadModelTo(await _modelFile(model), model, onProgress: onProgress, isCancelled: isCancelled);

Future<String> downloadModelTo(
  File file,
  DownloadableModel model, {
  void Function(double progress)? onProgress,
  bool Function()? isCancelled,
}) async {
  await file.parent.create(recursive: true);
  final partial = File('${file.path}.part');
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final response = await (await client.getUrl(Uri.parse(model.url))).close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('Server answered ${response.statusCode}');
    }
    final sink = partial.openWrite();
    var received = 0;
    try {
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        if (isCancelled?.call() ?? false) throw const ModelDownloadCancelled();
        received += chunk.length;
        if (received > model.sizeBytes) break;
        sink.add(chunk);
        // Wait for the disk, so that a fast network does not fill the memory.
        if (received % (4 << 20) < chunk.length) await sink.flush();
        onProgress?.call(received / model.sizeBytes);
      }
    } finally {
      await sink.close();
    }
    final digest = await sha256.bind(partial.openRead()).first;
    if (digest.toString() != model.sha256) {
      throw const FormatException('The downloaded model is incomplete or has changed.');
    }
    await partial.rename(file.path);
    return file.path;
  } finally {
    client.close(force: true);
    if (partial.existsSync()) await partial.delete();
  }
}

Future<void> deleteDownloadedModel(DownloadableModel model) async {
  final file = await _modelFile(model);
  if (file.existsSync()) await file.delete();
}
