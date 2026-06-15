import 'package:flutter/material.dart';

enum CategoryType {
  veryImportant(
    id: 'very_important',
    shortLabel: 'Important',
    label: 'Very Important',
    icon: Icons.priority_high_rounded,
    color: Color(0xFFD32F2F),
  ),
  promotional(
    id: 'promotional',
    shortLabel: 'Promo',
    label: 'Promotional',
    icon: Icons.local_offer_rounded,
    color: Color(0xFFF57C00),
  ),
  recruitment(
    id: 'recruitment',
    shortLabel: 'Jobs',
    label: 'Company Recruitment',
    icon: Icons.work_rounded,
    color: Color(0xFF7B1FA2),
  ),
  realPerson(
    id: 'real_person',
    shortLabel: 'Personal',
    label: 'From Real Persons',
    icon: Icons.person_rounded,
    color: Color(0xFF2E7D32),
  ),
  wishesEvents(
    id: 'wishes_events',
    shortLabel: 'Events',
    label: 'Wishes / Events',
    icon: Icons.celebration_rounded,
    color: Color(0xFFF9A825),
  ),
  invoicesBilling(
    id: 'invoices_billing',
    shortLabel: 'Billing',
    label: 'Invoices & Billing',
    icon: Icons.receipt_long_rounded,
    color: Color(0xFF0277BD),
  );

  const CategoryType({
    required this.id,
    required this.shortLabel,
    required this.label,
    required this.icon,
    required this.color,
  });

  final String id;
  final String shortLabel;
  final String label;
  final IconData icon;
  final Color color;

  static CategoryType fromId(String? id) {
    return values.firstWhere(
      (category) => category.id == id,
      orElse: () => CategoryType.realPerson,
    );
  }
}

const gmailModifyScope = 'https://www.googleapis.com/auth/gmail.modify';
