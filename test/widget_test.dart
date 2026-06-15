import 'package:cmail/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  testWidgets('renders login screen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: CmailApp()));

    expect(find.text('Cmail'), findsOneWidget);
    expect(find.text('Preview demo inbox'), findsOneWidget);
  });
}
