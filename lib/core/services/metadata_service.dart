import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as parser;

class PageMetadata {
  final String title;
  final String description;
  final String imageUrl;
  final String domain;

  const PageMetadata({
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.domain,
  });
}

class MetadataService {
  static final MetadataService _instance = MetadataService._internal();

  factory MetadataService() {
    return _instance;
  }

  MetadataService._internal();

  /// Fetch full page metadata (title, description, image, domain).
  Future<PageMetadata> fetchMetadata(String url) async {
    String targetUrl = url.trim();
    if (!targetUrl.startsWith('http')) {
      targetUrl = 'https://$targetUrl';
    }

    final uri = Uri.parse(targetUrl);
    final domain = uri.host.replaceFirst(RegExp(r'^www\.'), '');

    String title = url;
    String description = '';
    String imageUrl = '';

    try {
      final response = await http.get(uri).timeout(
            const Duration(seconds: 5),
          );

      if (response.statusCode == 200) {
        final document = parser.parse(response.body);

        // Title: og:title → <title> → URL
        final ogTitle = document
            .querySelector('meta[property="og:title"]')
            ?.attributes['content'];
        final htmlTitle = document.querySelector('title')?.text.trim();
        title = _firstNonEmpty([ogTitle, htmlTitle]) ?? url;

        // Description: og:description → meta description
        final ogDesc = document
            .querySelector('meta[property="og:description"]')
            ?.attributes['content'];
        final metaDesc = document
            .querySelector('meta[name="description"]')
            ?.attributes['content'];
        description = _firstNonEmpty([ogDesc, metaDesc]) ?? '';

        // Image: og:image
        final ogImage = document
            .querySelector('meta[property="og:image"]')
            ?.attributes['content'];
        if (ogImage != null && ogImage.isNotEmpty) {
          // Handle relative URLs
          imageUrl = ogImage.startsWith('http')
              ? ogImage
              : uri.resolve(ogImage).toString();
        }
      }
    } catch (_) {
      // Best effort — fallback to defaults
    }

    return PageMetadata(
      title: title,
      description: description,
      imageUrl: imageUrl,
      domain: domain,
    );
  }

  /// Legacy helper — returns just the title.
  Future<String?> fetchTitle(String url) async {
    try {
      final meta = await fetchMetadata(url);
      return meta.title;
    } catch (_) {
      return null;
    }
  }

  String? _firstNonEmpty(List<String?> values) {
    for (final v in values) {
      if (v != null && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }
}
