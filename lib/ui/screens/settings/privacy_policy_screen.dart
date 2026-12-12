import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/config/app_config.dart';
import '../../../core/config/theme.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  Future<void> _openUrl(BuildContext context, String rawUrl) async {
    final uri = Uri.parse(rawUrl);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open $rawUrl')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open $rawUrl')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      appBar: AppBar(
        title: const Text(
          'Privacy Policy',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Open Online',
            icon: const Icon(Icons.open_in_new_rounded, size: 20),
            onPressed: () => _openUrl(context, AppConfig.privacyPolicyUrl),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Header Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryGreenLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.privacy_tip_outlined,
                        color: AppTheme.primaryGreen,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppConfig.appName,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textDark,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Last updated: December 12, 2026',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'This Privacy Policy explains how CBC Schemes of Work collects, uses, stores, and protects your information when you use our mobile application and related services at cbcschemes.co.ke.',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: AppTheme.textDark,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          const _PolicySection(
            title: '1. Information We Collect',
            bullets: [
              'Local Teacher Profile & Schemes (On-Device): School Name, Teacher Name, TSC/ID Number, H.O.D Name, and your generated Schemes of Work are saved locally on your device so the app works offline-first without requiring an account.',
              'Administrator Sign-In: Standard teachers do not need an account. Only authorized administrators sign in with email and password via Supabase to manage curriculum templates.',
              'Document Export & Support: Exported PDF/DOCX files are created on your device and shared only when you choose. Messages sent via email or WhatsApp support are used solely to assist you.',
            ],
          ),

          const _PolicySection(
            title: '2. How We Use Your Information',
            bullets: [
              'Generate, customize, save, and export Kenyan CBC-aligned Schemes of Work (PDF and DOCX).',
              'Auto-fill your scheme cover details from your local settings.',
              'Fetch updated KICD/CBC curriculum grades, subjects, strands, and reference books.',
              'Respond to teacher support inquiries and maintain app reliability.',
              'We do not sell, rent, or trade your personal data, and we do not serve third-party ads.',
            ],
          ),

          const _PolicySection(
            title: '3. Third-Party Services',
            bullets: [
              'Supabase: Cloud database for curriculum templates, payment status verification, and administrator authentication.',
              'WhatsApp / Device Share Sheet: Only launched when you explicitly tap to contact support or share a document.',
            ],
          ),

          const _PolicySection(
            title: '4. Data Security',
            body:
                'All network communications use HTTPS/TLS encryption, and cloud database access is protected by role-based security rules. While we apply industry-standard safeguards, no electronic storage or transmission method is 100% secure.',
          ),

          const _PolicySection(
            title: '5. Data Retention & Deletion',
            bullets: [
              'On-Device Data: You can edit or delete saved schemes in the app at any time, or clear app storage / uninstall the app to remove all local data.',
              'Server Records: Payment verification records and administrator accounts are retained only as long as needed to verify unlocked schemes or maintain admin access.',
              'Deletion Requests: Email ${AppConfig.supportEmail} at any time to request deletion of server-side payment or administrator records.',
            ],
          ),

          const _PolicySection(
            title: '6. Children\'s Privacy',
            body:
                'CBC Schemes of Work is built for adult educators, teachers, and school administrators. It is not directed at children under 13, and we do not knowingly collect personal information from children.',
          ),

          const _PolicySection(
            title: '7. Changes to This Policy',
            body:
                'We may update this Privacy Policy from time to time. Updated versions will be posted with a revised "Last updated" date both inside the app and on cbcschemes.co.ke.',
          ),

          // Contact & Actions Card
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '8. Contact Us',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'If you have questions, concerns, or data deletion requests, contact us:',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 10),
                const _ContactRow(
                  icon: Icons.email_outlined,
                  label: AppConfig.supportEmail,
                ),
                const SizedBox(height: 6),
                const _ContactRow(
                  icon: Icons.language_rounded,
                  label: AppConfig.backendUrl,
                ),
                const SizedBox(height: 6),
                const _ContactRow(
                  icon: Icons.phone_outlined,
                  label: '+254 734 232 994',
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _openUrl(context, AppConfig.privacyPolicyUrl),
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text(
                          'View Online',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primaryGreen,
                          side: const BorderSide(color: AppTheme.primaryGreen),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _openUrl(
                          context,
                          'mailto:${AppConfig.supportEmail}?subject=Privacy%20Policy%20Inquiry',
                        ),
                        icon: const Icon(Icons.mail_outline_rounded, size: 16),
                        label: const Text(
                          'Email Support',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryGreen,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _PolicySection extends StatelessWidget {
  final String title;
  final String? body;
  final List<String>? bullets;

  const _PolicySection({
    required this.title,
    this.body,
    this.bullets,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 8),
          if (body != null)
            Text(
              body!,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.5,
                color: AppTheme.textDark,
              ),
            ),
          if (bullets != null)
            ...bullets!.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 6, right: 8),
                      child: Icon(
                        Icons.circle,
                        size: 6,
                        color: AppTheme.primaryGreen,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        item,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: AppTheme.textDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  final IconData icon;
  final String label;

  const _ContactRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.primaryGreen),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.textDark,
            ),
          ),
        ),
      ],
    );
  }
}
