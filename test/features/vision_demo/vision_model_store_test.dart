import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_app/features/vision_demo/vision_model_store_native.dart';
import 'package:flutter_app/features/vision_demo/vision_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final payload = List<int>.generate(300000, (index) => index % 251);
  late HttpServer server;
  late Directory directory;
  late File target;

  DownloadableModel model({String path = '/model', String? hash}) => DownloadableModel(
    name: 'Test',
    license: 'Apache-2.0',
    source: 'localhost',
    url: 'http://127.0.0.1:${server.port}$path',
    fileName: 'test.onnx',
    sizeBytes: payload.length,
    sha256: hash ?? sha256.convert(payload).toString(),
  );

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('cv-model-test');
    target = File('${directory.path}/models/test.onnx');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0)
      ..listen((request) async {
        if (request.uri.path == '/model') {
          request.response.add(payload);
        } else {
          request.response.statusCode = HttpStatus.notFound;
        }
        await request.response.close();
      });
  });

  tearDown(() async {
    await server.close(force: true);
    await directory.delete(recursive: true);
  });

  void expectNoFiles() => expect(target.parent.listSync(), isEmpty);

  test('stores a verified download and reports progress', () async {
    final progress = <double>[];
    final path = await downloadModelTo(target, model(), onProgress: progress.add);
    expect(path, target.path);
    expect(await target.readAsBytes(), payload);
    expect(progress.last, 1);
    expect(target.parent.listSync(), hasLength(1));
  });

  test('rejects content with another hash', () async {
    await expectLater(downloadModelTo(target, model(hash: 'other')), throwsFormatException);
    expectNoFiles();
  });

  test('reports server errors', () async {
    await expectLater(downloadModelTo(target, model(path: '/missing')), throwsA(isA<HttpException>()));
    expectNoFiles();
  });

  test('stops when cancelled', () async {
    await expectLater(downloadModelTo(target, model(), isCancelled: () => true), throwsA(isA<ModelDownloadCancelled>()));
    expectNoFiles();
  });

  test('catalog entries are pinned, verifiable and licensed', () {
    const depth = depthAnythingV2Small;
    expect(depth.url, matches(RegExp('/resolve/[0-9a-f]{40}/')));
    expect(depth.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(depth.license, 'Apache-2.0');
    expect(depth.sizeLabel, '27 MB');
  });
}
