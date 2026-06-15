import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants.dart';
import '../../../../shared/providers.dart';
import '../../domain/email_model.dart';
import 'category_chip.dart';

class EmailListTile extends ConsumerWidget {
  const EmailListTile({required this.email, required this.category, super.key});

  final EmailModel email;
  final CategoryType category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Dismissible(
      key: ValueKey(email.id),
      background: Container(
        color: Theme.of(context).colorScheme.primary,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 24),
        child: Icon(
          email.isRead ? Icons.mark_email_unread_rounded : Icons.mark_email_read_rounded,
          color: Colors.white,
        ),
      ),
      secondaryBackground: Container(
        color: Colors.red.shade400,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.endToStart) {
          ref.read(emailActionServiceProvider).trashEmail(email.id);
          return true;
        } else {
          ref.read(emailActionServiceProvider).toggleReadState(email.id, email.isRead);
          return false; // Toggle state but don't dismiss
        }
      },
      child: Card(
        clipBehavior: Clip.antiAlias,
        color: email.isRead ? Theme.of(context).colorScheme.surface : Colors.white,
        child: InkWell(
        onTap: () => context.push('/email/${email.id}?category=${category.id}'),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(20), // Increased padding for a more spacious feel
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SenderAvatar(
                name: email.fromName,
                email: email.fromEmail,
                category: category,
                size: 52, // Slightly larger avatar
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (!email.isRead)
                          Container(
                            margin: const EdgeInsets.only(right: 8),
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        Expanded(
                          child: Text(
                            email.fromName.isEmpty
                                ? email.fromEmail
                                : email.fromName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          DateFormat.MMMd().format(email.timestamp),
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: const Color(0xFF9CA3AF),
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      email.subject,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: email.isRead ? FontWeight.w600 : FontWeight.w900,
                        color: email.isRead ? const Color(0xFF374151) : const Color(0xFF111827),
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      email.snippet,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF6B7280),
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    CategoryChip(category: category),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    )).animate().fade(duration: 300.ms).slideY(begin: 0.1, duration: 300.ms, curve: Curves.easeOut);
  }
}

class SenderAvatar extends StatelessWidget {
  const SenderAvatar({
    required this.name,
    required this.email,
    required this.category,
    this.size = 48,
    super.key,
  });

  final String name;
  final String email;
  final CategoryType category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final domain = _extractDomain(email);
    final logoUrl = domain.isNotEmpty ? 'https://www.google.com/s2/favicons?domain=$domain&sz=128' : '';

    return ClipRRect(
      borderRadius: BorderRadius.circular(size / 2),
      child: Container(
        width: size,
        height: size,
        color: Colors.white,
        child: logoUrl.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: logoUrl,
                fit: BoxFit.cover,
                placeholder: (context, url) => _buildFallback(),
                errorWidget: (context, url, error) => _buildFallback(),
              )
            : _buildFallback(),
      ),
    );
  }

  Widget _buildFallback() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            category.color.withOpacity(0.15),
            category.color.withOpacity(0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        _initials(name, email),
        style: TextStyle(
          color: category.color,
          fontWeight: FontWeight.bold,
          fontSize: size * 0.35,
        ),
      ),
    );
  }

  String _extractDomain(String email) {
    // Extract actual email if it's in the format "Name <email@domain.com>"
    final match = RegExp(r'<([^>]+)>').firstMatch(email);
    final actualEmail = match?.group(1) ?? email;
    
    final parts = actualEmail.split('@');
    if (parts.length >= 2) {
      return parts.last.trim().toLowerCase();
    }
    return '';
  }

  String _initials(String name, String email) {
    // First try name, if empty try the actual email
    final match = RegExp(r'<([^>]+)>').firstMatch(email);
    final actualEmail = match?.group(1) ?? email;
    
    final source = name.trim().isEmpty ? actualEmail : name;
    final parts = source.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.characters.take(1).toString().toUpperCase();
    }
    return '${parts.first.characters.first}${parts.last.characters.first}'
        .toUpperCase();
  }
}

