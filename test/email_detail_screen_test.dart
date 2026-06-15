import 'package:cmail/features/inbox/ui/email_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('emailWebViewDocument wraps html emails with mobile viewport CSS', () {
    final html = '''
<table width="600" style="min-width:600px; width:600px; table-layout:fixed;">
  <style>@media only screen { table { width: 600px; } }</style>
  <tr>
    <td width="24" style="white-space:nowrap;">Hello</td>
  </tr>
</table>
''';

    final result = emailWebViewDocument(html);

    expect(result, contains('<meta name="viewport"'));
    expect(result, contains('max-width: 100% !important'));
    expect(result, contains('overflow-x: hidden !important'));
    expect(result, contains('@media only screen'));
    expect(result, contains('table-layout:fixed'));
    expect(result, contains('width="24"'));
  });

  test('looksLikeHtmlEmail distinguishes html from plain text', () {
    expect(looksLikeHtmlEmail('<div>Hello</div>'), isTrue);
    expect(looksLikeHtmlEmail('Hello from Gmail'), isFalse);
  });
}
