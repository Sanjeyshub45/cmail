import 'package:cloud_firestore/cloud_firestore.dart';

class EmailModel {
  const EmailModel({
    required this.id,
    required this.subject,
    required this.snippet,
    required this.fromName,
    required this.fromEmail,
    required this.timestamp,
    this.category,
    this.summaryCache,
    this.isRead = true,
    this.isTrashed = false,
  });

  final String id;
  final String subject;
  final String snippet;
  final String fromName;
  final String fromEmail;
  final DateTime timestamp;
  final String? category;
  final String? summaryCache;
  final bool isRead;
  final bool isTrashed;

  EmailModel copyWith({
    String? id,
    String? subject,
    String? snippet,
    String? fromName,
    String? fromEmail,
    DateTime? timestamp,
    String? category,
    String? summaryCache,
    bool? isRead,
    bool? isTrashed,
  }) {
    return EmailModel(
      id: id ?? this.id,
      subject: subject ?? this.subject,
      snippet: snippet ?? this.snippet,
      fromName: fromName ?? this.fromName,
      fromEmail: fromEmail ?? this.fromEmail,
      timestamp: timestamp ?? this.timestamp,
      category: category ?? this.category,
      summaryCache: summaryCache ?? this.summaryCache,
      isRead: isRead ?? this.isRead,
      isTrashed: isTrashed ?? this.isTrashed,
    );
  }

  factory EmailModel.fromGmailMetadata(Map<String, dynamic> json) {
    final payload = json['payload'] as Map<String, dynamic>? ?? {};
    final headers = (payload['headers'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();

    String headerValue(String name) {
      final header = headers.cast<Map<String, dynamic>?>().firstWhere(
        (item) =>
            (item?['name'] as String? ?? '').toLowerCase() ==
            name.toLowerCase(),
        orElse: () => null,
      );
      return header?['value'] as String? ?? '';
    }

    final from = _parseFrom(headerValue('From'));
    final internalDate = int.tryParse(json['internalDate'] as String? ?? '');

    final labelIds = (json['labelIds'] as List? ?? []).cast<String>();
    final isRead = !labelIds.contains('UNREAD');
    final isTrashed = labelIds.contains('TRASH');

    return EmailModel(
      id: json['id'] as String,
      subject: headerValue('Subject').trim().isEmpty
          ? '(no subject)'
          : headerValue('Subject').trim(),
      snippet: json['snippet'] as String? ?? '',
      fromName: from.$1,
      fromEmail: from.$2,
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        internalDate ?? DateTime.now().millisecondsSinceEpoch,
      ),
      isRead: isRead,
      isTrashed: isTrashed,
    );
  }

  factory EmailModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? {};
    return EmailModel(
      id: data['emailId'] as String? ?? document.id,
      subject: data['subject'] as String? ?? '(no subject)',
      snippet: data['snippet'] as String? ?? '',
      fromName: data['fromName'] as String? ?? '',
      fromEmail: data['fromEmail'] as String? ?? '',
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      category: data['category'] as String?,
      summaryCache: data['summaryCache'] as String?,
      isRead: data['isRead'] as bool? ?? true,
      isTrashed: data['isTrashed'] as bool? ?? false,
    );
  }

  Map<String, Object?> toFirestore({String? categoryOverride}) {
    return {
      'emailId': id,
      'category': categoryOverride ?? category,
      'subject': subject,
      'snippet': snippet,
      'fromName': fromName,
      'fromEmail': fromEmail,
      'timestamp': Timestamp.fromDate(timestamp),
      'summaryCache': summaryCache,
      'isRead': isRead,
      'isTrashed': isTrashed,
    };
  }

  static (String, String) _parseFrom(String raw) {
    final match = RegExp(r'^(.*?)\s*<(.+?)>$').firstMatch(raw.trim());
    if (match == null) {
      final email = raw.trim();
      return (email.split('@').first, email);
    }

    final name = match.group(1)!.replaceAll('"', '').trim();
    final email = match.group(2)!.trim();
    return (name.isEmpty ? email.split('@').first : name, email);
  }
}
