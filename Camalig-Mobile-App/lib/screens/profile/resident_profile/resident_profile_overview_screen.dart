import 'package:flutter/material.dart';
import '../../../widgets/registry_match_note.dart';
import 'package:provider/provider.dart';
import '../../../models/resident_profile.dart';
import '../../../services/citizen_session_service.dart';
import '../../../services/resident_profile_service.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/household_code_card.dart';
import '../../../widgets/section_status_chip.dart';
import 'family_information_screen.dart';
import 'household_information_screen.dart';
import 'personal_information_screen.dart';
import 'review_submit_screen.dart';
import '../../../theme/app_typography.dart';
import '../../../services/api_client.dart';
import '../../../widgets/camalig_art.dart';

import '../../../l10n/tr.dart';
/// Resident Profile hub — the mobile-side entry point that maps to the Web
/// Admin's Constituents module. Guides the citizen through Personal ->
/// Family -> Household -> Review & Submit, letting them jump straight to
/// any section to continue editing rather than forcing a linear restart.
class ResidentProfileOverviewScreen extends StatefulWidget {
  const ResidentProfileOverviewScreen({super.key});

  @override
  State<ResidentProfileOverviewScreen> createState() => _ResidentProfileOverviewScreenState();
}

class _ResidentProfileOverviewScreenState extends State<ResidentProfileOverviewScreen> {
  @override
  void initState() {
    super.initState();
    _syncStatus();
  }

  /// Picks up a verification barangay staff made since the last visit
  /// (GET /citizen/resident-profile). Offline, the status on file stands.
  Future<void> _syncStatus() async {
    final accountId = context.read<CitizenSessionService>().account?.id;
    if (accountId == null) return;
    try {
      await context.read<ResidentProfileService>().syncStatus(accountId);
    } on ApiException {
      // See above.
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<CitizenSessionService>().account;
    // Signed out, or the session ended, while this was open: the page is on
    // its way out, and there is no profile to show.
    if (account == null) return const Scaffold();
    final profiles = context.watch<ResidentProfileService>();
    final profile = profiles.profileFor(account);

    return Scaffold(
      appBar: AppBar(title: Text(tr('Resident Profile'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xxxl),
          children: [
            Text(
              tr('Complete your information so Camalig LGU can maintain an accurate resident and household record.'),
              style: TextStyle(fontSize: AppTextSize.helper, color: AppColors.textMuted, height: 1.4),
            ),
            const SizedBox(height: AppSpacing.lg),
            _ProgressCard(profile: profile, percent: account.profileCompleteness),
            // The household's registry code, once the server has one (2026-10-27).
            if (profile.household.registryCode != null) ...[
              const SizedBox(height: AppSpacing.md),
              HouseholdCodeCard(
                code: profile.household.registryCode!,
                verified: profile.status == VerificationStatus.verified,
              ),
            ],
            if (profiles.registryMatchPending) ...[
              const SizedBox(height: AppSpacing.md),
              RegistryMatchNote(RegistryMatchNote.onProfile),
            ],
            if (profile.status == VerificationStatus.needsCorrection) ...[
              const SizedBox(height: AppSpacing.lg),
              _CorrectionBanner(
                message: profile.correctionMessage ?? tr('Some information needs to be updated.'),
                onUpdate: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PersonalInformationScreen())),
              ),
            ],
            if (profile.status == VerificationStatus.pendingVerification) ...[
              const SizedBox(height: AppSpacing.lg),
              const _PendingValidationCard(),
            ],
            const SizedBox(height: AppSpacing.xxl),
            Text(
              tr('Sections'),
              style: TextStyle(fontSize: AppTextSize.helper, fontWeight: FontWeight.w600, color: AppColors.slate600),
            ),
            const SizedBox(height: AppSpacing.itemGap),
            _SectionCard(
              icon: Icons.badge_outlined,
              title: tr('Personal Information'),
              description: tr('Your basic, contact, and address details.'),
              status: profile.personalStatus,
              onTap: () =>
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PersonalInformationScreen())),
            ),
            const SizedBox(height: AppSpacing.itemGap),
            _SectionCard(
              icon: Icons.diversity_3_outlined,
              title: tr('Family Information'),
              description: tr('Tell us about your family members living with you.'),
              status: profile.familyStatus,
              onTap: () =>
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FamilyInformationScreen())),
            ),
            const SizedBox(height: AppSpacing.itemGap),
            _SectionCard(
              icon: Icons.home_work_outlined,
              title: tr('Household Information'),
              description: tr('Your residence, utilities, and who you live with.'),
              status: profile.householdStatus,
              onTap: () =>
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HouseholdInformationScreen())),
            ),
            const SizedBox(height: AppSpacing.itemGap),
            _SectionCard(
              icon: Icons.fact_check_outlined,
              title: tr('Review & Submit'),
              description: !profile.editable
                  ? tr('Sent to your barangay office. See what you sent.')
                  : profile.readyToSubmit
                  ? tr('Everything looks good — review and submit for verification.')
                  : tr('Fill in Personal Information to submit; Family and Household are optional.'),
              status: null,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReviewSubmitScreen())),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  final ResidentProfile profile;
  final int percent;
  const _ProgressCard({required this.profile, required this.percent});

  @override
  Widget build(BuildContext context) {
    final pct = percent;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$pct% ${tr('Complete')}',
            style: const TextStyle(fontSize: AppTextSize.card, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
          if (profile.status != VerificationStatus.draft && profile.status != VerificationStatus.incomplete) ...[
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                decoration: BoxDecoration(color: AppColors.brand50, borderRadius: BorderRadius.circular(AppRadius.full)),
                child: Text(
                  profile.status.label,
                  style: const TextStyle(fontSize: AppTextSize.fine, fontWeight: FontWeight.w700, color: AppColors.brand600),
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: LinearProgressIndicator(
              value: pct / 100,
              minHeight: 8,
              backgroundColor: AppColors.slate100,
              valueColor: const AlwaysStoppedAnimation(AppColors.brand500),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            profile.status.citizenMessage,
            style: const TextStyle(fontSize: AppTextSize.helper, color: AppColors.textMuted, height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final SectionStatus? status;
  final VoidCallback onTap;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.status,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.brand50, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Icon(icon, size: 21, color: AppColors.brand600),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                if (status != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SectionStatusChip(status: status!),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Text(description, style: const TextStyle(fontSize: AppTextSize.label, color: AppColors.textMuted, height: 1.35)),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          const Icon(Icons.chevron_right_rounded, color: AppColors.slate300),
        ],
      ),
    );
  }
}

class _CorrectionBanner extends StatelessWidget {
  final String message;
  final VoidCallback onUpdate;
  const _CorrectionBanner({required this.message, required this.onUpdate});

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      radius: AppRadius.xl,
      padding: const EdgeInsets.all(AppSpacing.lg),
      tint: AppColors.rose50,
      tintEnd: AppColors.rose50,
      rim: AppColors.rose500,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.error_outline_rounded, size: 18, color: AppColors.rose600),
              SizedBox(width: AppSpacing.sm),
              Text(
                'Needs Correction',
                style: TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w700, color: AppColors.rose700),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(message, style: const TextStyle(fontSize: AppTextSize.helper, color: AppColors.rose700, height: 1.4)),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: tr('Update Information'),
            variant: AppButtonVariant.danger,
            size: AppButtonSize.sm,
            onPressed: onUpdate,
          ),
        ],
      ),
    );
  }
}

/// The profile was sent to Camalig LGU and is waiting for barangay staff
/// (server status "For Validation"). Replaced a demo panel that let the
/// citizen mark their own profile verified on this device.
class _PendingValidationCard extends StatelessWidget {
  const _PendingValidationCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(color: AppColors.amber50, borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.hourglass_top_rounded, size: AppSizes.iconBase, color: AppColors.amber700),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Submitted for validation'), style: AppTypography.bodyText.copyWith(fontWeight: FontWeight.w600, color: AppColors.amber700)),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  tr('Your barangay office is reviewing your information. This screen updates when they verify it.'),
                  style: AppTypography.helper.copyWith(color: AppColors.amber700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
