import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../auth/data/auth_repository.dart';
import '../domain/email_model.dart';

class GmailRepository {
  GmailRepository(AuthRepository? authRepository, {http.Client? client})
    : _authRepository = authRepository,
      _client = client ?? http.Client();

  static const _baseUrl = 'https://gmail.googleapis.com/gmail/v1/users/me';

  final AuthRepository? _authRepository;
  final http.Client _client;

  Future<List<EmailModel>> fetchEmailMetadata({
    int maxResults = 50,
    DateTime? now,
    String? customQuery,
  }) async {
    final headers = await _requireAuthRepository().getGmailAuthHeaders();
    final query = customQuery ?? recentSyncWindowQuery(now ?? DateTime.now());
    final listResponse = await _client.get(
      Uri.parse('$_baseUrl/messages').replace(
        queryParameters: {
          'maxResults': '$maxResults',
          'fields': 'messages(id)',
          'q': query,
        },
      ),
      headers: headers,
    );
    _checkResponse(listResponse);

    final ids = (jsonDecode(listResponse.body)['messages'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((message) => message['id'] as String)
        .toList();

    final responses = await Future.wait(
      ids.map(
        (id) => _client.get(
          Uri.parse(
            '$_baseUrl/messages/$id'
            '?format=metadata'
            '&metadataHeaders=From'
            '&metadataHeaders=Subject'
            '&fields=id,snippet,internalDate,labelIds,payload(headers)',
          ),
          headers: headers,
        ),
      ),
    );

    return responses
        .where((response) => response.statusCode == 200)
        .map(
          (response) => EmailModel.fromGmailMetadata(jsonDecode(response.body)),
        )
        .toList();
  }

  static String recentSyncWindowQuery(DateTime now) {
    final localToday = DateTime(now.year, now.month, now.day);
    final start = localToday.subtract(const Duration(days: 3, seconds: 1));
    final startSeconds = start.toUtc().millisecondsSinceEpoch ~/ 1000;
    return 'after:$startSeconds';
  }

  Future<String> fetchEmailBody(String emailId) async {
    final headers = await _requireAuthRepository().getGmailAuthHeaders();
    final response = await _client.get(
      Uri.parse('$_baseUrl/messages/$emailId?format=full'),
      headers: headers,
    );
    _checkResponse(response);
    return decodeBody(
      emailId,
      jsonDecode(response.body) as Map<String, dynamic>,
      headers,
    );
  }

  Future<void> trashEmail(String emailId) async {
    final headers = await _requireAuthRepository().getGmailAuthHeaders();
    final response = await _client.post(
      Uri.parse('$_baseUrl/messages/$emailId/trash'),
      headers: headers,
    );
    _checkResponse(response);
  }

  Future<void> markEmailAsRead(String emailId) async {
    final headers = await _requireAuthRepository().getGmailAuthHeaders();
    final reqHeaders = Map<String, String>.from(headers);
    reqHeaders['Content-Type'] = 'application/json';
    final response = await _client.post(
      Uri.parse('$_baseUrl/messages/$emailId/modify'),
      headers: reqHeaders,
      body: jsonEncode({
        'removeLabelIds': ['UNREAD'],
      }),
    );
    _checkResponse(response);
  }

  Future<void> markEmailAsUnread(String emailId) async {
    final headers = await _requireAuthRepository().getGmailAuthHeaders();
    final reqHeaders = Map<String, String>.from(headers);
    reqHeaders['Content-Type'] = 'application/json';
    final response = await _client.post(
      Uri.parse('$_baseUrl/messages/$emailId/modify'),
      headers: reqHeaders,
      body: jsonEncode({
        'addLabelIds': ['UNREAD'],
      }),
    );
    _checkResponse(response);
  }

  Future<void> sendEmail(String to, String subject, String body) async {
    final headers = await _requireAuthRepository().getGmailAuthHeaders();
    final reqHeaders = Map<String, String>.from(headers);
    reqHeaders['Content-Type'] = 'application/json';

    final rawMessage = 'To: $to\r\n'
        'Subject: $subject\r\n'
        'Content-Type: text/plain; charset="UTF-8"\r\n\r\n'
        '$body';

    final encodedMessage = base64Url.encode(utf8.encode(rawMessage));

    final response = await _client.post(
      Uri.parse('$_baseUrl/messages/send'),
      headers: reqHeaders,
      body: jsonEncode({'raw': encodedMessage}),
    );
    _checkResponse(response);
  }

  Future<String> decodeBody(
    String emailId,
    Map<String, dynamic> message,
    Map<String, String> headers,
  ) async {
    final payload = message['payload'] as Map<String, dynamic>?;
    final encoded =
        await extractBody(emailId, payload, 'text/html', headers) ??
        await extractBody(emailId, payload, 'text/plain', headers);

    if (encoded == null || encoded.isEmpty) {
      return '<p>No content.</p>';
    }

    final bytes = base64Url.decode(base64Url.normalize(encoded));
    return utf8.decode(bytes);
  }

  Future<String?> extractBody(
    String emailId,
    Map<String, dynamic>? payload,
    String mimeType,
    Map<String, String> headers,
  ) async {
    if (payload == null) return null;
    if (payload['mimeType'] == mimeType) {
      final body = payload['body'] as Map<String, dynamic>?;
      final data = body?['data'] as String?;
      if (data != null && data.isNotEmpty) return data;

      final attachmentId = body?['attachmentId'] as String?;
      if (attachmentId != null && attachmentId.isNotEmpty) {
        return fetchAttachmentBody(emailId, attachmentId, headers);
      }
    }

    for (final part in payload['parts'] as List? ?? const []) {
      final result = await extractBody(
        emailId,
        part as Map<String, dynamic>,
        mimeType,
        headers,
      );
      if (result != null) return result;
    }
    return null;
  }

  Future<String> fetchAttachmentBody(
    String emailId,
    String attachmentId,
    Map<String, String> headers,
  ) async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/messages/$emailId/attachments/$attachmentId'),
      headers: headers,
    );
    _checkResponse(response);
    return (jsonDecode(response.body) as Map<String, dynamic>)['data']
            as String? ??
        '';
  }

  void _checkResponse(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Gmail API error ${response.statusCode}: ${response.body}',
      );
    }
  }

  AuthRepository _requireAuthRepository() {
    final authRepository = _authRepository;
    if (authRepository == null) {
      throw StateError('Gmail auth is not configured.');
    }
    return authRepository;
  }
}
