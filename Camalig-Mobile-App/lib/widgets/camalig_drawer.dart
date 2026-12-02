import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/balita_service.dart';
import '../services/master_file_service.dart';
import '../services/notifications_service.dart';
import '../services/requests_service.dart';
import '../services/resident_profile_service.dart';
import '../services/sign_out.dart';
import '../screens/appointments/appointments_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/directory/directory_screen.dart';
import '../screens/legal/privacy_policy_screen.dart';
import '../screens/legal/terms_screen.dart';
import '../screens/profile/digital_id_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/profile/settings_screen.dart';
import '../screens/shared/documents_uploaded_screen.dart';
import '../screens/shared/my_requests_screen.dart';
import '../screens/support/help_support_screen.dart';
import '../screens/verify/verify_document_screen.dart';
import '../services/citizen_session_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/barangay_name.dart';
import '../utils/demo_resident_photo.dart';
import 'app_dialogs.dart';
import '../theme/app_typography.dart';
import 'subpage_chrome.dart';

import '../l10n/tr.dart';
/// The app's hamburger-menu drawer (Section 2) — hosts Profile and the
/// screens that no longer have a dedicated bottom tab now that Balita and
/// Emergency have taken two of the five slots. Content adapts to the
/// current [CitizenSessionService] state: Guests see Sign In / Create
/// Account front and center (Section 11 — registration must be easy to
/// find, not buried), signed-in citizens see their usual account menu.
class CamaligDrawer extends StatelessWidget {
  const CamaligDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<CitizenSessionService>();
    // 2026-10 design: a soft white body under a navy header that runs up under
    // the status bar; each entry an icon in a soft neumorphic chip.
    return Drawer(
      // Opaque: page text showing through a menu is hard to read.
      backgroundColor: AppColors.surface,
      surfaceTintColor: AppColors.clear,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(right: Radius.circular(28))),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(session: session),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                children: [
                  // 2026-12-02 redesign: grouped under small headings, each
                  // item led by a coloured tile in the welcome screen's style.
                  _Group(tr('My account')),
                  if (session.isSignedIn) ...[
                    _DrawerTile(
                      icon: Icons.person_rounded,
                      label: 'Profile',
                      colors: TileColors.forest,
                      onTap: () => _push(context, const ProfileScreen()),
                    ),
                    _DrawerTile(
                      icon: Icons.assignment_rounded,
                      label: tr('My Requests'),
                      colors: TileColors.forest,
                      onTap: () => _push(context, const MyRequestsScreen()),
                    ),
                    _DrawerTile(
                      icon: Icons.event_available_rounded,
                      label: tr('Appointments'),
                      colors: TileColors.copper,
                      onTap: () => _push(context, const AppointmentsScreen()),
                    ),
                    _DrawerTile(
                      icon: Icons.badge_rounded,
                      label: 'Digital ID',
                      colors: TileColors.gold,
                      onTap: () => _push(context, const DigitalIdScreen()),
                    ),
                    _DrawerTile(
                      icon: Icons.folder_rounded,
                      label: tr('Documents Uploaded'),
                      colors: TileColors.sage,
                      onTap: () => _push(context, const DocumentsUploadedScreen()),
                    ),
                  ] else ...[
                    _DrawerTile(
                      icon: Icons.login_rounded,
                      label: tr('Sign In'),
                      colors: TileColors.forest,
                      onTap: () => _goToAuth(context, register: false),
                    ),
                    _DrawerTile(
                      icon: Icons.person_add_alt_1_rounded,
                      label: 'Create Account',
                      colors: TileColors.gold,
                      onTap: () => _goToAuth(context, register: true),
                    ),
                  ],
                  _Group(tr('Services')),
                  _DrawerTile(
                    icon: Icons.account_balance_rounded,
                    label: 'Government Directory',
                    colors: TileColors.pine,
                    onTap: () => _push(context, const DirectoryScreen()),
                  ),
                  // Public, as on the website: anyone can check a document.
                  _DrawerTile(
                    icon: Icons.qr_code_scanner_rounded,
                    label: tr('Verify a Document'),
                    colors: TileColors.forest,
                    onTap: () => _push(context, const VerifyDocumentScreen()),
                  ),
                  _Group(tr('Help and settings')),
                  if (session.isSignedIn)
                    _DrawerTile(
                      icon: Icons.settings_rounded,
                      label: tr('Settings'),
                      colors: TileColors.slate,
                      onTap: () => _push(context, const SettingsScreen()),
                    ),
                  _DrawerTile(
                    icon: Icons.help_rounded,
                    label: 'Suporta',
                    colors: TileColors.sage,
                    onTap: () => _push(context, const HelpSupportScreen()),
                  ),
                  _DrawerTile(
                    icon: Icons.privacy_tip_rounded,
                    label: tr('Privacy Policy'),
                    colors: TileColors.slate,
                    onTap: () => _push(context, const PrivacyPolicyScreen()),
                  ),
                  _DrawerTile(
                    icon: Icons.gavel_rounded,
                    label: 'Terms and Conditions',
                    colors: TileColors.slate,
                    onTap: () => _push(context, const TermsScreen()),
                  ),
                  if (session.isSignedIn) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      child: Divider(height: 1),
                    ),
                    _DrawerTile(
                      icon: Icons.logout_rounded,
                      label: tr('Sign Out'),
                      danger: true,
                      onTap: () async {
                        Navigator.of(context).pop();
                        // Read the services BEFORE the await - `context` may be gone by the
                        // time the dialog resolves.
                        final requests = context.read<RequestsService>();
                        final profiles = context.read<ResidentProfileService>();
                        final masterFile = context.read<MasterFileService>();
                        final notifications = context.read<NotificationsService>();
                        final balita = context.read<BalitaService>();
                        final ok = await AppDialogs.confirm(
                          context,
                          title: 'Sign out?',
                          // Says what actually happens. Signing out now erases this
                          // account's profile, photo, requests and documents from the
                          // device, and there is no backend holding a copy - so the old
                          // "sign back in anytime" was a promise the app cannot keep.
                          message: 'Your profile, photo, requests and uploaded documents will be removed '
                              'from this device. You can register or sign in again anytime.',
                          confirmLabel: tr('Sign Out'),
                          danger: true,
                        );
                        if (ok) {
                          await SignOut.signOut(
                            session,
                            requests: requests,
                            profiles: profiles,
                            masterFile: masterFile,
                            notifications: notifications,
                            balita: balita,
                          );
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).pop();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  Future<void> _goToAuth(BuildContext context, {required bool register}) async {
    Navigator.of(context).pop(); // close the drawer
    await context.read<CitizenSessionService>().endGuestSession();
    if (!context.mounted) return;
    final nav = Navigator.of(context, rootNavigator: true);
    // Pop back to the root route rather than pushing a fresh LoginScreen/
    // RegisterScreen on top of an otherwise-emptied stack. The root route
    // is _AuthGate (main.dart), which just reacted to endGuestSession()
    // above and is already showing LoginScreen on its own — the previous
    // `pushAndRemoveUntil(..., (route) => false)` removed _AuthGate from
    // the stack entirely, so any *later* login()/logout() had nothing
    // left to react to, leaving the user stuck on whatever screen was
    // showing (this was the root cause behind "Nicanor/Perlita no longer
    // opening" when reached via this Sign In / Create Account path).
    nav.popUntil((route) => route.isFirst);
    if (register) {
      nav.push(MaterialPageRoute(builder: (_) => const RegisterScreen()));
    }
  }
}

class _Header extends StatelessWidget {
  final CitizenSessionService session;
  const _Header({required this.session});

  @override
  Widget build(BuildContext context) {
    final account = session.account;
    final personal = account != null ? context.watch<ResidentProfileService>().profileFor(account).personal : null;
    // A photo the LGU has not approved (still waiting, or not approved) is
    // not the resident's photo yet: the phone's copy of it is not shown, as
    // on Profile and Personal Information (QA sweep 2026-11-18).
    final serverPhoto = context.watch<CitizenSessionService>().photo;
    final unapproved = serverPhoto != null && (serverPhoto.isPending || serverPhoto.isRejected);
    final photo = profileImageFor(account, unapproved ? null : personal, approvedUrl: serverPhoto?.approvedUrl);
    // 2026-12-02 redesign: the Home landscape in miniature behind the photo
    // in a faint gold ring, the name in Lora and the barangay as a pill.
    return Stack(
      children: [
        const Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _HeaderLandscapePainter()))),
        Padding(
          padding: EdgeInsets.fromLTRB(AppSpacing.xl, MediaQuery.paddingOf(context).top + AppSpacing.xl, AppSpacing.xl, AppSpacing.xxxl),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 72,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.gold300.withValues(alpha: 0.25)),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [AppColors.gold200, AppColors.gold500, AppColors.gold600],
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 26,
                        backgroundColor: AppColors.navy700,
                        backgroundImage: photo,
                        onBackgroundImageError: photo != null ? (error, stackTrace) {} : null,
                        child: photo != null
                            ? null
                            : (account != null
                                ? Text(
                                    account.initials,
                                    style: const TextStyle(color: AppColors.surface, fontWeight: FontWeight.w700, fontSize: AppTextSize.card),
                                  )
                                : const Icon(Icons.person_outline_rounded, color: AppColors.surface, size: 26)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account?.fullName ?? 'Guest',
                      style: const TextStyle(
                        fontFamily: AppTypography.display,
                        color: AppColors.surface,
                        fontSize: AppTextSize.card,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      account != null ? 'Citizen Account' : 'Sign in to access more features',
                      style: TextStyle(color: AppColors.surface.withValues(alpha: 0.75), fontSize: AppTextSize.label, height: 1.3),
                    ),
                    // The barangay on its own line, so a long name never breaks
                    // in the middle of "Brgy. Tumpa".
                    if (account != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.surface.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.full),
                          border: Border.all(color: AppColors.surface.withValues(alpha: 0.2)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.place_rounded, size: 13, color: AppColors.gold300),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                brgyLabel(account.barangay),
                                style: const TextStyle(color: AppColors.surface, fontSize: AppTextSize.fine, fontWeight: FontWeight.w600, height: 1.3),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The drawer header's ground: a deep forest sky, a golden glow, Mayon faint
/// on the right, a tree line and rice fields under a gold hairline.
class _HeaderLandscapePainter extends CustomPainter {
  const _HeaderLandscapePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.navy950, AppColors.navy900, AppColors.navy700],
          stops: [0, 0.55, 1],
        ).createShader(Offset.zero & size),
    );
    final glow = Offset(w * 0.8, h * 0.45);
    canvas.drawCircle(
      glow,
      w * 0.3,
      Paint()
        ..shader = RadialGradient(colors: [AppColors.gold400.withValues(alpha: 0.14), AppColors.gold400.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: glow, radius: w * 0.3)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.2, h)
        ..cubicTo(w * 0.45, h - 30, w * 0.6, h - 70, w * 0.68, h - 92)
        ..quadraticBezierTo(w * 0.71, h - 99, w * 0.74, h - 92)
        ..cubicTo(w * 0.82, h - 70, w * 0.95, h - 30, w * 1.2, h)
        ..close(),
      Paint()..color = AppColors.brand700.withValues(alpha: 0.6),
    );
    final trees = Paint()..color = AppColors.navy600;
    for (final (x, r) in const [(0.03, 14.0), (0.14, 12.0), (0.25, 15.0), (0.75, 13.0), (0.87, 14.0), (0.98, 13.0)]) {
      canvas.drawCircle(Offset(w * x, h - 18), r, trees);
    }
    final edge = Path()
      ..moveTo(0, h - 12)
      ..cubicTo(w * 0.3, h - 20, w * 0.65, h - 4, w, h - 14);
    canvas.drawPath(
      Path.from(edge)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = AppColors.brand500,
    );
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = AppColors.gold400.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(_HeaderLandscapePainter old) => false;
}

/// A group's small capitals heading.
class _Group extends StatelessWidget {
  const _Group(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.xs),
    child: Text(text.toUpperCase(), style: AppTypography.eyebrow),
  );
}

class _DrawerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  final TileColors colors;
  const _DrawerTile({required this.icon, required this.label, required this.onTap, this.danger = false, this.colors = TileColors.slate});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      minVerticalPadding: AppSpacing.xs,
      leading: ColorTile(icon: icon, colors: danger ? TileColors.danger : colors),
      title: Text(
        label,
        style: TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w600, color: danger ? AppColors.rose700 : AppColors.navy900),
      ),
      trailing: danger ? null : const Icon(Icons.chevron_right_rounded, color: AppColors.slate400),
      onTap: onTap,
    );
  }
}
