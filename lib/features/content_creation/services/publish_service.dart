import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../api/api_client.dart';
import '../models/editing_session.dart';

const _cloudName = 'n9ewqxip';
const _uploadPreset = 'instagram_uploads';

class PublishService {
  static Future<String> uploadFile(File file) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/auto/upload'),
    );
    request.fields['upload_preset'] = _uploadPreset;
    request.files.add(await http.MultipartFile.fromPath('file', file.path));
    final streamed = await request.send().timeout(const Duration(seconds: 120));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode >= 400) {
      throw Exception('Upload failed (${response.statusCode}).');
    }
    final data = jsonDecode(response.body);
    final url = (data is Map ? (data['secure_url'] ?? data['url']) : null);
    if (url is! String || url.isEmpty) {
      throw Exception('The upload returned no link.');
    }
    return url;
  }

  static Future<void> publish({
    required ApiClient api,
    required String userId,
    required EditingSession session,
    required List<File> exportedFiles,
  }) async {
    if (exportedFiles.isEmpty) throw Exception('Nothing to publish.');
    final urls = <String>[];
    for (final file in exportedFiles) {
      urls.add(await uploadFile(file));
    }
    final mediaUri = urls.first;
    if (session.asStory) {
      await api.post('/stories', {'userId': userId, 'mediaUri': mediaUri});
    } else {
      await api.post('/posts', {
        'userId': userId,
        'caption': session.caption.trim(),
        'mediaUri': mediaUri,
      });
    }
  }
}
