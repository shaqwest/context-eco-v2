import 'package:flutter/material.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Privacy Policy'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Hero icon ────────────────────────────────────────────────
            Center(
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.privacy_tip_outlined,
                    size: 40, color: colorScheme.onPrimaryContainer),
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Text(
                'Privacy Policy',
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            Center(
              child: Text(
                'Last updated: February 2026',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: colorScheme.outline),
              ),
            ),

            const SizedBox(height: 32),

            // ── Placeholder content ──────────────────────────────────────
            _PolicySection(
              emoji: '🔐',
              title: 'Data We Collect',
              colorScheme: colorScheme,
              theme: theme,
              body:
                  'Context collects only the minimum data required to provide its services, '
                  'including your email address for authentication and the links/bookmarks you '
                  'save within the app.',
            ),
            _PolicySection(
              emoji: '🔦',
              title: 'How We Use Your Data',
              colorScheme: colorScheme,
              theme: theme,
              body:
                  'Your data is used solely to provide, maintain, and improve the Context app '
                  'experience. We do not sell your data to third parties.',
            ),
            _PolicySection(
              emoji: '🛡️',
              title: 'Data Security',
              colorScheme: colorScheme,
              theme: theme,
              body:
                  'Your data is stored securely using Firebase services provided by Google. '
                  'We employ industry-standard security measures to protect your information.',
            ),
            _PolicySection(
              emoji: '🗑️',
              title: 'Data Deletion',
              colorScheme: colorScheme,
              theme: theme,
              body:
                  'You may request deletion of your account and all associated data at any time '
                  'by contacting us. We will process your request within 30 days.',
            ),
            _PolicySection(
              emoji: '📬',
              title: 'Contact Us',
              colorScheme: colorScheme,
              theme: theme,
              body:
                  'If you have any questions about this Privacy Policy, please reach out to us '
                  'at support@contextapp.io.',
            ),

            const SizedBox(height: 32),

            // ── Coming soon notice ───────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline,
                      color: colorScheme.secondary, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Full privacy policy coming soon. This is a placeholder.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: colorScheme.onSecondaryContainer),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
            Center(
              child: Text(
                'Context App • ${DateTime.now().year}',
                style: TextStyle(
                    color: colorScheme.outline.withValues(alpha: 0.5),
                    fontSize: 12),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _PolicySection extends StatelessWidget {
  final String emoji;
  final String title;
  final String body;
  final ColorScheme colorScheme;
  final ThemeData theme;

  const _PolicySection({
    required this.emoji,
    required this.title,
    required this.body,
    required this.colorScheme,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Text(
                title,
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}
