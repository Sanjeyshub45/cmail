# ✉ Cmail — Smart Gmail Categorization App

### Hackathon Implementation Guide v1.0

> **Stack:** Flutter · Firebase Auth · Firestore · Gmail API · Claude/GPT-4o-mini · Google OAuth

---

## Table of Contents

- [✉ Cmail — Smart Gmail Categorization App](#-cmail--smart-gmail-categorization-app)
    - [Hackathon Implementation Guide v1.0](#hackathon-implementation-guide-v10)
  - [Table of Contents](#table-of-contents)
  - [1. Project Overview](#1-project-overview)
    - [1.1 Core Features](#11-core-features)
    - [1.2 The 6 Email Categories](#12-the-6-email-categories)
  - [2. System Architecture](#2-system-architecture)
    - [Data \& Control Flow](#data--control-flow)
  - [3. Cost-Optimization Strategy](#3-cost-optimization-strategy)
    - [The 3-Tier Architecture](#the-3-tier-architecture)
    - [Batch Classification Prompt](#batch-classification-prompt)
    - [Cache-First Classification Logic](#cache-first-classification-logic)
  - [4. Firestore Schema](#4-firestore-schema)
    - [Collections Structure](#collections-structure)
    - [Example Firestore Document](#example-firestore-document)
    - [Firestore Security Rules](#firestore-security-rules)
  - [5. Flutter Project Structure](#5-flutter-project-structure)
  - [6. pubspec.yaml Dependencies](#6-pubspecyaml-dependencies)
  - [7. Firebase Setup](#7-firebase-setup)
    - [Step-by-Step](#step-by-step)
    - [main.dart Initialization](#maindart-initialization)
  - [8. Google OAuth \& Gmail Scope](#8-google-oauth--gmail-scope)
  - [9. Gmail Repository](#9-gmail-repository)
    - [9.1 Fetch Email Metadata (Efficient — No Full Bodies)](#91-fetch-email-metadata-efficient--no-full-bodies)
    - [9.2 EmailModel](#92-emailmodel)
  - [10. LLM Repository — Classify \& Summarize](#10-llm-repository--classify--summarize)
  - [11. State Management — Riverpod](#11-state-management--riverpod)
  - [12. UI / UX Specification](#12-ui--ux-specification)
    - [12.1 Screen Map](#121-screen-map)
    - [12.2 HomeScreen — Tab Layout](#122-homescreen--tab-layout)
    - [12.3 Shimmer Loading (Skeleton Tiles)](#123-shimmer-loading-skeleton-tiles)
    - [12.4 Email Detail Screen](#124-email-detail-screen)
    - [12.5 Summary Bottom Sheet](#125-summary-bottom-sheet)
    - [12.6 Color System \& Theme](#126-color-system--theme)
    - [12.7 Loading State Rules](#127-loading-state-rules)
  - [13. Settings Screen](#13-settings-screen)
  - [14. Build \& Demo Checklist](#14-build--demo-checklist)
    - [Pre-Demo Setup](#pre-demo-setup)
    - [Common Issues \& Fixes](#common-issues--fixes)
  - [15. Hackathon Timeline](#15-hackathon-timeline)
  - [16. Judging Differentiators](#16-judging-differentiators)

---

## 1. Project Overview

MailMind is a Flutter mobile app that connects to a user's Gmail account, classifies emails using an LLM, and provides on-demand summarization — all running on Firebase's **free Spark plan** (no Cloud Functions required). All LLM calls are made directly from the Flutter client.

| Field           | Value                                                        |
| --------------- | ------------------------------------------------------------ |
| App Name        | MailMind                                                     |
| Platform        | Flutter (iOS + Android)                                      |
| Auth            | Firebase Auth + Google OAuth 2.0                             |
| Email Source    | Gmail REST API (`googleapis` Dart package)                   |
| Storage         | Firebase Firestore                                           |
| LLM             | Anthropic Claude API or OpenAI GPT-4o-mini (user-selectable) |
| Cost Strategy   | Batch subject-only classification; full body only on demand  |
| Cloud Functions | ❌ None — all logic is client-side                           |

### 1.1 Core Features

- Gmail OAuth sign-in — secure, scoped, token-refreshed
- AI-powered email categorization into **6 smart categories**
- Per-email detail view: sender name, email address, subject, full body
- On-demand AI summarization (single tap, cached after first use)
- User-supplied LLM API key via Settings (overrides app default)
- Batch classify using subject + snippet only — never waste tokens on full bodies
- Skeleton loaders, shimmer effects, pull-to-refresh, empty states
- Offline-friendly: Firestore caching for previously classified emails

### 1.2 The 6 Email Categories

| Category               | Color  | Detection Signals                                              |
| ---------------------- | ------ | -------------------------------------------------------------- |
| 🔴 Very Important      | Red    | urgent, action required, deadline, account suspended, verify   |
| 🟠 Promotional         | Orange | unsubscribe link, promo code, discount, % off, marketing       |
| 🟣 Company Recruitment | Purple | job offer, interview, application, hiring, recruiter, LinkedIn |
| 🟢 From Real Persons   | Green  | personal tone, direct reply, casual language, known contact    |
| 🟡 Wishes / Events     | Yellow | happy birthday, congratulations, invitation, RSVP, event       |
| 🔵 Invoices & Billing  | Blue   | invoice, receipt, payment, subscription, billing, statement    |

---

## 2. System Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                        Flutter App                           │
│                                                              │
│  ┌────────────┐    ┌─────────────┐    ┌──────────────────┐  │
│  │ Auth Layer │    │ Gmail Repo  │    │   LLM Repo       │  │
│  │            │    │             │    │                  │  │
│  │ Firebase   │    │ Gmail REST  │    │ Claude API  or   │  │
│  │ Auth +     │───▶│ API via     │───▶│ OpenAI API       │  │
│  │ Google     │    │ googleapis  │    │ (client-side)    │  │
│  │ Sign-In    │    │             │    │                  │  │
│  └─────┬──────┘    └──────┬──────┘    └────────┬─────────┘  │
│        │                  │                    │             │
│        ▼                  ▼                    ▼             │
│  ┌──────────────────────────────────────────────────────┐   │
│  │               Firestore Cache Layer                   │   │
│  │  users/{uid}/emails/{id}  →  category + summaryCache  │   │
│  └──────────────────────────────────────────────────────┘   │
│                                                              │
│  ┌──────────────────────────────────────────────────────┐   │
│  │                   UI Layer (Riverpod)                  │   │
│  │   HomeScreen (6 tabs) → EmailDetail → SummarySheet    │   │
│  └──────────────────────────────────────────────────────┘   │
└──────────────────────────────────────────────────────────────┘
```

### Data & Control Flow

```
① User signs in
   └─▶ Firebase Auth issues Google OAuth token (gmail.readonly scope)

② App fetches email metadata (id, subject, snippet, from) via Gmail API
   └─▶ NO full bodies loaded yet — only lightweight metadata

③ Client sends ONLY subjects + snippets to LLM in a single batched prompt
   └─▶ Receives JSON: [{id, category}, ...]

④ Categories written to Firestore (emailId → category, timestamp)
   └─▶ UI updates reactively via Firestore .snapshots()

⑤ User taps a category tab → filtered list from Firestore shown instantly

⑥ User taps an email → full body fetched from Gmail API on demand
   └─▶ Displayed in detail screen (HTML rendered)

⑦ User taps "Summarize" → full body sent to LLM → summary cached in Firestore
   └─▶ Next time: served from cache, no LLM call needed
```

---

## 3. Cost-Optimization Strategy

> **Critical Design Decision:** Sending full email bodies to an LLM for ALL emails would burn through API tokens fast. MailMind uses a 3-tier lazy loading approach.

### The 3-Tier Architecture

| Tier                   | What is Sent to LLM                                 | When Triggered     | Token Cost       |
| ---------------------- | --------------------------------------------------- | ------------------ | ---------------- |
| **Tier 1 — Classify**  | Subject + 100-char snippet (batch 20 emails/prompt) | On app open / sync | ~50 tokens/email |
| **Tier 2 — Open**      | Nothing — body displayed directly                   | On email tap       | ₹0               |
| **Tier 3 — Summarize** | Full body, this one email only                      | On "Summarize" tap | ~500 tokens/call |

### Batch Classification Prompt

```
Classify these emails into ONE of:
very_important | promotional | recruitment | real_person | wishes_events | invoices_billing

Rules:
- very_important: urgent action, deadlines, account issues, legal
- promotional: marketing, discounts, newsletters, no-reply senders
- recruitment: job offers, interviews, hiring, LinkedIn, recruiters
- real_person: direct human reply, personal tone, known contact
- wishes_events: birthday, congrats, invitations, RSVP, calendar events
- invoices_billing: invoices, receipts, payment confirmations, subscriptions

Return ONLY a JSON array with no extra text:
[{"id":"...","category":"..."}]

Emails:
[
  {"id":"abc123","subject":"Your AWS bill is ready","snippet":"Invoice for October: $42.30..."},
  {"id":"xyz456","subject":"Happy Birthday!","snippet":"Wishing you a wonderful day..."}
]
```

### Cache-First Classification Logic

```dart
Future<Map<String, String>> classifyEmails(List<EmailModel> emails) async {
  // 1. Check which emails are already classified in Firestore
  final uncached = <EmailModel>[];
  for (final email in emails) {
    final doc = await _userEmailsRef.doc(email.id).get();
    if (!doc.exists || doc.data()?['category'] == null) {
      uncached.add(email);
    }
  }

  if (uncached.isEmpty) return {};  // All cached, no LLM call needed

  // 2. Build minimal prompt — subjects + snippets ONLY (not full bodies)
  final emailData = uncached.map((e) => {
    'id': e.id,
    'subject': e.subject,
    'snippet': e.snippet.length > 120 ? e.snippet.substring(0, 120) : e.snippet,
  }).toList();

  // 3. Call LLM
  final prompt = _buildClassificationPrompt(emailData);
  final result = await _callLLM(prompt, maxTokens: 400);

  // 4. Parse and batch-write to Firestore
  final parsed = jsonDecode(result) as List;
  final writeBatch = _firestore.batch();
  for (final item in parsed) {
    final ref = _userEmailsRef.doc(item['id'] as String);
    writeBatch.set(ref, {
      'category': item['category'],
      'classifiedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
  await writeBatch.commit();

  return {for (var e in parsed) e['id'] as String: e['category'] as String};
}
```

---

## 4. Firestore Schema

### Collections Structure

```
users/
  {uid}/
    ├── profile             (document)
    │     name, email, photoUrl, createdAt
    │
    ├── settings            (document)
    │     userApiKey        (null if using app default)
    │     llmProvider       "claude" | "openai"
    │     syncFrequency     "manual" | "on_open" | "hourly"
    │
    └── emails/
          {emailId}/        (document per email)
                emailId
                category    "very_important" | "promotional" | ...
                subject
                snippet     (first 150 chars)
                fromName
                fromEmail
                timestamp   (email received time)
                classifiedAt
                summaryCache  (null until user taps Summarize)
```

### Example Firestore Document

```json
{
  "emailId": "18d3f4a2bc1...",
  "category": "invoices_billing",
  "subject": "Your October invoice from Stripe",
  "snippet": "Dear customer, your invoice for $49.00 is now available...",
  "fromName": "Stripe",
  "fromEmail": "receipts@stripe.com",
  "timestamp": "2024-10-15T09:23:00Z",
  "classifiedAt": "2024-10-15T10:00:00Z",
  "summaryCache": null
}
```

### Firestore Security Rules

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Users can only access their own data
    match /users/{userId}/{document=**} {
      allow read, write: if request.auth != null
                        && request.auth.uid == userId;
    }
  }
}
```

---

## 5. Flutter Project Structure

```
lib/
├── main.dart
├── app.dart                            # MaterialApp, theme, GoRouter
│
├── core/
│   ├── constants.dart                  # Category enums, color map, API endpoints
│   ├── theme.dart                      # AppTheme — light/dark, typography, colors
│   └── router.dart                     # GoRouter with auth redirect guard
│
├── features/
│   │
│   ├── auth/
│   │   ├── data/
│   │   │   └── auth_repository.dart    # signIn, signOut, getToken, refreshToken
│   │   └── ui/
│   │       └── login_screen.dart       # Google Sign-In button + animated BG
│   │
│   ├── inbox/
│   │   ├── data/
│   │   │   ├── gmail_repository.dart   # fetchMetadata, fetchBody, parseHeaders
│   │   │   ├── llm_repository.dart     # classifyBatch, summarize, _callLLM
│   │   │   └── email_cache.dart        # Firestore read/write/query
│   │   ├── domain/
│   │   │   ├── email_model.dart        # EmailModel, fromFirestore, fromGmailJson
│   │   │   └── category_model.dart     # CategoryType enum + display helpers
│   │   └── ui/
│   │       ├── home_screen.dart        # TabBar (6 categories) + sync button
│   │       ├── email_list_view.dart    # ListView.builder + shimmer loading
│   │       ├── email_detail_screen.dart # Sender card + HTML body + FAB
│   │       ├── summary_bottom_sheet.dart # Slides up with AI summary
│   │       └── widgets/
│   │           ├── email_list_tile.dart
│   │           ├── category_chip.dart
│   │           ├── shimmer_tile.dart
│   │           └── empty_state.dart
│   │
│   └── settings/
│       ├── data/
│       │   └── settings_repository.dart # SecureStorage + Firestore prefs
│       └── ui/
│           └── settings_screen.dart
│
└── shared/
    ├── providers.dart                   # All Riverpod providers
    └── widgets/
        ├── error_view.dart
        └── loading_overlay.dart
```

---

## 6. pubspec.yaml Dependencies

```yaml
name: mailmind
description: Smart Gmail categorization with AI

environment:
  sdk: ">=3.0.0 <4.0.0"

dependencies:
  flutter:
    sdk: flutter

  # Firebase
  firebase_core: ^3.0.0
  firebase_auth: ^5.0.0
  cloud_firestore: ^5.0.0

  # Google Auth & Gmail
  google_sign_in: ^6.2.0
  googleapis: ^13.0.0 # Gmail REST API client
  http: ^1.2.0 # LLM API calls

  # State Management & Navigation
  flutter_riverpod: ^2.5.0
  go_router: ^14.0.0

  # UI & UX
  shimmer: ^3.0.0 # Skeleton loading effect
  lottie: ^3.0.0 # Animated empty states
  flutter_html: ^3.0.0 # Render HTML email bodies
  cached_network_image: ^3.3.0 # Profile photo caching

  # Storage & Security
  flutter_secure_storage: ^9.0.0 # Encrypted API key storage

  # Utilities
  intl: ^0.19.0 # Date formatting

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^4.0.0
```

---

## 7. Firebase Setup

### Step-by-Step

1. Go to [console.firebase.google.com](https://console.firebase.google.com) → Create project
2. **Authentication** → Sign-in method → Enable **Google**
3. **Firestore** → Create database → Start in **production mode** → apply rules from Section 4
4. **Android**: Download `google-services.json` → place in `android/app/`
5. **iOS**: Download `GoogleService-Info.plist` → add to `ios/Runner/` via Xcode
6. Add **SHA-1** and **SHA-256** fingerprints for Android (required for Google Sign-In)

```bash
# Get debug SHA-1 for Android
cd android && ./gradlew signingReport
```

### main.dart Initialization

```dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(
    const ProviderScope(child: App()),
  );
}
```

---

## 8. Google OAuth & Gmail Scope

```dart
// auth_repository.dart
class AuthRepository {
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: [
      'email',
      'profile',
      'https://www.googleapis.com/auth/gmail.readonly',
    ],
  );

  Future<UserCredential?> signInWithGoogle() async {
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null;

    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    return FirebaseAuth.instance.signInWithCredential(credential);
  }

  // Get fresh OAuth token for Gmail API calls
  Future<Map<String, String>> getGmailAuthHeaders() async {
    final googleUser = await _googleSignIn.signInSilently();
    final auth = await googleUser!.authentication;
    return {'Authorization': 'Bearer ${auth.accessToken}'};
  }

  Future<void> signOut() async {
    await Future.wait([
      FirebaseAuth.instance.signOut(),
      _googleSignIn.signOut(),
    ]);
  }
}
```

> **⚠️ Hackathon Note:** For demo purposes, add tester emails in Google Cloud Console → APIs & Services → OAuth consent screen → **Test users**. This bypasses the verification requirement for up to 100 users.

---

## 9. Gmail Repository

### 9.1 Fetch Email Metadata (Efficient — No Full Bodies)

```dart
// gmail_repository.dart
class GmailRepository {
  static const _baseUrl = 'https://gmail.googleapis.com/gmail/v1/users/me';

  final AuthRepository _authRepo;

  GmailRepository(this._authRepo);

  Future<List<EmailModel>> fetchEmailMetadata({int maxResults = 50}) async {
    final headers = await _authRepo.getGmailAuthHeaders();

    // Step 1: Get message IDs only
    final listRes = await http.get(
      Uri.parse('$_baseUrl/messages?maxResults=$maxResults&fields=messages(id)'),
      headers: headers,
    );
    _checkResponse(listRes);

    final ids = (jsonDecode(listRes.body)['messages'] as List? ?? [])
        .map((m) => m['id'] as String)
        .toList();

    // Step 2: Batch fetch metadata — subject, from, snippet (NOT full body)
    final futures = ids.map((id) => http.get(
      Uri.parse(
        '$_baseUrl/messages/$id'
        '?format=metadata'
        '&metadataHeaders=From,Subject'
        '&fields=id,snippet,internalDate,payload(headers)'
      ),
      headers: headers,
    ));

    final results = await Future.wait(futures);

    return results
        .where((r) => r.statusCode == 200)
        .map((r) => EmailModel.fromGmailMetadata(jsonDecode(r.body)))
        .toList();
  }

  // Only called when user taps an email to open it
  Future<String> fetchEmailBody(String emailId) async {
    final headers = await _authRepo.getGmailAuthHeaders();
    final res = await http.get(
      Uri.parse('$_baseUrl/messages/$emailId?format=full'),
      headers: headers,
    );
    _checkResponse(res);
    return _decodeBody(jsonDecode(res.body));
  }

  String _decodeBody(Map<String, dynamic> message) {
    // Walk the MIME tree to find text/html or text/plain part
    String? body = _extractBody(message['payload'], 'text/html') ??
                   _extractBody(message['payload'], 'text/plain');
    if (body == null) return 'No content';

    // Gmail uses base64url encoding
    final bytes = base64Url.decode(base64Url.normalize(body));
    return utf8.decode(bytes);
  }

  String? _extractBody(Map<String, dynamic>? payload, String mimeType) {
    if (payload == null) return null;
    if (payload['mimeType'] == mimeType) {
      return payload['body']?['data'] as String?;
    }
    for (final part in (payload['parts'] as List? ?? [])) {
      final result = _extractBody(part as Map<String, dynamic>, mimeType);
      if (result != null) return result;
    }
    return null;
  }

  void _checkResponse(http.Response res) {
    if (res.statusCode != 200) {
      throw Exception('Gmail API error ${res.statusCode}: ${res.body}');
    }
  }
}
```

### 9.2 EmailModel

```dart
// email_model.dart
class EmailModel {
  final String id;
  final String subject;
  final String snippet;
  final String fromName;
  final String fromEmail;
  final DateTime timestamp;
  String? category;
  String? summaryCache;

  EmailModel({
    required this.id,
    required this.subject,
    required this.snippet,
    required this.fromName,
    required this.fromEmail,
    required this.timestamp,
    this.category,
    this.summaryCache,
  });

  factory EmailModel.fromGmailMetadata(Map<String, dynamic> json) {
    final headers = (json['payload']['headers'] as List)
        .cast<Map<String, dynamic>>();

    String headerVal(String name) => headers
        .firstWhere((h) => (h['name'] as String).toLowerCase() == name.toLowerCase(),
                    orElse: () => {'value': ''})['value'] as String;

    final fromRaw = headerVal('From');
    final fromParts = _parseFrom(fromRaw);

    return EmailModel(
      id: json['id'] as String,
      subject: headerVal('Subject').isEmpty ? '(no subject)' : headerVal('Subject'),
      snippet: (json['snippet'] as String? ?? ''),
      fromName: fromParts.$1,
      fromEmail: fromParts.$2,
      timestamp: DateTime.fromMillisecondsSinceEpoch(
          int.parse(json['internalDate'] as String)),
    );
  }

  factory EmailModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return EmailModel(
      id: d['emailId'] as String,
      subject: d['subject'] as String? ?? '',
      snippet: d['snippet'] as String? ?? '',
      fromName: d['fromName'] as String? ?? '',
      fromEmail: d['fromEmail'] as String? ?? '',
      timestamp: (d['timestamp'] as Timestamp).toDate(),
      category: d['category'] as String?,
      summaryCache: d['summaryCache'] as String?,
    );
  }

  static (String, String) _parseFrom(String raw) {
    // Parse "Display Name <email@domain.com>" or "email@domain.com"
    final match = RegExp(r'^(.*?)\s*<(.+?)>$').firstMatch(raw);
    if (match != null) {
      return (match.group(1)!.trim().replaceAll('"', ''), match.group(2)!);
    }
    return ('', raw.trim());
  }
}
```

---

## 10. LLM Repository — Classify & Summarize

````dart
// llm_repository.dart
class LlmRepository {
  static const String _claudeUrl = 'https://api.anthropic.com/v1/messages';
  static const String _openAiUrl = 'https://api.openai.com/v1/chat/completions';

  final FirebaseFirestore _firestore;
  final FlutterSecureStorage _secureStorage;
  final String _defaultApiKey;        // Your hackathon API key
  final String _defaultProvider;      // 'claude' or 'openai'

  LlmRepository({
    required FirebaseFirestore firestore,
    required FlutterSecureStorage secureStorage,
    required String defaultApiKey,
    required String defaultProvider,
  })  : _firestore = firestore,
        _secureStorage = secureStorage,
        _defaultApiKey = defaultApiKey,
        _defaultProvider = defaultProvider;

  CollectionReference get _emailsRef =>
      _firestore.collection('users/${FirebaseAuth.instance.currentUser!.uid}/emails');

  // ─── CLASSIFICATION ────────────────────────────────────────────────────

  Future<void> classifyEmails(List<EmailModel> emails) async {
    // Filter out already-classified emails (cache-first)
    final uncached = <EmailModel>[];
    for (final email in emails) {
      final doc = await _emailsRef.doc(email.id).get();
      if (!doc.exists || (doc.data() as Map?)?.containsKey('category') != true) {
        uncached.add(email);
      }
    }
    if (uncached.isEmpty) return;

    // Process in batches of 20 to stay within token limits
    final batches = <List<EmailModel>>[];
    for (var i = 0; i < uncached.length; i += 20) {
      batches.add(uncached.sublist(i, i + 20 > uncached.length ? uncached.length : i + 20));
    }

    for (final batch in batches) {
      await _classifyBatch(batch);
    }
  }

  Future<void> _classifyBatch(List<EmailModel> emails) async {
    final emailData = emails.map((e) => {
      'id': e.id,
      'subject': e.subject,
      'snippet': e.snippet.length > 120 ? e.snippet.substring(0, 120) : e.snippet,
    }).toList();

    const prompt = '''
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

    final fullPrompt = '$prompt\nEmails:\n${jsonEncode(emailData)}';

    try {
      final result = await _callLLM(fullPrompt, maxTokens: 500);
      // Strip any accidental markdown fences
      final clean = result.replaceAll(RegExp(r'```json?|```'), '').trim();
      final parsed = jsonDecode(clean) as List;

      final writeBatch = _firestore.batch();
      for (final item in parsed) {
        final emailId = item['id'] as String;
        final email = emails.firstWhere((e) => e.id == emailId, orElse: () => emails.first);
        writeBatch.set(
          _emailsRef.doc(emailId),
          {
            'emailId': emailId,
            'category': item['category'],
            'subject': email.subject,
            'snippet': email.snippet,
            'fromName': email.fromName,
            'fromEmail': email.fromEmail,
            'timestamp': Timestamp.fromDate(email.timestamp),
            'classifiedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }
      await writeBatch.commit();
    } catch (e) {
      // On failure, classify as uncategorized — never crash the app
      debugPrint('Classification error: $e');
    }
  }

  // ─── SUMMARIZATION ─────────────────────────────────────────────────────

  Future<String> summarizeEmail(String emailId, String body) async {
    // Check Firestore cache first
    final doc = await _emailsRef.doc(emailId).get();
    final cached = (doc.data() as Map?)?['summaryCache'] as String?;
    if (cached != null && cached.isNotEmpty) return cached;

    // Truncate very long emails to save tokens (first 3000 chars)
    final truncated = body.length > 3000 ? '${body.substring(0, 3000)}...' : body;

    const prompt = '''Summarize this email in exactly 3 concise bullet points.
Each bullet should be one short sentence. Start each with "• ".
Focus on: what it's about, any action required, key details.

Email:
''';

    final summary = await _callLLM('$prompt$truncated', maxTokens: 200);

    // Cache in Firestore
    await _emailsRef.doc(emailId).update({'summaryCache': summary});
    return summary;
  }

  // ─── LLM DISPATCHER ────────────────────────────────────────────────────

  Future<String> _callLLM(String prompt, {int maxTokens = 400}) async {
    final userKey = await _secureStorage.read(key: 'user_api_key');
    final providerPref = await _secureStorage.read(key: 'llm_provider');
    final apiKey = (userKey != null && userKey.isNotEmpty) ? userKey : _defaultApiKey;
    final provider = providerPref ?? _defaultProvider;

    if (provider == 'claude') {
      return _callClaude(prompt, apiKey, maxTokens);
    } else {
      return _callOpenAI(prompt, apiKey, maxTokens);
    }
  }

  Future<String> _callClaude(String prompt, String apiKey, int maxTokens) async {
    final res = await http.post(
      Uri.parse(_claudeUrl),
      headers: {
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
        'content-type': 'application/json',
      },
      body: jsonEncode({
        'model': 'claude-haiku-3-5-20241022',   // Cheapest, fast, good for classification
        'max_tokens': maxTokens,
        'messages': [{'role': 'user', 'content': prompt}],
      }),
    );
    if (res.statusCode != 200) throw Exception('Claude API error: ${res.body}');
    return (jsonDecode(res.body)['content'][0]['text'] as String).trim();
  }

  Future<String> _callOpenAI(String prompt, String apiKey, int maxTokens) async {
    final res = await http.post(
      Uri.parse(_openAiUrl),
      headers: {
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'model': 'gpt-4o-mini',               // Cheapest OpenAI model
        'max_tokens': maxTokens,
        'messages': [{'role': 'user', 'content': prompt}],
      }),
    );
    if (res.statusCode != 200) throw Exception('OpenAI API error: ${res.body}');
    return (jsonDecode(res.body)['choices'][0]['message']['content'] as String).trim();
  }
}
````

---

## 11. State Management — Riverpod

```dart
// providers.dart

// ── Auth ─────────────────────────────────────────────────────────────────
final authStateProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

// ── Repositories ─────────────────────────────────────────────────────────
final authRepositoryProvider = Provider((ref) => AuthRepository());

final gmailRepositoryProvider = Provider((ref) {
  return GmailRepository(ref.read(authRepositoryProvider));
});

final llmRepositoryProvider = Provider((ref) {
  return LlmRepository(
    firestore: FirebaseFirestore.instance,
    secureStorage: const FlutterSecureStorage(),
    defaultApiKey: const String.fromEnvironment('LLM_API_KEY'),
    defaultProvider: 'claude',
  );
});

// ── Email list per category (real-time from Firestore) ───────────────────
final emailsByCategoryProvider =
    StreamProvider.family<List<EmailModel>, String>((ref, category) {
  final uid = FirebaseAuth.instance.currentUser!.uid;
  return FirebaseFirestore.instance
      .collection('users/$uid/emails')
      .where('category', isEqualTo: category)
      .orderBy('timestamp', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map(EmailModel.fromFirestore).toList());
});

// ── Classification status ─────────────────────────────────────────────────
enum ClassificationStatus { idle, fetching, classifying, done, error }

final classificationStatusProvider =
    StateProvider<ClassificationStatus>((ref) => ClassificationStatus.idle);

// ── Per-email summary ─────────────────────────────────────────────────────
final summaryProvider =
    FutureProvider.autoDispose.family<String, (String, String)>(
  (ref, args) {
    final (emailId, body) = args;
    return ref.read(llmRepositoryProvider).summarizeEmail(emailId, body);
  },
);

// ── Settings ─────────────────────────────────────────────────────────────
final settingsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final uid = FirebaseAuth.instance.currentUser!.uid;
  final doc = await FirebaseFirestore.instance
      .collection('users/$uid/settings')
      .doc('prefs')
      .get();
  return doc.data() ?? {};
});
```

---

## 12. UI / UX Specification

### 12.1 Screen Map

| Screen               | Route        | Description                                  |
| -------------------- | ------------ | -------------------------------------------- |
| `SplashScreen`       | `/`          | Logo animation → auth check → redirect       |
| `LoginScreen`        | `/login`     | Google Sign-In, tagline, gradient background |
| `HomeScreen`         | `/home`      | TabBar with 6 category tabs + sync FAB       |
| `EmailDetailScreen`  | `/email/:id` | Sender card + HTML body + Summarize FAB      |
| `SettingsScreen`     | `/settings`  | API key, provider, sync, sign-out            |
| `SummaryBottomSheet` | modal        | Slides up with AI bullets + loader           |

### 12.2 HomeScreen — Tab Layout

```dart
// home_screen.dart
class HomeScreen extends ConsumerStatefulWidget { ... }

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {

  static const categories = [
    ('very_important',  '🔴 Important',   Color(0xFFE53935)),
    ('promotional',     '🟠 Promo',        Color(0xFFFB8C00)),
    ('recruitment',     '🟣 Jobs',         Color(0xFF7B1FA2)),
    ('real_person',     '🟢 Personal',     Color(0xFF2E7D32)),
    ('wishes_events',   '🟡 Events',       Color(0xFFF9A825)),
    ('invoices_billing','🔵 Billing',      Color(0xFF0277BD)),
  ];

  late final TabController _tabController;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MailMind'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: categories.map((c) => Tab(text: c.$2)).toList(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            onPressed: _syncEmails,
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: categories.map((c) => EmailListView(category: c.$1)).toList(),
      ),
    );
  }

  Future<void> _syncEmails() async {
    ref.read(classificationStatusProvider.notifier).state =
        ClassificationStatus.fetching;

    final emails = await ref.read(gmailRepositoryProvider).fetchEmailMetadata();

    ref.read(classificationStatusProvider.notifier).state =
        ClassificationStatus.classifying;

    await ref.read(llmRepositoryProvider).classifyEmails(emails);

    ref.read(classificationStatusProvider.notifier).state =
        ClassificationStatus.done;
  }
}
```

### 12.3 Shimmer Loading (Skeleton Tiles)

```dart
// shimmer_tile.dart
class ShimmerEmailTile extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade300,
      highlightColor: Colors.grey.shade100,
      child: ListTile(
        leading: CircleAvatar(backgroundColor: Colors.white, radius: 24),
        title: Container(height: 14, color: Colors.white, margin: const EdgeInsets.only(right: 80)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            Container(height: 12, color: Colors.white),
            const SizedBox(height: 4),
            Container(height: 12, color: Colors.white, margin: const EdgeInsets.only(right: 40)),
          ],
        ),
      ),
    );
  }
}
```

### 12.4 Email Detail Screen

```dart
// email_detail_screen.dart
class EmailDetailScreen extends ConsumerStatefulWidget {
  final String emailId;
  const EmailDetailScreen({required this.emailId, super.key});
  ...
}

class _EmailDetailState extends ConsumerState<EmailDetailScreen> {
  String? _body;
  bool _loadingBody = true;

  @override
  void initState() {
    super.initState();
    _loadBody();
  }

  Future<void> _loadBody() async {
    // Fetch full body only now that user opened the email
    final body = await ref.read(gmailRepositoryProvider)
        .fetchEmailBody(widget.emailId);
    if (mounted) setState(() { _body = body; _loadingBody = false; });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Email')),
      body: _loadingBody
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Sender card
                  _SenderCard(emailId: widget.emailId),
                  const Divider(height: 32),
                  // HTML email body
                  Html(data: _body ?? ''),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showSummary,
        icon: const Icon(Icons.auto_awesome),
        label: const Text('Summarize'),
      ),
    );
  }

  void _showSummary() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => SummaryBottomSheet(
        emailId: widget.emailId,
        body: _body ?? '',
      ),
    );
  }
}
```

### 12.5 Summary Bottom Sheet

```dart
// summary_bottom_sheet.dart
class SummaryBottomSheet extends ConsumerWidget {
  final String emailId;
  final String body;

  const SummaryBottomSheet({required this.emailId, required this.body, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(summaryProvider((emailId, body)));

    return DraggableScrollableSheet(
      initialChildSize: 0.4,
      minChildSize: 0.3,
      maxChildSize: 0.8,
      expand: false,
      builder: (_, controller) => Padding(
        padding: const EdgeInsets.all(20),
        child: summaryAsync.when(
          loading: () => Column(
            children: [
              Lottie.asset('assets/ai_loading.json', height: 120),
              const Text('Summarizing...', style: TextStyle(fontSize: 16)),
            ],
          ),
          error: (e, _) => Center(
            child: Text('Could not summarize: $e'),
          ),
          data: (summary) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('AI Summary', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Text(summary, style: const TextStyle(fontSize: 15, height: 1.6)),
            ],
          ),
        ),
      ),
    );
  }
}
```

### 12.6 Color System & Theme

```dart
// theme.dart
class AppTheme {
  static const categoryColors = {
    'very_important':  Color(0xFFE53935),
    'promotional':     Color(0xFFFB8C00),
    'recruitment':     Color(0xFF7B1FA2),
    'real_person':     Color(0xFF2E7D32),
    'wishes_events':   Color(0xFFF9A825),
    'invoices_billing':Color(0xFF0277BD),
  };

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1565C0)),
    fontFamily: 'Inter',
    appBarTheme: const AppBarTheme(
      centerTitle: false,
      elevation: 0,
    ),
    cardTheme: CardTheme(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
```

### 12.7 Loading State Rules

| Situation                         | Component                                    |
| --------------------------------- | -------------------------------------------- |
| Email list loading on first open  | Shimmer skeleton tiles (5 placeholder tiles) |
| LLM classification in progress    | `LinearProgressIndicator` at top of screen   |
| Category has zero emails          | Lottie empty state animation + message       |
| Summarize tapped, waiting for LLM | Lottie AI animation in bottom sheet          |
| Email body loading after tap      | `CircularProgressIndicator` centered         |
| Pull-to-refresh triggered         | `RefreshIndicator` wrapping list             |

---

## 13. Settings Screen

```dart
// settings_screen.dart — key sections

// API Key Section
TextFormField(
  initialValue: _apiKey,
  obscureText: true,
  decoration: InputDecoration(
    labelText: 'Your LLM API Key (optional)',
    helperText: 'Leave blank to use the app\'s default key',
    suffixIcon: IconButton(
      icon: Icon(_showKey ? Icons.visibility_off : Icons.visibility),
      onPressed: () => setState(() => _showKey = !_showKey),
    ),
  ),
  onChanged: (val) => _pendingKey = val,
),

// LLM Provider Section
SegmentedButton<String>(
  segments: const [
    ButtonSegment(value: 'claude', label: Text('Claude')),
    ButtonSegment(value: 'openai', label: Text('GPT-4o-mini')),
  ],
  selected: {_provider},
  onSelectionChanged: (val) => setState(() => _provider = val.first),
),

// Save — writes to FlutterSecureStorage
ElevatedButton(
  onPressed: _saveSettings,
  child: const Text('Save Settings'),
),

// Sign Out
ListTile(
  leading: const Icon(Icons.logout, color: Colors.red),
  title: const Text('Sign Out', style: TextStyle(color: Colors.red)),
  onTap: () => ref.read(authRepositoryProvider).signOut(),
),
```

> **🔐 Security:** Store the API key with `flutter_secure_storage` — uses iOS Keychain and Android EncryptedSharedPreferences. Never write it to Firestore or plain SharedPreferences.

---

## 14. Build & Demo Checklist

### Pre-Demo Setup

- [ ] Add all demo emails as **test users** in Google Cloud Console → OAuth consent screen
- [ ] Enable **Gmail API** in Google Cloud Console → APIs & Services → Library
- [ ] Apply Firestore security rules from Section 4
- [ ] Store default LLM API key via `--dart-define=LLM_API_KEY=sk-...`
- [ ] Test `signInSilently()` cold start flow on a real device
- [ ] Test with 50+ emails to validate batch classification performance
- [ ] Verify shimmer shows before Firestore hydrates on cold launch
- [ ] Test HTML email rendering with an email that has rich formatting
- [ ] Test "Summarize" → verify summary cached → second tap serves from cache instantly

### Common Issues & Fixes

| Issue                         | Fix                                                            |
| ----------------------------- | -------------------------------------------------------------- |
| Sign-in fails on Android      | Verify SHA-1 fingerprint added in Firebase Console             |
| Gmail API 403 error           | Check OAuth scopes and test user list                          |
| LLM returns non-JSON          | Add `.trim()` + strip markdown fences before `jsonDecode`      |
| Classification wrong category | Improve the prompt definitions — be more specific              |
| Token expired mid-session     | Call `googleSignIn.signInSilently()` before each API call      |
| Slow first load               | Show partial results as categories come in, don't wait for all |

---

## 15. Hackathon Timeline

| Phase                      | Tasks                                                         | Time     |
| -------------------------- | ------------------------------------------------------------- | -------- |
| **Phase 1** — Foundation   | Firebase setup, Google Sign-In, Gmail OAuth, navigation shell | 3h       |
| **Phase 2** — Data Layer   | Gmail metadata fetch, Firestore schema, EmailModel, caching   | 3h       |
| **Phase 3** — LLM Pipeline | Batch classification, Firestore write, category tabs, shimmer | 4h       |
| **Phase 4** — Email Detail | Full body fetch, HTML render, Summarize flow, bottom sheet    | 3h       |
| **Phase 5** — Settings     | API key input, provider toggle, secure storage, sync controls | 2h       |
| **Phase 6** — Polish       | Empty states, transitions, pull-to-refresh, error handling    | 2h       |
| **Phase 7** — Demo Prep    | Test users, seed data, rehearse flow, record backup video     | 1h       |
| **Total**                  |                                                               | **~18h** |

---

## 16. Judging Differentiators

Most hackathon email apps use naive regex rules or brute-force all emails to an LLM. Here's what makes MailMind stand out to judges:

**Technical Depth**

- Tiered lazy-loading architecture — classify on snippet, body on demand, summarize on request
- Demonstrates production thinking: cost awareness, caching strategy, token budgeting
- Client-side LLM calls without Cloud Functions — runs entirely on Firebase free tier

**User Experience**

- No blank screens ever — shimmer skeletons, progress bars, Lottie animations everywhere
- Real-time updates via Firestore `.snapshots()` — categories appear as they're classified
- Summaries cached after first request — instant on repeat opens

**Business Awareness**

- Dual API key model (app default + user's own key) — shows commercial thinking
- Six meaningful categories vs a simple inbox/spam binary — real-world utility
- `gmail.readonly` scope only — security-conscious, passes OAuth review

---

_MailMind — Built for the Hackathon. Ready for Production._
