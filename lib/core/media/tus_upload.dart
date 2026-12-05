import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// The backend has no Cloudflare Stream credentials yet (asah-be
/// stream-tus-upload answers "Cloudflare Stream is not configured").
class StreamNotConfigured implements Exception {
  const StreamNotConfigured();
}

/// Resumable upload (tus 1.0) of a video file to Cloudflare Stream.
///
/// asah-be's stream-tus-upload creates the upload and the media_files row
/// (RLS decides who may), and answers with the one-time Cloudflare URL; the
/// file then goes straight to Cloudflare in [chunkSize] pieces, read from disk
/// so a long recording never sits in memory. A dropped chunk is retried from
/// the offset Cloudflare reports, so a flaky outlet wifi only costs one chunk.
class TusUpload {
  TusUpload({
    required this.client,
    required this.createUrl,
    required this.headers,
    this.chunkSize = 8 * 1024 * 1024,
    this.retryDelays = const [Duration(seconds: 1), Duration(seconds: 3), Duration(seconds: 10), Duration(seconds: 30)],
  }) : assert(chunkSize % (256 * 1024) == 0, 'Cloudflare needs chunks in multiples of 256 KiB');

  final http.Client client;

  /// stream-tus-upload URL, with ?kind=...
  final Uri createUrl;

  /// Supabase auth headers for the creation request.
  final Map<String, String> headers;

  /// At least 5 MiB and a multiple of 256 KiB (Cloudflare's rule for all but the last chunk).
  final int chunkSize;
  final List<Duration> retryDelays;

  static const _tus = {'Tus-Resumable': '1.0.0'};

  /// Uploads [file] and returns the media_files id.
  Future<String> send(File file, {String? name, void Function(double)? onProgress}) async {
    final length = await file.length();
    final created = await client.post(createUrl, headers: {
      ...headers,
      ..._tus,
      'Upload-Length': '$length',
      if (name != null) 'Upload-Metadata': 'name ${base64.encode(utf8.encode(name))}',
    });
    if (created.statusCode != 201) {
      if (created.body.contains('not configured')) throw const StreamNotConfigured();
      throw HttpException('Video upload could not start (${created.statusCode}): ${_message(created.body)}');
    }
    final location = created.headers['location'];
    final mediaId = created.headers['x-media-file-id'];
    if (location == null || mediaId == null) throw const HttpException('Video upload could not start: no upload URL');
    final target = Uri.parse(location);

    final raf = await file.open();
    try {
      var offset = 0;
      var failures = 0;
      onProgress?.call(0);
      while (offset < length) {
        final size = math.min(chunkSize, length - offset);
        await raf.setPosition(offset);
        final Uint8List chunk = await raf.read(size);
        try {
          final res = await client.patch(target,
              headers: {
                ..._tus,
                'Upload-Offset': '$offset',
                'Content-Type': 'application/offset+octet-stream',
              },
              body: chunk);
          if (res.statusCode != 204) throw HttpException('chunk ${res.statusCode}: ${_message(res.body)}');
          offset = int.tryParse(res.headers['upload-offset'] ?? '') ?? offset + size;
          failures = 0;
          onProgress?.call(offset / length);
        } catch (e) {
          if (failures >= retryDelays.length) rethrow;
          await Future<void>.delayed(retryDelays[failures++]);
          // Ask Cloudflare how much it kept, then carry on from there.
          offset = await _serverOffset(target) ?? offset;
        }
      }
    } finally {
      await raf.close();
    }
    return mediaId;
  }

  Future<int?> _serverOffset(Uri target) async {
    try {
      final res = await client.head(target, headers: _tus);
      return int.tryParse(res.headers['upload-offset'] ?? '');
    } catch (_) {
      return null;
    }
  }

  static String _message(String body) {
    try {
      final j = jsonDecode(body);
      if (j is Map && j['error'] != null) return '${j['error']}';
      if (j is Map && j['errors'] is List) return (j['errors'] as List).map((e) => e['message']).join(', ');
    } catch (_) {}
    return body.length > 200 ? body.substring(0, 200) : body;
  }
}
