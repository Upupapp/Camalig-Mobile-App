import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../legal/privacy_policy_screen.dart';
import '../legal/terms_screen.dart';
import 'change_password_screen.dart';
import 'data_requests_screen.dart';
import '../../services/message_language.dart';
import '../../services/notification_preferences_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/app_version.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/app_card.dart';
import '../../widgets/subpage_chrome.dart';
import '../../theme/app_typography.dart';

import '../../l10n/tr.dart';
/// Basic account preferences. Kept intentionally small — matches what a
/// citizen actually needs, not a copy of the Web Admin's admin-facing
/// Settings module (General/Branding/Audit Logs are admin-only concerns
/// and must never appear on mobile, per Section 6 of the alignment doc).
///
/// Notifications are the citizen's real preferences on the server
/// (GET/PUT /citizen/notification-preferences). This screen used to show a
/// Push and an Email switch and a Filipino/English choice that were plain
/// widget state: none of them was sent anywhere or read by anything, and all
/// three reset every time the screen opened. The app has no push service and
/// no translations, so those controls are gone rather than faked.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  List<NotificationPreference>? _preferences;
  String? _loadError;
  final Set<String> _saving = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final preferences = await NotificationPreferencesService.fetch();
      if (mounted) setState(() => _preferences = preferences);
    } on ApiException catch (e) {
      if (mounted) setState(() => _loadError = e.message());
    }
  }

  Future<void> _change(NotificationPreference updated) async {
    final before = _preferences!;
    setState(() {
      _saving.add(updated.category);
      _preferences = [for (final p in before) p.category == updated.category ? updated : p];
    });
    try {
      final stored = await NotificationPreferencesService.save(updated);
      if (!mounted) return;
      setState(() {
        if (stored.isNotEmpty) _preferences = stored;
        _saving.remove(updated.category);
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _preferences = before;
        _saving.remove(updated.category);
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message())));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CamaligAppBar(title: tr('Settings'), subtitle: tr('Notifications, language and your account')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.xxxl),
        children: [
          SectionEyebrow(tr('Notifications')),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Updates always appear in the app. Choose which ones also reach you by text message or email. '
                  'Texts go only to a verified mobile number, and emails only to a verified email address.',
                  style: AppTypography.helper,
                ),
                if (_preferences != null && !NotificationPreferencesService.smsAvailable) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const _GoldNotice(
                    'Text messages are coming soon. Until then, updates you chose to get by text are sent by email.',
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(padding: EdgeInsets.zero, child: _preferencesBody()),
          // The whole app, as the website's Settings > Language: its screens
          // (in the website's wording) and the LGU's messages.
          SectionEyebrow(tr('Language')),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr('Choose the language used across the app. Where the app has no Filipino yet, it shows the English.'),
                  style: AppTypography.helper,
                ),
                const SizedBox(height: AppSpacing.md),
                ValueListenableBuilder<bool>(
                  valueListenable: MessageLanguage.filipino,
                  builder: (context, filipino, _) => _LanguageSwitch(
                    filipino: filipino,
                    onChanged: (fil) => MessageLanguage.set(filipino: fil),
                  ),
                ),
              ],
            ),
          ),
          const SectionEyebrow('Account & Privacy'),
          MenuGroupCard(
            children: [
              _LinkTile(
                icon: Icons.lock_rounded,
                colors: TileColors.forest,
                label: tr('Change Password'),
                open: () => const ChangePasswordScreen(),
              ),
              _LinkTile(
                icon: Icons.description_rounded,
                colors: TileColors.copper,
                label: tr('My Data Requests'),
                open: () => const DataRequestsScreen(),
              ),
              _LinkTile(
                icon: Icons.privacy_tip_rounded,
                colors: TileColors.slate,
                label: tr('Privacy Policy'),
                open: () => const PrivacyPolicyScreen(),
              ),
              _LinkTile(
                icon: Icons.gavel_rounded,
                colors: TileColors.slate,
                label: 'Terms and Conditions',
                open: () => const TermsScreen(),
              ),
            ],
          ),
          const SectionEyebrow('About'),
          AppCard(
            child: Row(
              children: [
                const ColorTile(icon: Icons.landscape_rounded, colors: TileColors.forest, size: 48, radius: AppRadius.full),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Camalig Mobile',
                        style: AppTypography.bodyText.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      const Text('Version $appVersion', style: AppTypography.labelText),
                      const SizedBox(height: AppSpacing.xs),
                      const Text('Municipality of Camalig, Albay — Region V (Bicol Region)', style: AppTypography.labelText),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _preferencesBody() {
    final preferences = _preferences;
    if (preferences == null && _loadError == null) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (preferences == null) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_loadError!, style: AppTypography.helper.copyWith(color: AppColors.danger)),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton(onPressed: _load, child: Text(tr('Try Again'))),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < preferences.length; i++) ...[
          if (i > 0) const Divider(height: 1, indent: AppSpacing.lg, endIndent: AppSpacing.lg),
          _PreferenceRow(
            preference: preferences[i],
            saving: _saving.contains(preferences[i].category),
            onChanged: _change,
          ),
        ],
      ],
    );
  }
}

class _PreferenceRow extends StatelessWidget {
  const _PreferenceRow({required this.preference, required this.saving, required this.onChanged});

  final NotificationPreference preference;
  final bool saving;
  final ValueChanged<NotificationPreference> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The server's own Filipino label when Filipino is chosen.
          Text(
            MessageLanguage.pick(fil: preference.labelFil, en: preference.labelEn) ?? preference.labelEn,
            style: const TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              _ChannelChip(
                label: NotificationPreferencesService.smsAvailable ? 'Text (SMS)' : 'Text (SMS): coming soon',
                selected: preference.sms,
                onSelected: saving || !NotificationPreferencesService.smsAvailable
                    ? null
                    : (v) => onChanged(preference.copyWith(sms: v)),
              ),
              _ChannelChip(
                label: 'Email',
                selected: preference.email,
                onSelected: saving ? null : (v) => onChanged(preference.copyWith(email: v)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChannelChip extends StatelessWidget {
  const _ChannelChip({required this.label, required this.selected, required this.onSelected});

  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: true,
      // Gold means "on" (2026-10 design); the check mark says it again.
      checkmarkColor: AppColors.navy950,
      selectedColor: AppColors.gold400,
      labelStyle: TextStyle(
        fontSize: AppTextSize.helper,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
        color: selected ? AppColors.navy950 : AppColors.slate600,
      ),
      side: BorderSide(color: selected ? AppColors.gold500 : AppColors.slate200),
      // Chips draw at 32pt; the padded tap target keeps them at 48.
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({required this.icon, required this.colors, required this.label, required this.open});

  final IconData icon;
  final TileColors colors;
  final String label;
  final Widget Function() open;

  @override
  Widget build(BuildContext context) {
    return MenuGroupRow(
      icon: icon,
      colors: colors,
      label: label,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => open())),
    );
  }
}

/// A soft gold note inside a card (the SMS notice).
class _GoldNotice extends StatelessWidget {
  const _GoldNotice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(color: AppColors.gold50, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: AppSizes.iconSm, color: AppColors.gold700),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(text, style: AppTypography.labelText.copyWith(color: AppColors.gold700, fontWeight: FontWeight.w400))),
        ],
      ),
    );
  }
}

/// English | Filipino as a pill well, the chosen one filled navy.
class _LanguageSwitch extends StatelessWidget {
  const _LanguageSwitch({required this.filipino, required this.onChanged});

  final bool filipino;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.slate100,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Row(
        children: [
          Expanded(child: _LanguageOption(label: 'English', selected: !filipino, onTap: () => onChanged(false))),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: _LanguageOption(label: 'Filipino', selected: filipino, onTap: () => onChanged(true))),
        ],
      ),
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.navy900 : AppColors.clear,
        borderRadius: BorderRadius.circular(AppRadius.full),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.full),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSizes.minTouchTarget),
            child: Center(
              child: Text(
                label,
                style: AppTypography.bodyText.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? AppColors.surface : AppColors.slate600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
