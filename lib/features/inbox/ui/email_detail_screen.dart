import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/constants.dart';
import '../../../shared/providers.dart';
import '../data/demo_email_data.dart';
import 'summary_bottom_sheet.dart';
import 'widgets/category_chip.dart';
import 'widgets/email_list_tile.dart';

class EmailDetailScreen extends ConsumerStatefulWidget {
  const EmailDetailScreen({required this.emailId, this.categoryId, super.key});

  final String emailId;
  final String? categoryId;

  @override
  ConsumerState<EmailDetailScreen> createState() => _EmailDetailScreenState();
}

class _EmailDetailScreenState extends ConsumerState<EmailDetailScreen> {
  String? _body;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _loadBody();
    _markAsRead();
  }

  Future<void> _markAsRead() async {
    await Future.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;
    try {
      ref.read(emailActionServiceProvider).markAsRead(widget.emailId);
    } catch (_) {}
  }

  Future<void> _loadBody() async {
    try {
      final isDemo = widget.emailId.startsWith('demo-');
      final body = isDemo
          ? demoBodyFor(widget.emailId)
          : await ref
                .read(gmailRepositoryProvider)
                .fetchEmailBody(widget.emailId);
      if (mounted) setState(() => _body = body);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(selectedEmailProvider(widget.emailId));
    final category = CategoryType.fromId(widget.categoryId);
    final hasReadableBody = _body != null && _hasReadableBody(_body!);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Email'),
        actions: [
          IconButton(
            tooltip: 'Trash',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              try {
                await ref.read(emailActionServiceProvider).trashEmail(widget.emailId);
                if (mounted) context.pop();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Could not trash: $e')),
                  );
                }
              }
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: email.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('$error')),
        data: (message) {
          if (message == null) {
            return const Center(child: Text('Email not found.'));
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        message.subject,
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w900,
                              height: 1.2,
                              letterSpacing: -1,
                              color: const Color(0xFF111827),
                            ),
                      ),
                      const SizedBox(height: 32),
                      Row(
                        children: [
                          SenderAvatar(
                            name: message.fromName,
                            email: message.fromEmail,
                            category: category,
                            size: 44,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  message.fromName.isNotEmpty ? message.fromName : message.fromEmail,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF1F2937),
                                      ),
                                ),
                                if (message.fromName.isNotEmpty)
                                  Text(
                                    message.fromEmail,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: const Color(0xFF6B7280),
                                        ),
                                  ),
                              ],
                            ),
                          ),
                          CategoryChip(category: category),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const Divider(),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (_error != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('Could not load body: $_error'),
                    ),
                  )
                else if (_body == null)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: Card(child: _buildBodyContent(context, _body!)),
                  ),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: FilledButton.icon(
          onPressed: hasReadableBody
              ? () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => SummaryBottomSheet(
                      emailId: widget.emailId,
                      body: _body!,
                    ),
                  );
                }
              : null,
          icon: const Icon(Icons.auto_awesome_rounded),
          label: const Text('Summarize'),
        ),
      ),
    );
  }

  bool _hasReadableBody(String body) {
    final text = body
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .trim();
    return text.isNotEmpty && text != 'No content.';
  }

  Widget _buildBodyContent(BuildContext context, String body) {
    if (!_hasReadableBody(body)) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('No readable message body was found for this email.'),
      );
    }

    if (looksLikeHtmlEmail(body)) {
      return SizedBox(
        height: _webViewBodyHeight(context),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: EmailHtmlView(html: body),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(24),
      child: SelectableText(
        body,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              height: 1.7,
              color: const Color(0xFF374151),
              fontSize: 16,
            ),
      ),
    );
  }

  double _webViewBodyHeight(BuildContext context) {
    final viewportHeight = MediaQuery.sizeOf(context).height;
    return (viewportHeight - 330).clamp(420.0, 680.0);
  }
}

class EmailHtmlView extends StatefulWidget {
  const EmailHtmlView({required this.html, super.key});

  final String html;

  @override
  State<EmailHtmlView> createState() => _EmailHtmlViewState();
}

class _EmailHtmlViewState extends State<EmailHtmlView> {
  late final WebViewController _controller;
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.disabled)
      ..setBackgroundColor(Colors.white)
      ..enableZoom(true)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true && mounted) {
              setState(() {
                _isLoading = false;
                _loadError = error.description;
              });
            }
          },
          onNavigationRequest: (request) {
            if (!request.isMainFrame) return NavigationDecision.navigate;
            if (request.url.startsWith('about:') ||
                request.url.startsWith('data:text/html')) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
        ),
      );
    _loadHtml(widget.html);
  }

  @override
  void didUpdateWidget(covariant EmailHtmlView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.html != widget.html) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
      _loadHtml(widget.html);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadError != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Could not render HTML body: $_loadError'),
      );
    }

    return Stack(
      children: [
        WebViewWidget(
          controller: _controller,
          gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
            Factory<VerticalDragGestureRecognizer>(
              () => VerticalDragGestureRecognizer(),
            ),
            Factory<HorizontalDragGestureRecognizer>(
              () => HorizontalDragGestureRecognizer(),
            ),
          },
        ),
        if (_isLoading)
          const Center(
            child: SizedBox.square(
              dimension: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ),
      ],
    );
  }

  Future<void> _loadHtml(String html) {
    return _controller.loadHtmlString(
      emailWebViewDocument(html),
      baseUrl: 'https://mail.google.com/',
    );
  }
}

bool looksLikeHtmlEmail(String body) {
  return RegExp(
    r'<\s*(?:!doctype|html|head|body|table|tbody|tr|td|div|span|p|br|img|style)\b',
    caseSensitive: false,
  ).hasMatch(body);
}

String emailWebViewDocument(String html) {
  final body = html.trim();
  final headContent = '''
<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=3.0">
<style>
  html, body {
    margin: 0 !important;
    padding: 0 !important;
    width: 100% !important;
    min-width: 0 !important;
    overflow-x: hidden !important;
    background: #ffffff !important;
    -webkit-text-size-adjust: 100%;
  }
  body {
    color: #202124;
    font-family: Arial, Helvetica, sans-serif;
    font-size: 15px;
    line-height: 1.45;
  }
  img {
    max-width: 100% !important;
    height: auto !important;
  }
  table {
    max-width: 100% !important;
    border-collapse: collapse;
  }
  body > table,
  table[width] {
    width: 100% !important;
  }
  * {
    box-sizing: border-box !important;
  }
  td, div, p, span, a {
    max-width: 100% !important;
    overflow-wrap: anywhere !important;
    word-break: break-word !important;
  }
  pre {
    white-space: pre-wrap !important;
    overflow-wrap: anywhere !important;
  }
</style>
''';

  if (!looksLikeHtmlEmail(body)) {
    return '''
<!doctype html>
<html>
  <head>$headContent</head>
  <body>${const HtmlEscape().convert(body).replaceAll('\n', '<br>')}</body>
</html>
''';
  }

  if (RegExp(r'<\s*head\b', caseSensitive: false).hasMatch(body)) {
    return body.replaceFirstMapped(
      RegExp(r'<\s*head\b[^>]*>', caseSensitive: false),
      (match) => '${match.group(0)!}$headContent',
    );
  }

  if (RegExp(r'<\s*html\b', caseSensitive: false).hasMatch(body)) {
    return body.replaceFirstMapped(
      RegExp(r'<\s*html\b[^>]*>', caseSensitive: false),
      (match) => '${match.group(0)!}<head>$headContent</head>',
    );
  }

  return '''
<!doctype html>
<html>
  <head>$headContent</head>
  <body>$body</body>
</html>
''';
}
