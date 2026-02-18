import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as parser;

class MetadataService {
  static final MetadataService _instance = MetadataService._internal();

  factory MetadataService() {
    return _instance;
  }

  MetadataService._internal();

  Future<String?> fetchTitle(String url) async {
    try {
      String targetUrl = url.trim();
      if (!targetUrl.startsWith('http')) {
        targetUrl = 'https://$targetUrl';
      }

      final response = await http.get(Uri.parse(targetUrl)).timeout(
            const Duration(seconds: 5),
          );

      if (response.statusCode == 200) {
        final document = parser.parse(response.body);
        final titleElement = document.querySelector('title');
        if (titleElement != null && titleElement.text.trim().isNotEmpty) {
          return titleElement.text.trim();
        }
      }
    } catch (e) {
      // Ignore errors (timeouts, invalid URLs, etc.)
      return null;
    }
    return null;
  }
}
