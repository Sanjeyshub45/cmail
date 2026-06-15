import '../domain/email_model.dart';

final demoEmails = <EmailModel>[
  EmailModel(
    id: 'demo-urgent-security',
    subject: 'Action required: verify your account today',
    snippet:
        'We detected unusual activity. Please verify your login before access is paused.',
    fromName: 'Google Security',
    fromEmail: 'no-reply@accounts.google.com',
    timestamp: DateTime.now().subtract(const Duration(minutes: 18)),
    category: 'very_important',
  ),
  EmailModel(
    id: 'demo-stripe-invoice',
    subject: 'Your May invoice from Stripe is ready',
    snippet: 'Invoice INV-2026-05 for your subscription is now available.',
    fromName: 'Stripe',
    fromEmail: 'receipts@stripe.com',
    timestamp: DateTime.now().subtract(const Duration(hours: 2)),
    category: 'invoices_billing',
  ),
  EmailModel(
    id: 'demo-recruiter',
    subject: 'Interview availability for Flutter role',
    snippet:
        'Hi Sanjey, we liked your profile and would love to schedule a quick interview.',
    fromName: 'Anika Rao',
    fromEmail: 'anika@northstar.jobs',
    timestamp: DateTime.now().subtract(const Duration(hours: 5)),
    category: 'recruitment',
  ),
  EmailModel(
    id: 'demo-promo',
    subject: '40% off productivity tools this week',
    snippet:
        'Use code FOCUS40 before Friday. Upgrade your workflow with our premium bundle.',
    fromName: 'Stackable',
    fromEmail: 'offers@stackable.app',
    timestamp: DateTime.now().subtract(const Duration(hours: 9)),
    category: 'promotional',
  ),
  EmailModel(
    id: 'demo-person',
    subject: 'Can you review the prototype?',
    snippet:
        'Hey, I pushed the latest build. Could you take a look when you get a chance?',
    fromName: 'Maya',
    fromEmail: 'maya@example.com',
    timestamp: DateTime.now().subtract(const Duration(days: 1)),
    category: 'real_person',
  ),
  EmailModel(
    id: 'demo-event',
    subject: 'You are invited: launch night RSVP',
    snippet:
        'Join us Thursday evening for the demo night. RSVP so we can save your seat.',
    fromName: 'Cmail Team',
    fromEmail: 'events@cmail.dev',
    timestamp: DateTime.now().subtract(const Duration(days: 2)),
    category: 'wishes_events',
  ),
];

String demoBodyFor(String emailId) {
  final email = demoEmails.firstWhere(
    (item) => item.id == emailId,
    orElse: () => demoEmails.first,
  );

  return '''
<h2>${email.subject}</h2>
<p>Hi Sanjey,</p>
<p>${email.snippet}</p>
<p>This is demo content so the app remains explorable before Firebase and Gmail credentials are configured.</p>
<p>Regards,<br>${email.fromName}</p>
''';
}
