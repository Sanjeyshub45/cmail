import 'package:cmail/features/inbox/data/gmail_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('recentSyncWindowQuery starts at local today minus three days', () {
    final query = GmailRepository.recentSyncWindowQuery(
      DateTime(2026, 6, 1, 15, 45),
    );

    final expectedStart =
        DateTime(2026, 5, 28, 23, 59, 59).toUtc().millisecondsSinceEpoch ~/
        1000;

    expect(query, 'after:$expectedStart');
  });
}
