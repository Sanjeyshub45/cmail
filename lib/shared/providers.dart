import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/data/auth_repository.dart';
import '../features/inbox/data/demo_email_data.dart';
import '../features/inbox/data/email_cache.dart';
import '../features/inbox/data/gmail_repository.dart';
import '../features/inbox/data/llm_repository.dart';
import '../features/inbox/domain/email_model.dart';
import '../features/settings/data/settings_repository.dart';

final authRepositoryProvider = Provider((ref) => AuthRepository());

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

final gmailRepositoryProvider = Provider((ref) {
  return GmailRepository(ref.watch(authRepositoryProvider));
});

final emailCacheProvider = Provider((ref) => EmailCache());

final llmRepositoryProvider = Provider((ref) {
  return LlmRepository(
    firestore: FirebaseFirestore.instance,
    firebaseAuth: FirebaseAuth.instance,
    secureStorage: const FlutterSecureStorage(),
    defaultApiKey: const String.fromEnvironment('LLM_API_KEY'),
    defaultProvider: const String.fromEnvironment(
      'LLM_PROVIDER',
      defaultValue: 'groq',
    ),
  );
});

final settingsRepositoryProvider = Provider(
  (ref) => SettingsRepository(const FlutterSecureStorage()),
);

final settingsProvider = FutureProvider((ref) {
  return ref.watch(settingsRepositoryProvider).load();
});

final emailsByCategoryProvider =
    StreamProvider.family<List<EmailModel>, String>((ref, category) {
      final authState = ref.watch(authStateProvider);
      final user = authState.hasValue ? authState.value : null;
      if (user == null) {
        return Stream.value(
          demoEmails.where((email) => email.category == category).toList(),
        );
      }
      return ref.watch(emailCacheProvider).watchByCategory(category);
    });

enum ClassificationStatus { idle, fetching, classifying, done, error }

final classificationStatusProvider =
    NotifierProvider<ClassificationStatusNotifier, ClassificationStatus>(
      ClassificationStatusNotifier.new,
    );

class ClassificationStatusNotifier extends Notifier<ClassificationStatus> {
  @override
  ClassificationStatus build() => ClassificationStatus.idle;

  void set(ClassificationStatus value) => state = value;
}

final selectedEmailProvider = FutureProvider.family<EmailModel?, String>((
  ref,
  emailId,
) async {
  final demo = demoEmails.where((email) => email.id == emailId).firstOrNull;
  if (FirebaseAuth.instance.currentUser == null) return demo;
  return await ref.watch(emailCacheProvider).readEmail(emailId) ?? demo;
});

typedef SummaryRequest = ({String emailId, String body});

final summaryProvider = FutureProvider.autoDispose
    .family<String, SummaryRequest>((ref, request) {
      if (FirebaseAuth.instance.currentUser == null) {
        return Future.value(
          '- It is demo email content for previewing Cmail.\n'
          '- Configure Firebase and Gmail OAuth to fetch real messages.\n'
          '- Add an LLM key in Settings to generate live summaries.',
        );
      }
      return ref
          .watch(llmRepositoryProvider)
          .summarizeEmail(request.emailId, request.body);
    });

final emailActionServiceProvider = Provider((ref) {
  return EmailActionService(
    gmailRepository: ref.watch(gmailRepositoryProvider),
    emailCache: ref.watch(emailCacheProvider),
  );
});

class EmailActionService {
  EmailActionService({
    required this.gmailRepository,
    required this.emailCache,
  });

  final GmailRepository gmailRepository;
  final EmailCache emailCache;

  Future<void> trashEmail(String emailId) async {
    await emailCache.updateEmailState(emailId, isTrashed: true);
    try {
      if (!emailId.startsWith('demo-')) {
        await gmailRepository.trashEmail(emailId);
      }
    } catch (e) {
      await emailCache.updateEmailState(emailId, isTrashed: false);
      rethrow;
    }
  }

  Future<void> toggleReadState(String emailId, bool currentlyRead) async {
    final newState = !currentlyRead;
    await emailCache.updateEmailState(emailId, isRead: newState);
    try {
      if (!emailId.startsWith('demo-')) {
        if (newState) {
          await gmailRepository.markEmailAsRead(emailId);
        } else {
          await gmailRepository.markEmailAsUnread(emailId);
        }
      }
    } catch (e) {
      await emailCache.updateEmailState(emailId, isRead: currentlyRead);
      rethrow;
    }
  }

  Future<void> markAsRead(String emailId) async {
    await emailCache.updateEmailState(emailId, isRead: true);
    try {
      if (!emailId.startsWith('demo-')) {
        await gmailRepository.markEmailAsRead(emailId);
      }
    } catch (e) {
      rethrow;
    }
  }
}

final folderEmailsProvider = FutureProvider.family<List<EmailModel>, String>((ref, folder) async {
  final authState = ref.watch(authStateProvider);
  if (!authState.hasValue || authState.value == null) {
    // For demo mode, return an empty list or filter demo emails
    if (folder == 'sent') return [];
    if (folder == 'trash') return demoEmails.where((e) => e.isTrashed).toList();
    return [];
  }
  final query = 'in:$folder';
  return ref.watch(gmailRepositoryProvider).fetchEmailMetadata(customQuery: query);
});

final searchEmailsProvider = FutureProvider.family<List<EmailModel>, String>((ref, query) async {
  if (query.trim().isEmpty) return const [];
  
  final authState = ref.watch(authStateProvider);
  if (!authState.hasValue || authState.value == null) {
    // Demo search
    return demoEmails
        .where((e) =>
            e.subject.toLowerCase().contains(query.toLowerCase()) ||
            e.snippet.toLowerCase().contains(query.toLowerCase()) ||
            e.fromName.toLowerCase().contains(query.toLowerCase()))
        .toList();
  }

  return ref.watch(gmailRepositoryProvider).fetchEmailMetadata(customQuery: query);
});
