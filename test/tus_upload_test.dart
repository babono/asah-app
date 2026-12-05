import 'dart:io';

import 'package:asah/core/media/tus_upload.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _chunk = 256 * 1024;

void main() {
  late Directory dir;
  late File file;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('tus');
    file = File('${dir.path}/clip.mp4');
    await file.writeAsBytes(List.generate(_chunk * 2 + 1000, (i) => i % 251));
  });
  tearDown(() => dir.delete(recursive: true));

  TusUpload upload(MockClient client) => TusUpload(
        client: client,
        createUrl: Uri.parse('https://be.test/functions/v1/stream-tus-upload?kind=practical_video'),
        headers: const {'Authorization': 'Bearer t'},
        chunkSize: _chunk,
        retryDelays: const [Duration.zero, Duration.zero],
      );

  test('creates the upload, sends every chunk in order and reports progress', () async {
    final received = <int>[];
    final client = MockClient((req) async {
      if (req.method == 'POST') {
        expect(req.headers['Upload-Length'], '${_chunk * 2 + 1000}');
        expect(req.headers['Tus-Resumable'], '1.0.0');
        expect(req.headers['Upload-Metadata'], startsWith('name '));
        return http.Response('', 201, headers: {'location': 'https://upload.cf/abc', 'x-media-file-id': 'm1'});
      }
      expect(req.method, 'PATCH');
      final offset = int.parse(req.headers['Upload-Offset']!);
      expect(offset, received.length);
      received.addAll(req.bodyBytes);
      return http.Response('', 204, headers: {'upload-offset': '${received.length}'});
    });
    final progress = <double>[];
    final id = await upload(client).send(file, name: 'clip.mp4', onProgress: progress.add);
    expect(id, 'm1');
    expect(received, await file.readAsBytes());
    expect(progress.first, 0);
    expect(progress.last, 1);
  });

  test('resumes from the offset the server kept after a dropped chunk', () async {
    var patches = 0;
    var kept = 0;
    final client = MockClient((req) async {
      if (req.method == 'POST') {
        return http.Response('', 201, headers: {'location': 'https://upload.cf/abc', 'x-media-file-id': 'm2'});
      }
      if (req.method == 'HEAD') return http.Response('', 200, headers: {'upload-offset': '$kept'});
      patches++;
      if (patches == 2) throw const SocketException('wifi dropped');
      expect(int.parse(req.headers['Upload-Offset']!), kept);
      kept += req.bodyBytes.length;
      return http.Response('', 204, headers: {'upload-offset': '$kept'});
    });
    expect(await upload(client).send(file), 'm2');
    expect(kept, await file.length());
    expect(patches, 4);
  });

  test('gives up after the retries run out', () async {
    final client = MockClient((req) async {
      if (req.method == 'POST') {
        return http.Response('', 201, headers: {'location': 'https://upload.cf/abc', 'x-media-file-id': 'm3'});
      }
      if (req.method == 'HEAD') return http.Response('', 200, headers: {'upload-offset': '0'});
      return http.Response('{"error":"boom"}', 500);
    });
    expect(upload(client).send(file), throwsA(isA<HttpException>()));
  });

  test('says so when the backend has no Stream credentials', () async {
    final client = MockClient((_) async => http.Response('{"error":"Cloudflare Stream is not configured"}', 503));
    expect(upload(client).send(file), throwsA(isA<StreamNotConfigured>()));
  });
}
