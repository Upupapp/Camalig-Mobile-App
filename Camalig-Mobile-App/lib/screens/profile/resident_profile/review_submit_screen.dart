import '../../../utils/barangay_name.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../models/resident_profile.dart';
import '../../../services/citizen_session_service.dart';
import '../../../services/resident_profile_service.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/resident_profile_lock_note.dart';
import '../../../widgets/section_status_chip.dart';
import 'family_information_screen.dart';
import 'household_information_screen.dart';
import 'personal_information_screen.dart';
import 'submission_confirmation_screen.dart';
import '../../../theme/app_typography.dart';
import '../../../services/api_client.dart';

import '../../../l10n/tr.dart';
/// Final step — a read-only summary of all three sections with per-section
/// Edit links, gated on all three being SectionStatus.complete. Submitting
/// sends the profile to Camalig LGU (PUT /citizen/resident-profile), where
/// it waits "For Validation" by barangay staff.
class ReviewSubmitScreen extends StatefulWidget {
  const ReviewSubmitScreen({super.key});

  @override
  State<ReviewSubmitScreen> createState() => _ReviewSubmitScreenState();
}

class _ReviewSubmitScreenState extends State<ReviewSubmitScreen> {
  bool _submitting = false;

  String? _error;

  /// PUT /citizen/resident-profile (ResidentProfileService.submit).
  Future<void> _submit(String accountId) async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await context.read<ResidentProfileService>().submit(accountId);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message();
      });
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const SubmissionConfirmationScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<CitizenSessionService>().account;
    // Signed out, or the session ended, while this was open: the page is on
    // its way out, and there is no profile to show.
    if (account == null) return const Scaffold();
    final profile = context.watch<ResidentProfileService>().profileFor(account);
    final locked = !profile.editable;

    return Scaffold(
      appBar: AppBar(title: const Text('Review & Submit')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xxxl),
          children: [
            const Text(
              'Check your information before submitting it to Camalig LGU for verification.',
              style: TextStyle(fontSize: AppTextSize.helper, color: AppColors.textMuted, height: 1.4),
            ),
            if (locked) ...[
              const SizedBox(height: AppSpacing.md),
              ResidentProfileLockNote(status: profile.status),
            ],
            const SizedBox(height: AppSpacing.lg),
            _SummaryCard(
              title: tr('Personal Information'),
              status: profile.personalStatus,
              onEdit: locked
                  ? null
                  : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PersonalInformationScreen())),
              rows: [
                profile.personal.fullName.trim().isEmpty ? '—' : profile.personal.fullName,
                if (profile.personal.barangay.isNotEmpty) brgyLabel(profile.personal.barangay),
              ],
            ),
            const SizedBox(height: AppSpacing.itemGap),
            _SummaryCard(
              title: 'Family',
              status: profile.familyStatus,
              onEdit: locked
                  ? null
                  : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FamilyInformationScreen())),
              rows: [
                profile.familyName.trim().isEmpty ? '—' : profile.familyName,
                'Head of Family: ${profile.headIndividual.fullName.isEmpty ? account.fullName : profile.headIndividual.fullName}',
                '${profile.allFamilyIndividuals.length} Member${profile.allFamilyIndividuals.length == 1 ? '' : 's'}',
              ],
            ),
            const SizedBox(height: AppSpacing.itemGap),
            _SummaryCard(
              title: 'Household',
              status: profile.householdStatus,
              onEdit: locked
                  ? null
                  : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HouseholdInformationScreen())),
              rows: [
                if (profile.household.barangay.isNotEmpty) brgyLabel(profile.household.barangay),
                if (profile.household.sitioPurok.isNotEmpty) 'Sitio ${profile.household.sitioPurok}',
                '${profile.householdFamilyCount} Famil${profile.householdFamilyCount == 1 ? 'y' : 'ies'}',
                '${profile.householdResidentCount} Resident${profile.householdResidentCount == 1 ? '' : 's'}',
              ],
            ),
            const SizedBox(height: AppSpacing.xxl),
            if (!locked && !profile.readyToSubmit)
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                decoration: BoxDecoration(color: AppColors.amber50, borderRadius: BorderRadius.circular(AppRadius.md)),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 16, color: AppColors.amber700),
                    SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Fill in your sex, birthdate, civil status and Sitio / Purok under Personal Information before submitting.',
                        style: TextStyle(fontSize: AppTextSize.label, color: AppColors.amber700, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            if (_error != null) ...[
              Text(_error!, style: AppTypography.helper.copyWith(color: AppColors.danger)),
              const SizedBox(height: AppSpacing.md),
            ],
            if (!locked)
              AppButton(
                label: 'Submit for LGU Verification',
                icon: Icons.send_rounded,
                fullWidth: true,
                size: AppButtonSize.lg,
                loading: _submitting,
                onPressed: profile.readyToSubmit ? () => _submit(account.id) : null,
              ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final SectionStatus status;
  /// Null while the profile cannot be changed (with the barangay).
  final VoidCallback? onEdit;
  final List<String> rows;

  const _SummaryCard({required this.title, required this.status, required this.onEdit, required this.rows});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontSize: AppTextSize.fine,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              // Flexible (not a bare child): a non-flex sibling of Spacer()
              // is still measured at its unconstrained natural width during
              // Flex's first layout pass, so the chip's own internal
              // Flexible text does nothing here unless the chip itself is
              // also a flex participant.
              Flexible(child: SectionStatusChip(status: status)),
              const Spacer(),
              if (onEdit != null)
                GestureDetector(
                  onTap: onEdit,
                  child: Text(
                    tr('Edit'),
                    style: TextStyle(fontSize: AppTextSize.helper, fontWeight: FontWeight.w600, color: AppColors.brand600),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(
                r,
                style: const TextStyle(fontSize: AppTextSize.body, color: AppColors.slate700, fontWeight: FontWeight.w500),
              ),
            ),
        ],
      ),
    );
  }
}
