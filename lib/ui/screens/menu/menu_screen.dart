import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/config/app_config.dart';
import '../../../core/config/theme.dart';
import '../../../services/guest_storage_service.dart';
import '../../../state/auth_provider.dart';
import '../../../state/scheme_list_provider.dart';
import '../../widgets/app_preloader.dart';
import '../admin/admin_screen.dart';
import '../auth/auth_modal.dart';
import '../saved/saved_screen.dart';
import '../settings/privacy_policy_screen.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  final _guestStorage = GuestStorageService.instance;

  final _schoolController = TextEditingController();
  final _teacherController = TextEditingController();
  final _tscController = TextEditingController();
  final _hodController = TextEditingController();
  bool _isSavingProfile = false;
  bool _isSigningOut = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  void _loadProfile() {
    final cached = _guestStorage.getTeacherProfile();
    _schoolController.text = cached['school_name'] ?? '';
    _teacherController.text = cached['teacher_name'] ?? '';
    _tscController.text = cached['tsc_number'] ?? '';
    _hodController.text = cached['hod_name'] ?? '';
  }

  Future<void> _saveProfile() async {
    if (_isSavingProfile) return;
    setState(() => _isSavingProfile = true);
    try {
      await _guestStorage.saveTeacherProfile(
        schoolName: _schoolController.text.trim(),
        teacherName: _teacherController.text.trim(),
        tscNumber: _tscController.text.trim(),
        hodName: _hodController.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Default scheme cover details saved!'),
          backgroundColor: AppTheme.primaryGreen,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSavingProfile = false);
    }
  }

  @override
  void dispose() {
    _schoolController.dispose();
    _teacherController.dispose();
    _tscController.dispose();
    _hodController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final schemeList = context.watch<SchemeListProvider>();
    final totalSchemes = schemeList.allSchemes.length;

    return PopScope(
      canPop: true,
      child: Scaffold(
        backgroundColor: AppTheme.surfaceBg,
        appBar: AppBar(
          title: const Text('Settings & Profile',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Account Status & Sign In/Out Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: authProvider.isAdmin
                        ? const Color(0xFFFEF3C7)
                        : AppTheme.primaryGreenLight,
                    child: Icon(
                      authProvider.isAdmin
                          ? Icons.admin_panel_settings_rounded
                          : Icons.school_rounded,
                      color: authProvider.isAdmin
                          ? const Color(0xFFD97706)
                          : AppTheme.primaryGreen,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          authProvider.isAdmin
                              ? 'Administrator Portal'
                              : (authProvider.userDisplayName.isNotEmpty
                                  ? authProvider.userDisplayName
                                  : 'Teacher Mode'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: AppTheme.textDark),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          authProvider.isAdmin
                              ? '${authProvider.userEmail} • Verified Admin'
                              : 'Offline-first • Schemes stored on device',
                          style: const TextStyle(
                              fontSize: 12, color: AppTheme.textMuted),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (authProvider.isAdmin)
                    OutlinedButton(
                      onPressed: _isSigningOut
                          ? null
                          : () async {
                              setState(() => _isSigningOut = true);
                              try {
                                await authProvider.signOut();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text('Signed out successfully.')),
                                  );
                                }
                              } finally {
                                if (mounted) setState(() => _isSigningOut = false);
                              }
                            },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.errorRed,
                        side: BorderSide(color: Colors.red.shade200),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: _isSigningOut
                          ? const AppButtonSpinner(color: AppTheme.errorRed, size: 14)
                          : const Text('Sign Out',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600)),
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: () => AuthModal.show(context),
                      icon: const Icon(Icons.admin_panel_settings_outlined,
                          size: 16),
                      label: const Text('Admin',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryGreen,
                        side: const BorderSide(color: AppTheme.primaryGreen),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Teacher Profile & Cover Preferences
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
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryGreenLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.badge_outlined,
                            color: AppTheme.primaryGreen, size: 20),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Default Scheme Cover Details',
                              style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textDark),
                            ),
                            Text(
                              'Auto-filled on generated documents',
                              style: TextStyle(
                                  fontSize: 12, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _schoolController,
                    decoration: const InputDecoration(
                      labelText: 'Default School Name',
                      prefixIcon:
                          Icon(Icons.account_balance_outlined, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _teacherController,
                    decoration: const InputDecoration(
                      labelText: 'Teacher Name',
                      prefixIcon: Icon(Icons.person_outline, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _tscController,
                          decoration: const InputDecoration(
                            labelText: 'TSC / ID Number',
                            prefixIcon: Icon(Icons.badge_outlined, size: 20),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _hodController,
                          decoration: const InputDecoration(
                            labelText: 'H.O.D Name',
                            prefixIcon: Icon(Icons.supervisor_account_outlined,
                                size: 20),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: _isSavingProfile ? null : _saveProfile,
                      icon: _isSavingProfile
                          ? const AppButtonSpinner()
                          : const Icon(Icons.check_rounded, size: 18),
                      label: Text(
                        _isSavingProfile ? 'Saving...' : 'Save Cover Preferences',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryGreen,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Saved Schemes Quick Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryGreenLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.bookmark_outline_rounded,
                        color: AppTheme.primaryGreen, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'My Generated Schemes',
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textDark),
                        ),
                        Text(
                          '$totalSchemes Scheme${totalSchemes == 1 ? "" : "s"} stored on this device',
                          style: const TextStyle(
                              fontSize: 12, color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (ctx) => const SavedScreen()),
                    ),
                    child: const Text('View All',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryGreen)),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Admin Management Portal Tile
            Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppTheme.borderSubtle),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: authProvider.isAdmin
                        ? AppTheme.primaryGreenLight
                        : const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.admin_panel_settings_rounded,
                    color: authProvider.isAdmin
                        ? AppTheme.primaryGreen
                        : AppTheme.textMuted,
                  ),
                ),
                title: const Text('Administrator Portal',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                subtitle: Text(
                  authProvider.isAdmin
                      ? 'Signed in as Admin (${authProvider.user?.email})'
                      : 'Sign in to edit curriculum, grades & strands',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.arrow_forward_ios,
                    size: 14, color: AppTheme.textMuted),
                onTap: () {
                  if (authProvider.isAdmin) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (ctx) => const AdminScreen()),
                    );
                  } else {
                    AuthModal.show(context);
                  }
                },
              ),
            ),

            const SizedBox(height: 16),

            // App Information & Support
            Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppTheme.borderSubtle),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.info_outline,
                        color: AppTheme.primaryGreen),
                    title: const Text('CBC Schemes of Work Generator',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13.5)),
                    subtitle: Text(
                        'Version ${AppConfig.appVersion} • Kenyan KICD Standard'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.email_outlined,
                        color: AppTheme.primaryGreen),
                    title: const Text('Support Email',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13.5)),
                    subtitle: const Text(AppConfig.supportEmail),
                    onTap: () async {
                      final url = Uri.parse('mailto:${AppConfig.supportEmail}');
                      if (await canLaunchUrl(url)) await launchUrl(url);
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined,
                        color: AppTheme.primaryGreen),
                    title: const Text('Privacy Policy',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13.5)),
                    subtitle: const Text('How we handle your data'),
                    trailing: const Icon(Icons.arrow_forward_ios,
                        size: 14, color: AppTheme.textMuted),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (ctx) => const PrivacyPolicyScreen()),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
