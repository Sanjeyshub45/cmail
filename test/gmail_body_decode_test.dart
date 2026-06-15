import 'dart:convert';

import 'package:cmail/features/inbox/data/gmail_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('decodeBody reads inline html body', () async {
    final repository = GmailRepository(null);
    final encoded = base64Url.encode(utf8.encode('<p>Hello</p>'));

    final body = await repository.decodeBody('email-1', {
      'payload': {
        'mimeType': 'multipart/alternative',
        'parts': [
          {
            'mimeType': 'text/html',
            'body': {'data': encoded},
          },
        ],
      },
    }, const {});

    expect(body, '<p>Hello</p>');
  });

  test('decodeBody reads attachment-backed html body', () async {
    final encoded = base64Url.encode(utf8.encode('<p>Attachment body</p>'));
    final repository = GmailRepository(
      null,
      client: MockClient((request) async {
        expect(
          request.url.toString(),
          'https://gmail.googleapis.com/gmail/v1/users/me/messages/email-2/attachments/part-1',
        );
        expect(request.headers['Authorization'], 'Bearer token');

        return http.Response(jsonEncode({'data': encoded}), 200);
      }),
    );

    final body = await repository.decodeBody(
      'email-2',
      {
        'payload': {
          'mimeType': 'multipart/alternative',
          'parts': [
            {
              'mimeType': 'text/html',
              'body': {'attachmentId': 'part-1'},
            },
          ],
        },
      },
      const {'Authorization': 'Bearer token'},
    );

    expect(body, '<p>Attachment body</p>');
  });
}
