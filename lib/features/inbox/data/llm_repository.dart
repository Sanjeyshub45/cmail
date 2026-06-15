import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../domain/email_model.dart';

class LlmRepository {
  LlmRepository({
    required FirebaseFirestore firestore,
    required FirebaseAuth firebaseAuth,
    required FlutterSecureStorage secureStorage,
    required String defaultApiKey,
    required String defaultProvider,
  }) : _firestore = firestore,
       _firebaseAuth = firebaseAuth,
       _secureStorage = secureStorage,
       _defaultApiKey = defaultApiKey,
       _defaultProvider = defaultProvider;

  static const _claudeUrl = 'https://api.anthropic.com/v1/messages';
  static const _openAiUrl = 'https://api.openai.com/v1/chat/completions';
  static const _groqUrl = 'https://api.groq.com/openai/v1/chat/completions';
  static const _groqModel = 'llama-3.1-8b-instant';

  final FirebaseFirestore _firestore;
  final FirebaseAuth _firebaseAuth;
  final FlutterSecureStorage _secureStorage;
  final String _defaultApiKey;
  final String _defaultProvider;

  CollectionReference<Map<String, dynamic>>? get _emailsRef {
    final uid = _firebaseAuth.currentUser?.uid;
    if (uid == null) return null;
    return _firestore.collection('users/$uid/emails');
  }

  Future<void> classifyEmails(List<EmailModel> emails) async {
    final ref = _emailsRef;
    if (ref == null || emails.isEmpty) return;

    final uncached = <EmailModel>[];
    for (final email in emails) {
      final document = await ref.doc(email.id).get();
      if (!document.exists || document.data()?['category'] == null) {
        uncached.add(email);
      }
    }

    for (var i = 0; i < uncached.length; i += 20) {
      final end = (i + 20).clamp(0, uncached.length);
      await _classifyBatch(uncached.sublist(i, end));
    }
  }

  Future<void> _classifyBatch(List<EmailModel> emails) async {
    final ref = _emailsRef;
    if (ref == null || emails.isEmpty) return;

    final emailData = emails
        .map(
          (email) => {
            'id': email.id,
            'subject': email.subject,
            'snippet': email.snippet.length > 120
                ? email.snippet.substring(0, 120)
                : email.snippet,
          },
        )
        .toList();

    const instructions = '''
Classify each email into exactly ONE category:
very_important | promotional | recruitment | real_person | wishes_events | invoices_billing

Definitions:
- very_important: urgent action required, deadlines, account suspended/warnings, legal, security alerts
- promotional: marketing emails, discounts, newsletters, no-reply senders, offers
- recruitment: job offers, interview invites, hiring messages, recruiter outreach, LinkedIn jobs
- real_person: direct personal message, human tone, someone you'd reply to personally
- wishes_events: birthday/anniversary wishes, event invitations, RSVP requests, congratulations
- invoices_billing: invoices, payment receipts, subscription renewals, billing statements

Return ONLY a valid JSON array, no explanation, no markdown:
[{"id":"...","category":"..."}]
''';

    try {
      final response = await _callLlm(
        '$instructions\nEmails:\n${jsonEncode(emailData)}',
        maxTokens: 500,
      );
      final clean = response.replaceAll(RegExp(r'```json?|```'), '').trim();
      final parsed = jsonDecode(clean) as List;

      final batch = _firestore.batch();
      for (final item in parsed.whereType<Map>()) {
        final emailId = item['id'] as String?;
        final category = item['category'] as String?;
        if (emailId == null || category == null) continue;
        final email = emails.firstWhere((candidate) => candidate.id == emailId);

        batch.set(ref.doc(emailId), {
          ...email.toFirestore(categoryOverride: category),
          'classifiedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      await batch.commit();
    } catch (error) {
      debugPrint('Classification failed: $error');
    }
  }

  Future<String> summarizeEmail(String emailId, String body) async {
    final ref = _emailsRef;
    final document = await ref?.doc(emailId).get();
    final cached = document?.data()?['summaryCache'] as String?;
    if (cached != null && cached.isNotEmpty) return cached;

    final text = body.length > 3000 ? '${body.substring(0, 3000)}...' : body;
    const prompt = '''
Summarize this email in exactly 3 concise bullet points.
Each bullet should be one short sentence.
Focus on what it is about, any action required, and key details.

Email:
''';

    final summary = await _callLlm('$prompt$text', maxTokens: 220);
    await ref?.doc(emailId).set({
      'summaryCache': summary,
    }, SetOptions(merge: true));
    return summary;
  }

  Future<String> _callLlm(String prompt, {required int maxTokens}) async {
    final userKey = await _secureStorage.read(key: 'user_api_key');
    final provider = await _secureStorage.read(key: 'llm_provider');
    final apiKey = (userKey != null && userKey.isNotEmpty)
        ? userKey
        : _defaultApiKey;

    if (apiKey.isEmpty) {
      throw StateError('Add an LLM API key in Settings or pass LLM_API_KEY.');
    }

    switch (provider ?? _defaultProvider) {
      case 'groq':
        return _callGroq(prompt, apiKey, maxTokens);
      case 'openai':
        return _callOpenAi(prompt, apiKey, maxTokens);
      case 'claude':
      default:
        return _callClaude(prompt, apiKey, maxTokens);
    }
  }

  Future<String> _callClaude(
    String prompt,
    String apiKey,
    int maxTokens,
  ) async {
    final response = await http.post(
      Uri.parse(_claudeUrl),
      headers: {
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
        'content-type': 'application/json',
      },
      body: jsonEncode({
        'model': 'claude-3-5-haiku-latest',
        'max_tokens': maxTokens,
        'messages': [
          {'role': 'user', 'content': prompt},
        ],
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Claude API error ${response.statusCode}: ${response.body}',
      );
    }
    return (jsonDecode(response.body)['content'][0]['text'] as String).trim();
  }

  Future<String> _callOpenAi(
    String prompt,
    String apiKey,
    int maxTokens,
  ) async {
    final response = await http.post(
      Uri.parse(_openAiUrl),
      headers: {
        'Authorization': 'Bearer $apiKey',
        'content-type': 'application/json',
      },
      body: jsonEncode({
        'model': 'gpt-4o-mini',
        'max_tokens': maxTokens,
        'messages': [
          {'role': 'user', 'content': prompt},
        ],
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'OpenAI API error ${response.statusCode}: ${response.body}',
      );
    }
    return (jsonDecode(response.body)['choices'][0]['message']['content']
            as String)
        .trim();
  }

  Future<String> _callGroq(String prompt, String apiKey, int maxTokens) async {
    final response = await http.post(
      Uri.parse(_groqUrl),
      headers: {
        'Authorization': 'Bearer $apiKey',
        'content-type': 'application/json',
      },
      body: jsonEncode({
        'model': _groqModel,
        'max_completion_tokens': maxTokens,
        'temperature': 0.1,
        'messages': [
          {'role': 'user', 'content': prompt},
        ],
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Groq API error ${response.statusCode}: ${response.body}',
      );
    }
    return (jsonDecode(response.body)['choices'][0]['message']['content']
            as String)
        .trim();
  }
}
