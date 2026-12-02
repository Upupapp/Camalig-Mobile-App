import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/balita_service.dart';
import '../../services/sign_out.dart';
import '../../services/requests_service.dart';
import '../../services/notifications_service.dart';
import '../../services/master_file_service.dart';
import '../../services/citizen_session_service.dart';
import '../../services/resident_profile_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_shadows.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_status.dart';
import '../../utils/barangay_name.dart';
import '../../utils/demo_resident_photo.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/app_card.dart';
import '../../widgets/subpage_chrome.dart';
import '../../widgets/resident_profile_status_card.dart';
import '../../widgets/verification_status_panel.dart';
import 'digital_id_screen.dart';
import 'edit_profile_screen.dart';
import 'id_verification_screen.dart';
import 'received_records_screen.dart';
import 'resident_profile/resident_profile_overview_screen.dart';
import 'settings_screen.dart';
import '../../theme/app_typography.dart';
import '../../models/identity_status.dart';
import '../../widgets/identity_status_panel.dart';

import '../../l10n/tr.dart';

/// Profile hub — account summary + links to everything that doesn't get
/// its own bottom-nav tab (Balita/Events, Directory, Risk Reduction,
/// Settings), matching the Web Admin topbar's avatar-dropdown pattern
/// (My Profile / Settings / Sign Out) plus the sidebar items that didn't
/// make the mobile tab bar.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  /// Re-reads the account from the server. Offline, it keeps what it has.
  Future<void> _refresh() async {
    try {
      await context.read<CitizenSessionService>().refresh();
    } catch (_) {
      // Not a failure the resident has to act on: the account shown stays.
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<CitizenSessionService>();
    final account = session.account;
    // Signed out here, or the session ended, while this page was open: it is
    // on its way out (AuthGate closes it after this frame), with no account
    // to show.
    if (account == null) return const Scaffold();
    final residentProfile = context.watch<ResidentProfileService>().profileFor(account);
    // A photo the LGU has not approved (still waiting, or not approved) is
    // not the resident's photo yet; the phone's copy of it is not shown.
    final serverPhoto = session.photo;
    final unapproved = serverPhoto != null && (serverPhoto.isPending || serverPhoto.isRejected);
    final photo = profileImageFor(account, unapproved ? null : residentProfile.personal, approvedUrl: serverPhoto?.approvedUrl);

    return Scaffold(
      appBar: const CamaligAppBar(title: 'Profile', subtitle: 'Your account, verification and records'),
      // Pull down, or just open the screen, to see what the LGU decided since
      // sign-in: the account used to be re-read only at sign-in (2026-10-13).
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xxxl),
          children: [
            // The account card (2026-12-02 redesign): the name, barangay and
            // ID on the left, the photo in a faint gold ring on the right.
            Container(
              padding: const EdgeInsets.all(AppSpacing.xl),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.xl + AppSpacing.xs),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.navy700, AppColors.navy900, AppColors.navy950],
                ),
                boxShadow: AppShadows.float,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account.fullName,
                          style: const TextStyle(
                            fontFamily: AppTypography.display,
                            fontSize: AppTextSize.section,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                            color: AppColors.surface,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Citizen Account · ${brgyLabel(account.barangay)}',
                          style: TextStyle(fontSize: AppTextSize.label, color: AppColors.surface.withValues(alpha: 0.8)),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.navy950.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(AppRadius.full),
                            border: Border.all(color: AppColors.surface.withValues(alpha: 0.2)),
                          ),
                          child: Text(
                            account.id,
                            style: TextStyle(fontSize: AppTextSize.label, color: AppColors.surface.withValues(alpha: 0.9)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  SizedBox.square(
                    dimension: 96,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.gold300.withValues(alpha: 0.22)),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [AppColors.gold200, AppColors.gold500, AppColors.gold600],
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 34,
                            backgroundColor: AppColors.navy700,
                            backgroundImage: photo,
                            onBackgroundImageError: photo != null ? (error, stackTrace) {} : null,
                            child: photo == null
                                ? Text(
                                    account.initials,
                                    style: const TextStyle(
                                      fontSize: AppTextSize.section,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.surface,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.itemGap),
            // Account details as a ring, beside Edit Profile.
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 52,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.square(
                          dimension: 52,
                          child: CircularProgressIndicator(
                            value: account.profileCompleteness / 100,
                            strokeWidth: 5,
                            backgroundColor: AppColors.slate100,
                            valueColor: const AlwaysStoppedAnimation(AppColors.gold500),
                          ),
                        ),
                        Text(
                          '${account.profileCompleteness}%',
                          style: AppTypography.labelText.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      // Names the form it measures — see home_screen.dart's
                      // Account Details tile.
                      'Account details ${account.profileCompleteness}% complete',
                      style: AppTypography.bodyText.copyWith(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AppButton(
                    label: tr('Edit Profile'),
                    icon: Icons.edit_outlined,
                    variant: AppButtonVariant.gold,
                    size: AppButtonSize.sm,
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditProfileScreen())),
                  ),
                ],
              ),
            ),
            SectionEyebrow(tr('Verification')),
            VerificationStatusPanel(
              status: AppStatusX.fromLabel(account.status),
              waitingOnIdentity: account.identityStatus != 'Verified' && account.status != 'Approved',
              identityRevoked: account.identityStatus == 'Revoked',
              // A rejected account sends a new valid ID from here, as on the web
              // portal's Profile; it used to open registration, which makes a
              // second account instead of fixing this one. So does an approved
              // one whose ID check was revoked (#6).
              onAction: account.status == 'Rejected' || (account.status == 'Approved' && account.identityStatus == 'Revoked')
                  ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const IdVerificationScreen()))
                  : null,
            ),
            // Identity, apart from residency (2026-10-09): a verified identity
            // does not approve residency, and a revoked one pauses requests
            // without changing it.
            if (IdentityStatusX.fromLabel(account.identityStatus) case final identity?) ...[
              const SizedBox(height: AppSpacing.md),
              IdentityStatusPanel(
                status: identity,
                onResend: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const IdVerificationScreen())),
              ),
            ] else if (account.status == 'Pending Review' || account.status == 'Rejected') ...[
              // Registered without verifying (2026-10-09, "do it later"): the
              // LGU cannot approve residency until the identity is verified.
              const SizedBox(height: AppSpacing.md),
              IdentityStatusPanel.notStarted(
                onStart: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const IdVerificationScreen())),
              ),
            ],
            SectionEyebrow(tr('My records')),
            ResidentProfileStatusCard(
              profile: residentProfile,
              percent: account.profileCompleteness,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ResidentProfileOverviewScreen())),
            ),
            const SizedBox(height: AppSpacing.itemGap),
            MenuGroupCard(
              children: [
                MenuGroupRow(
                  icon: Icons.badge_rounded,
                  label: 'Digital ID',
                  colors: TileColors.gold,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DigitalIdScreen())),
                ),
                MenuGroupRow(
                  icon: Icons.verified_user_rounded,
                  label: 'Valid ID Verification',
                  colors: TileColors.forest,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const IdVerificationScreen())),
                ),
                MenuGroupRow(
                  icon: Icons.home_rounded,
                  label: 'Household & Family',
                  colors: TileColors.sage,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ResidentProfileOverviewScreen())),
                ),
                // What the offices recorded for them, and what they filed (2026-10-13).
                MenuGroupRow(
                  icon: Icons.volunteer_activism_rounded,
                  label: tr('Dokyu & Tulong Received'),
                  colors: TileColors.copper,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReceivedRecordsScreen())),
                ),
              ],
            ),
            // Government Directory and Suporta live in the sidebar (2026-12-02
            // redesign); this page keeps what is about the account itself.
            SectionEyebrow(tr('Account')),
            MenuGroupCard(
              children: [
                MenuGroupRow(
                  icon: Icons.settings_rounded,
                  label: tr('Settings'),
                  colors: TileColors.slate,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
                ),
                MenuGroupRow(
                  icon: Icons.logout_rounded,
                  label: tr('Sign Out'),
                  danger: true,
                  onTap: () async {
                    // Read the services BEFORE the await — `context` may be gone
                    // by the time the dialog resolves.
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
                      // device, and there is no backend holding a copy — so the old
                      // "you can sign back in anytime" would have been a promise the
                      // app cannot keep.
                      message:
                          'Your profile, photo, requests and uploaded documents will be removed '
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
            ),
          ],
        ),
      ),
    );
  }
}
