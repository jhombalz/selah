import 'dart:convert';
import 'package:http/http.dart' as http;
import 'bible_video.dart';

class VideoSearchPage {
  final List<BibleVideo> videos;
  final String? nextCursor;
  final String scope;
  const VideoSearchPage(this.videos, this.nextCursor, this.scope);
}

class VideoSearchException implements Exception {
  final String message;
  const VideoSearchException(this.message);
  @override
  String toString() => message;
}

class VideoSearchRepository {
  static const configuredBase = String.fromEnvironment('SELAH_API_BASE_URL',
      defaultValue: 'https://api.iconcept-faas.lguapp.com/api/selah/');
  final Uri base;
  final http.Client client;
  final bool _ownsClient;
  VideoSearchRepository({Uri? base, http.Client? client})
      : base = base ?? Uri.parse(configuredBase),
        client = client ?? http.Client(),
        _ownsClient = client == null;

  Future<VideoSearchPage> search(
      {String? reference, required String language, String? cursor}) async {
    final endpoint =
        Uri.parse('${base.toString().replaceFirst(RegExp(r'/$'), '')}/videos')
            .replace(queryParameters: {
      'language': language,
      if (reference != null) 'reference': reference,
      if (cursor != null) 'cursor': cursor,
    });
    try {
      final response =
          await client.get(endpoint).timeout(const Duration(seconds: 35));
      if (response.statusCode != 200) {
        throw VideoSearchException(response.statusCode == 429
            ? 'Video search is busy or has reached its daily limit. Try the BibleProject collection.'
            : 'Online video search is unavailable. You can still browse BibleProject videos.');
      }
      if (response.bodyBytes.length > 100000) {
        throw const FormatException('Video response too large.');
      }
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (json is! Map<String, dynamic> ||
          json['items'] is! List ||
          (json['items'] as List).length > 10 ||
          (json['nextCursor'] != null &&
              (json['nextCursor'] is! String ||
                  (json['nextCursor'] as String).length > 3000))) {
        throw const FormatException('Invalid video response.');
      }
      final videos = (json['items'] as List)
          .map((item) =>
              BibleVideo.fromSearchJson(Map<String, dynamic>.from(item as Map)))
          .toList();
      if (videos.any((video) =>
          video.language != language || video.searchReference != reference)) {
        throw const FormatException(
            'Video response does not match the search.');
      }
      return VideoSearchPage(videos, json['nextCursor'] as String?,
          json['matchType'] as String? ?? 'general');
    } on VideoSearchException {
      rethrow;
    } catch (_) {
      throw const VideoSearchException(
          'Could not load online videos. Check your connection or browse BibleProject.');
    }
  }

  void close() {
    if (_ownsClient) client.close();
  }
}
