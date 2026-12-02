import '../../utils/barangay_name.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/api_client.dart';
import '../../services/barangay_service.dart';
import '../../services/citizen_session_service.dart';
import '../../services/json_read.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/phone_dial.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/subpage_chrome.dart';
import 'barangay_profile_screen.dart';

import '../../l10n/tr.dart';
/// The Government Directory: municipal offices (public GET /directory,
/// CommunicationsController::directory) and barangays (public GET
/// /barangays, CatalogController::barangays), the same two sources the
/// website's citizen/directory.blade.php reads.
///
/// Until 2026-09-28 mobile showed the offices only, dropped each office's
/// position and email, and had no search; the barangay halls (the office a
/// resident deals with most) were missing entirely. Since 2026-10-15 a
/// barangay opens its profile - history and officials - as on the website.
class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({super.key});

  static Future<List<_Office>> _loadOffices() async {
    final res = await api.get('/directory');
    return JsonRead.rows(res.list, (m) {
      final name = JsonRead.nonEmpty(m['office']) ?? JsonRead.nonEmpty(m['name']);
      if (name == null) return null;
      return _Office(
        name: name,
        head: JsonRead.nonEmpty(m['official_name']),
        position: JsonRead.nonEmpty(m['position']),
        contact: JsonRead.nonEmpty(m['contact']),
        email: JsonRead.nonEmpty(m['email']),
      );
    });
  }

  /// The barangays half may fail on its own (null) without taking the
  /// offices with it.
  static Future<_DirectoryData> _load() async {
    final offices = _loadOffices();
    final barangays = BarangayService.load(
      refresh: true,
    ).then<List<BarangayInfo>?>((b) => b).catchError((Object _) => null);
    return (offices: await offices, barangays: await barangays);
  }

  @override
  State<DirectoryScreen> createState() => _DirectoryScreenState();
}

/// The tab and the search live here: the search sits in the header, above
/// the list the loader fills.
class _DirectoryScreenState extends State<DirectoryScreen> {
  int _tab = 0;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CamaligAppBar(
        title: 'Government Directory',
        bottom: _SearchPill(
          hint: _tab == 0 ? 'Search offices or officials' : 'Search barangays or captains',
          onChanged: (v) => setState(() => _query = v),
        ),
      ),
      body: AsyncStateView<_DirectoryData>(
        loader: DirectoryScreen._load,
        builder: (context, data, reload) => _DirectoryBody(
          data: data,
          reload: reload,
          tab: _tab,
          query: _query,
          onTab: (i) => setState(() => _tab = i),
        ),
      ),
    );
  }
}

/// The search field in the header: a dark frosted pill, white text.
class _SearchPill extends StatelessWidget implements PreferredSizeWidget {
  const _SearchPill({required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Size get preferredSize => const Size.fromHeight(AppSizes.buttonHeightLg + AppSpacing.md);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.sm),
      child: Container(
        height: AppSizes.buttonHeightLg,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        decoration: ShapeDecoration(
          color: AppColors.navy950.withValues(alpha: 0.55),
          shape: StadiumBorder(side: BorderSide(color: AppColors.surface.withValues(alpha: 0.25))),
        ),
        child: Row(
          children: [
            const Icon(Icons.search_rounded, size: AppSizes.iconBase, color: AppColors.surface),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextField(
                onChanged: onChanged,
                cursorColor: AppColors.surface,
                style: AppTypography.bodyText.copyWith(color: AppColors.surface),
                decoration: InputDecoration.collapsed(
                  hintText: hint,
                  hintStyle: AppTypography.bodyText.copyWith(color: AppColors.brand200),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

typedef _DirectoryData = ({List<_Office> offices, List<BarangayInfo>? barangays});

class _Office {
  const _Office({required this.name, this.head, this.position, this.contact, this.email});

  final String name;
  final String? head;
  final String? position;
  final String? contact;
  final String? email;

  bool matches(String q) => [name, head, position].any((s) => s != null && s.toLowerCase().contains(q));
}

class _DirectoryBody extends StatelessWidget {
  const _DirectoryBody({
    required this.data,
    required this.reload,
    required this.tab,
    required this.query,
    required this.onTab,
  });

  final _DirectoryData data;
  final VoidCallback reload;
  final int tab;
  final String query;
  final ValueChanged<int> onTab;

  @override
  Widget build(BuildContext context) {
    final q = query.trim().toLowerCase();
    final mine = context.watch<CitizenSessionService>().account?.barangay;
    final offices = [
      for (final o in data.offices)
        if (q.isEmpty || o.matches(q)) o,
    ];
    final barangays = data.barangays;
    final shownBarangays = [
      for (final b in barangays ?? const <BarangayInfo>[])
        if (q.isEmpty || b.matches(q)) b,
    ];
    final myBarangay = q.isEmpty ? shownBarangays.where((b) => b.name == mine).firstOrNull : null;

    return RefreshIndicator(
      onRefresh: () async => reload(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenGutter,
          AppSpacing.md,
          AppSpacing.screenGutter,
          AppSpacing.scrollEnd,
        ),
        children: [
          _UnderlineTabs(labels: ['Offices', tr('Barangays')], selectedIndex: tab, onChanged: onTab),
          const SizedBox(height: AppSpacing.lg),
          if (tab == 0) ...[
            if (offices.isEmpty)
              _Note(q.isEmpty ? 'No offices listed yet.' : 'No office matches "$query".')
            else
              MenuGroupCard(children: [for (final o in offices) _OfficeTile(office: o)]),
          ] else if (barangays == null)
            _Note('Barangays could not be loaded. Pull down to try again.')
          else ...[
            if (myBarangay != null) ...[
              const _GroupLabel('Your barangay'),
              _BarangayTile(barangay: myBarangay, highlighted: true),
              const SizedBox(height: AppSpacing.sectionGap),
              _GroupLabel(tr('All barangays')),
            ],
            if (shownBarangays.isEmpty)
              _Note(q.isEmpty ? 'No barangays listed yet.' : 'No barangay matches "$query".')
            else
              MenuGroupCard(
                children: [
                  for (final b in shownBarangays)
                    if (b != myBarangay) _BarangayTile(barangay: b),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
    child: Text(text, textAlign: TextAlign.center, style: AppTypography.helper),
  );
}

/// A group's small label ("Your barangay"), in the eyebrow's grey, and
/// marked as a heading.
class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpacing.xs, 0, AppSpacing.xs, AppSpacing.sm),
    child: Semantics(header: true, child: Text(text, style: AppTypography.eyebrow)),
  );
}

/// Text tabs underlined in gold (the redesign's tab style).
class _UnderlineTabs extends StatelessWidget {
  const _UnderlineTabs({required this.labels, required this.selectedIndex, required this.onChanged});

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.slate200))),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.xl),
            Semantics(
              selected: i == selectedIndex,
              child: InkWell(
                onTap: () => onChanged(i),
                child: Container(
                  constraints: const BoxConstraints(minHeight: AppSizes.minTouchTarget),
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: i == selectedIndex ? AppColors.gold500 : AppColors.clear, width: 3),
                    ),
                  ),
                  child: Text(
                    labels[i],
                    style: AppTypography.bodyText.copyWith(
                      fontWeight: i == selectedIndex ? FontWeight.w700 : FontWeight.w600,
                      color: i == selectedIndex ? AppColors.navy900 : AppColors.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One office, a row of the offices' card.
class _OfficeTile extends StatelessWidget {
  const _OfficeTile({required this.office});

  final _Office office;

  @override
  Widget build(BuildContext context) {
    final who = [?office.head, ?office.position].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      child: Row(
        children: [
          const ColorTile(icon: Icons.account_balance_rounded, colors: TileColors.pine, size: 40),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  office.name,
                  style: AppTypography.bodyText.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                if (who.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(who, style: AppTypography.labelText.copyWith(fontWeight: FontWeight.w400, color: AppColors.textMuted)),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          _ContactButtons(label: office.name, contact: office.contact, email: office.email, strongCall: true),
        ],
      ),
    );
  }
}

/// A barangay: a row of the barangays' card, or, for the resident's own,
/// a deep green card of its own.
class _BarangayTile extends StatelessWidget {
  const _BarangayTile({required this.barangay, this.highlighted = false});

  final BarangayInfo barangay;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final sub = AppTypography.labelText.copyWith(
      fontWeight: FontWeight.w400,
      color: highlighted ? AppColors.brand200 : AppColors.textMuted,
    );
    final card = Row(
      children: [
        BarangaySeal(
          url: barangay.sealUrl,
          size: highlighted ? 44 : 42,
          fallback: Container(
            width: highlighted ? 44 : 42,
            height: highlighted ? 44 : 42,
            decoration: BoxDecoration(
              color: highlighted ? AppColors.gold400 : AppColors.brand50,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              highlighted ? Icons.location_on_rounded : Icons.holiday_village_outlined,
              size: highlighted ? 22 : 18,
              color: highlighted ? AppColors.navy900 : AppColors.brand600,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                brgyLabel(barangay.name),
                style: AppTypography.bodyText.copyWith(
                  fontWeight: FontWeight.w700,
                  color: highlighted ? AppColors.surface : AppColors.textPrimary,
                ),
              ),
              if (barangay.captain != null) ...[
                const SizedBox(height: 2),
                Text('Punong Barangay: ${barangay.captain}', style: sub),
              ],
              if (barangay.secretary != null) Text('Secretary: ${barangay.secretary}', style: sub),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        _ContactButtons(label: barangayLong(barangay.name), contact: barangay.contact, onDark: highlighted),
      ],
    );
    void open() => Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => BarangayProfileScreen(barangay: barangay)));
    return Semantics(
      button: true,
      hint: 'Opens the barangay profile',
      child: highlighted
          ? DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.xl),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.navy700, AppColors.navy900],
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.navy900.withValues(alpha: 0.5),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                    spreadRadius: -10,
                  ),
                ],
              ),
              child: Material(
                color: AppColors.clear,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: open,
                  child: Padding(padding: const EdgeInsets.all(AppSpacing.lg), child: card),
                ),
              ),
            )
          : InkWell(
              onTap: open,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                child: card,
              ),
            ),
    );
  }
}

/// Call and email as full 44pt targets. The call button used to be a 16pt
/// icon in an 8pt ring (about 32pt), and email was never offered.
class _ContactButtons extends StatelessWidget {
  const _ContactButtons({required this.label, this.contact, this.email, this.strongCall = false, this.onDark = false});

  final String label;
  final String? contact;
  final String? email;

  /// Call as the filled sage button (the offices' rows).
  final bool strongCall;

  /// On the deep green of the resident's own barangay.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final call = dialUri(contact);
    final mail = email == null ? null : Uri(scheme: 'mailto', path: email);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (mail != null)
          IconButton(
            tooltip: 'Email $label',
            onPressed: () => launchUrl(mail),
            style: IconButton.styleFrom(
              backgroundColor: onDark ? AppColors.surface.withValues(alpha: 0.16) : AppColors.brand50,
              minimumSize: const Size.square(AppSizes.minTouchTarget),
            ),
            icon: Icon(
              Icons.mail_outline_rounded,
              size: AppSizes.iconBase,
              color: onDark ? AppColors.gold300 : AppColors.brand600,
            ),
          ),
        if (mail != null && call != null) const SizedBox(width: AppSpacing.xs),
        if (call != null)
          IconButton(
            tooltip: 'Call $label',
            onPressed: () => launchUrl(call),
            style: IconButton.styleFrom(
              backgroundColor: onDark
                  ? AppColors.surface.withValues(alpha: 0.16)
                  : strongCall
                  ? AppColors.brand500
                  : AppColors.brand50,
              minimumSize: const Size.square(AppSizes.minTouchTarget),
            ),
            icon: Icon(
              Icons.call_rounded,
              size: AppSizes.iconBase,
              color: onDark
                  ? AppColors.gold300
                  : strongCall
                  ? AppColors.surface
                  : AppColors.brand600,
            ),
          ),
      ],
    );
  }
}
