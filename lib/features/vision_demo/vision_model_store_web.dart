import 'package:flutter_app/features/vision_demo/vision_models.dart';

Future<String?> findDownloadedModel(DownloadableModel model) async => null;

Future<String> downloadModel(
  DownloadableModel model, {
  void Function(double progress)? onProgress,
  bool Function()? isCancelled,
}) => Future.error(UnsupportedError('Model inference requires a native device.'));

Future<void> deleteDownloadedModel(DownloadableModel model) async {}
