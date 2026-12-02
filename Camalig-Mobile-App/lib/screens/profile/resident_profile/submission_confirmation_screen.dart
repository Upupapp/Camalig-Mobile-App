import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../widgets/app_button.dart';
import '../profile_screen.dart';
import '../../../theme/app_typography.dart';
import '../../../widgets/camalig_art.dart';

/// Shown immediately after "Submit for LGU Verification" — confirms the
/// (local, simulated) submission and routes back to Profile (reached via
/// the hamburger drawer now that Profile is no longer a bottom tab).
class SubmissionConfirmationScreen extends StatelessWidget {
  const SubmissionConfirmationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight - 48),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SuccessIllustration(),
                  const SizedBox(height: AppSpacing.lg),
                  const Text(
                    'Profile Submitted',
                    style: TextStyle(fontSize: AppTextSize.section, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const Text(
                    'Your resident information has been submitted to Camalig LGU for verification.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: AppTextSize.body, color: AppColors.textMuted, height: 1.45),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
                    decoration: BoxDecoration(color: AppColors.amber50, borderRadius: BorderRadius.circular(AppRadius.full)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.hourglass_top_rounded, size: 15, color: AppColors.amber700),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            'Pending Verification',
                            textWidthBasis: TextWidthBasis.longestLine,
                            style: const TextStyle(
                              fontSize: AppTextSize.helper,
                              fontWeight: FontWeight.w700,
                              color: AppColors.amber700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.huge),
                  AppButton(
                    label: 'Back to Profile',
                    size: AppButtonSize.lg,
                    fullWidth: true,
                    onPressed: () {
                      // Profile is no longer a bottom tab (moved into the
                      // hamburger drawer — see root_shell.dart) — land on
                      // Home, then push Profile on top of it.
                      Navigator.of(context).popUntil((route) => route.isFirst);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
