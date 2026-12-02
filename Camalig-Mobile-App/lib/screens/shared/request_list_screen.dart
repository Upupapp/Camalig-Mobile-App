import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../models/catalog_item.dart';
import '../../models/request_filters.dart';
import '../../models/resident_record.dart';
import '../../models/service_request.dart';
import '../../services/api_client.dart';
import '../../services/requests_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/tulong_status.dart';
import '../../widgets/active_filter_chip.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/filter_bottom_sheet.dart';
import '../../widgets/live_refresh.dart';
import '../../widgets/new_request_fab.dart';
import '../../widgets/resident_record_tile.dart';
import '../../widgets/segmented_tabs.dart';
import '../../widgets/status_chip.dart';
import '../home/root_shell.dart';
import '../sakuna/report_incident_screen.dart';
import 'request_detail_screen.dart';
import 'service_catalog_screen.dart';
import '../../theme/app_typography.dart';
import '../../utils/date_text.dart';
import '../../widgets/camalig_art.dart';

import '../../l10n/tr.dart';
import '../../models/access_level.dart';
import '../../services/citizen_session_service.dart';
import '../profile/profile_screen.dart';
import '../tulong/certificates_screen.dart';
// This screen's own FAB-clearance constants — not navbar geometry. Pair
// with `MediaQuery.paddingOf(context).bottom`, which RootShell's
// `extendBody: true` keeps in sync with whatever the bottom nav bar
// actually renders (see widgets/camalig_curved_navbar.dart), so this
// screen never needs to know the bar's own height, just how much extra
// breathing room its own floating elements want on top of that.
const double _kFloatingElementGap = 16.0;
const double _kFloatingActionButtonHeight = 56.0; // Material's standard extended-FAB footprint.

/// Shared list+tracker screen used by both Dokyu (Document Requests) and
/// Tulong (Assistance Requests) — same shape as the Web Admin's
/// document-requests.blade.php / assistance-requests.blade.php (All /
/// Active / Done tabs, reference number, type, status), plus search,
/// filtering (Type, Status, Date, Sort — behind a "Filter" button so the
/// main screen stays clean, per the filtering spec), active filter chips,
/// and sharing the currently filtered results via the device's native
/// share sheet. One implementation parameterized by [category]/[catalog]
/// rather than two near-identical screens, per the "reuse before
/// duplicating" rule this project follows throughout its own component
/// library.
///
/// No Barangay/LGU scope filter anymore -- GET /citizen/requests' own list
/// shape doesn't include `office` at all (production-readiness programme,
/// 2026-09-25; only the per-request detail fetch does), so there was never
/// real data here to filter or badge by. Dropped rather than left showing
/// a blank office line and an always-wrong "LGU" badge on every card.
class RequestListScreen extends StatefulWidget {
  final ServiceCategory category;
  final String title;
  final String subtitle;
  final List<CatalogItem> catalog;
  final Color accent;
  final IconData icon;

  /// Opened on top of another screen (Incident Reports, from Sakuna) rather
  /// than as a tab: it shows a back arrow, not the side menu. With the menu
  /// there was no way back and no navbar (Camalig bugs QA, 2026-10-06).
  final bool pushed;

  const RequestListScreen({
    super.key,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.catalog,
    required this.accent,
    required this.icon,
    this.pushed = false,
  });

  @override
  State<RequestListScreen> createState() => _RequestListScreenState();
}

class _RequestListScreenState extends State<RequestListScreen> {
  int _tab = 0; // 0 = active, 1 = done
  RequestFilters _filters = const RequestFilters();

  Future<void> _openFilters(List<ServiceRequest> categoryRequests) async {
    final typeOptions = categoryRequests.map((r) => r.typeName).toSet().toList()..sort();
    final statusOptions = categoryRequests.map((r) => r.status).toSet().toList()..sort();
    final result = await showModalBottomSheet<RequestFilters>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FilterBottomSheet(
        initial: _filters,
        typeOptions: typeOptions,
        statusOptions: statusOptions,
        accent: widget.accent,
      ),
    );
    if (result != null && mounted) setState(() => _filters = result);
  }

  Future<void> _shareFilteredResults(List<ServiceRequest> visible) async {
    if (visible.isEmpty) return;
    final lines = <String>[
      '${widget.title} — ${_filters.isActive ? "Filtered Results" : "My Requests"} (${visible.length})',
      '',
      for (final r in visible.take(20)) '• ${r.typeName} — ${r.status} (${r.referenceNumber})',
      if (visible.length > 20) '…and ${visible.length - 20} more',
    ];
    await SharePlus.instance.share(ShareParams(text: lines.join('\n'), subject: '${widget.title} — Camalig'));
  }

  // Each list was read once, when its tab was first opened, and had no
  // pull-to-refresh: a request filed on the website meanwhile never showed
  // (Camalig bugs QA item 10, seen on the emulator). Pulling down re-reads it.
  Future<void> _reload() async {
    final service = context.read<RequestsService>();
    try {
      await (widget.category == ServiceCategory.sakunaIncident
          ? service.loadIncidents()
          : Future.wait([service.loadRequests(), service.loadRecords()]));
    } on ApiException catch (e) {
      if (mounted) AppDialogs.toast(context, e.message(), success: false);
    }
  }

  /// Live updates (2026-11-15): the list follows the server while it shows
  /// (a tab selected, a page on top), read again quietly - Dokyu and Tulong
  /// when requests change, the incident reports when Sakuna does.
  Future<void> _refreshLive(Set<String> _) {
    final service = context.read<RequestsService>();
    if (widget.category == ServiceCategory.sakunaIncident) return service.loadIncidents();
    // The office's records never get in the way: a failure there keeps them.
    return Future.wait([service.refreshRequests(), service.refreshRecords().catchError((Object _) {})]);
  }

  @override
  Widget build(BuildContext context) => LiveRefresh(
    topics: widget.category == ServiceCategory.sakunaIncident ? const {'sakuna'} : const {'requests'},
    onChange: _refreshLive,
    child: _buildList(context),
  );

  Widget _buildList(BuildContext context) {
    // An incident is reported by any signed-in resident; a Dokyu or Tulong
    // request needs a Verified account (the server's ACCOUNT_NOT_VERIFIED).
    final canFile = widget.category == ServiceCategory.sakunaIncident ||
        context.watch<CitizenSessionService>().accessLevel == AccessLevel.verified;
    final requests = context.watch<RequestsService>();
    final categoryRequests = requests.byCategory(widget.category);
    final activeAll = categoryRequests.where((r) => !RequestStatusView(r.status).isDone).toList();
    final doneAll = categoryRequests.where((r) => RequestStatusView(r.status).isDone).toList();
    final tabSource = _tab == 0 ? activeAll : doneAll;
    final visible = _filters.apply(tabSource);
    // What the office recorded for them (2026-10-13), under their own
    // requests: finished ones under Done, any still open under Active. The
    // filters are about their own requests, so a filtered list leaves these out.
    final office = requests.officeRecords(widget.category);
    final officeActive = office.where((r) => !RequestStatusView(r.status).isDone).toList();
    final officeDone = office.where((r) => RequestStatusView(r.status).isDone).toList();
    final officeShown = _filters.isActive ? const <ResidentRecord>[] : (_tab == 0 ? officeActive : officeDone);

    return Scaffold(
      // Clear as a tab, over RootShell's GlassBackdrop; solid when pushed as
      // its own page, so the page beneath never shows through a transition.
      backgroundColor: widget.pushed ? null : AppColors.clear,
      appBar: AppBar(
        // As a tab: the menu (the shell's side menu). Pushed as its own page:
        // the automatic back arrow.
        leading: widget.pushed ? null : const ShellMenuButton(),
        title: Text(widget.title),
        actions: const [AlertsAction()],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
            child: Text(widget.subtitle, style: const TextStyle(fontSize: AppTextSize.label, color: AppColors.textMuted)),
          ),
        ),
      ),
      // This Scaffold is nested inside RootShell's own (which owns the
      // floating navbar via `bottomNavigationBar` + `extendBody: true`) —
      // it has no bottomNavigationBar of its own, so a plain
      // `floatingActionButton` would use Scaffold's default endFloat
      // margin measured from the *true* screen edge, landing it behind
      // the navbar. Padding it by the inherited navbar-height MediaQuery
      // inset (see _kFloatingElementGap's doc comment above) plus a
      // visual gap keeps it clearly above the bar, staying correct across
      // screen sizes/safe-area insets since neither value is hardcoded.
      // Filing waits for a Verified account; the requests already filed and
      // Papeles show before that, as on the website.
      floatingActionButton: !canFile ? null : Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + _kFloatingElementGap),
        child: NewRequestFab(
          accent: widget.accent,
          // An incident is reported, not requested (flow guide 2026-11-13,
          // MDRRMO bug 9): the website's own words for the button.
          label: widget.category == ServiceCategory.sakunaIncident ? tr('Report an Incident') : tr('New Request'),
          // Dokyu and Tulong's RequestListScreen instances are both mounted
          // at once (RootShell's IndexedStack), so the FAB's default hero tag
          // — shared by every FloatingActionButton unless overridden — would
          // collide the moment both are reachable in the same route subtree.
          heroTag: widget.category,
          // An incident is reported on one form that asks what is happening
          // (as on the website); Dokyu and Tulong pick a service first.
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => widget.category == ServiceCategory.sakunaIncident
                  ? ReportIncidentScreen(accent: widget.accent)
                  : ServiceCatalogScreen(
                      category: widget.category,
                      title: widget.title,
                      catalog: widget.catalog,
                      accent: widget.accent,
                    ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          if (!canFile)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
              child: _ApprovalNotice(service: widget.category == ServiceCategory.tulong ? 'Tulong' : 'Dokyu'),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xs),
            child: SegmentedTabs(
              labels: ['${tr('Active')} (${activeAll.length + officeActive.length})', '${tr('Done')} (${doneAll.length + officeDone.length})'],
              selectedIndex: _tab,
              onChanged: (i) => setState(() => _tab = i),
              accent: widget.accent,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 0),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openFilters(categoryRequests),
                    icon: Icon(
                      Icons.tune_rounded,
                      size: 16,
                      color: _filters.isActive ? widget.accent : AppColors.slate600,
                    ),
                    label: Text(
                      _filters.isActive ? '${tr('Filter')} (${_filters.activeCount})' : tr('Filter'),
                      style: TextStyle(
                        color: _filters.isActive ? widget.accent : AppColors.slate700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: _filters.isActive ? widget.accent : AppColors.slate200),
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                IconButton(
                  onPressed: visible.isEmpty ? null : () => _shareFilteredResults(visible),
                  icon: const Icon(Icons.ios_share_rounded),
                  tooltip: tr('Share results'),
                  style: IconButton.styleFrom(
                    side: const BorderSide(color: AppColors.slate200),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                  ),
                ),
              ],
            ),
          ),
          if (_filters.isActive) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 0),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          if (_filters.search.trim().isNotEmpty)
                            ActiveFilterChip(
                              label: '"${_filters.search.trim()}"',
                              accent: widget.accent,
                              onRemove: () => setState(() => _filters = _filters.copyWith(search: '')),
                            ),
                          if (_filters.typeName != null)
                            ActiveFilterChip(
                              label: _filters.typeName!,
                              accent: widget.accent,
                              onRemove: () => setState(() => _filters = _filters.copyWith(clearTypeName: true)),
                            ),
                          if (_filters.status != null)
                            ActiveFilterChip(
                              label: _filters.status!,
                              accent: widget.accent,
                              onRemove: () => setState(() => _filters = _filters.copyWith(clearStatus: true)),
                            ),
                          if (_filters.dateRange != null)
                            ActiveFilterChip(
                              label: tr('Date range'),
                              accent: widget.accent,
                              onRemove: () => setState(() => _filters = _filters.copyWith(clearDateRange: true)),
                            ),
                        ],
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _filters = const RequestFilters()),
                    child: Text(tr('Clear All')),
                  ),
                ],
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 0),
            // A Wrap, not a Row: on a narrow phone the certificates link
            // drops under the count instead of overflowing it. Full width,
            // so the count stays on the left (a Wrap shrinks to its content).
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${visible.length + officeShown.length} ${visible.length + officeShown.length == 1 ? tr('result') : tr('results')}',
                    style: const TextStyle(fontSize: AppTextSize.label, color: AppColors.textMuted, fontWeight: FontWeight.w500),
                  ),
                  // Certificates live on the Tulong page, as on the website
                  // ("Aking mga sertipiko", owner 2026-11-05): sessions' and
                  // events' alike.
                  if (widget.category == ServiceCategory.tulong)
                    TextButton.icon(
                      key: const Key('tulong_my_certificates'),
                      onPressed: () =>
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CertificatesScreen())),
                      icon: Icon(Icons.workspace_premium_outlined, size: AppSizes.iconSm, color: widget.accent),
                      label: Text(
                        tr('My certificates'),
                        style: TextStyle(color: widget.accent, fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _reload,
              child: visible.isEmpty && officeShown.isEmpty
                  ? _EmptyStateArea(
                      icon: widget.icon,
                      title: _filters.isActive
                          ? tr('No requests match your current filters.')
                          : widget.category == ServiceCategory.sakunaIncident && _tab == 0
                              ? tr('You have not reported an incident yet.')
                              : (_tab == 0 ? tr('No active requests') : tr('No completed requests yet')),
                      description: _filters.isActive || widget.category == ServiceCategory.sakunaIncident
                          ? null
                          : (_tab == 0 ? tr('Tap "New Request" to get started.') : null),
                      action: _filters.isActive
                          ? OutlinedButton(
                              onPressed: () => setState(() => _filters = const RequestFilters()),
                              child: Text(tr('Clear Filters')),
                            )
                          : null,
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      // Scrolled to the end, the last card clears the navbar
                      // and the New Request button, as the empty state does:
                      // 48 dp left its Track row under the bar (QA 2026-11-18).
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        MediaQuery.paddingOf(context).bottom +
                            _kFloatingElementGap +
                            _kFloatingActionButtonHeight +
                            _kFloatingElementGap,
                      ),
                      itemCount: visible.length + (officeShown.isEmpty ? 0 : officeShown.length + 1),
                      itemBuilder: (context, i) {
                        if (i < visible.length) return _RequestTile(request: visible[i], accent: widget.accent);
                        if (i == visible.length) return _OfficeHeader(first: visible.isEmpty);
                        return ResidentRecordTile(record: officeShown[i - visible.length - 1]);
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The "no requests yet" / "no results match your filters" state, biased
/// upward so it clears the floating New Request button and the navbar
/// beneath it — shared by Dokyu and Tulong through RequestListScreen, so
/// fixing the positioning here keeps both consistent automatically.
///
/// Reserves `MediaQuery.paddingOf(context).bottom` (RootShell's
/// `extendBody: true` publishes this as exactly the navbar's rendered
/// height) plus the FAB's own footprint and a couple of visual gaps below
/// the centered content — the same clearance math the FAB's own position
/// already uses (see RequestListScreen's `floatingActionButton`), so both
/// stay in sync if that ever changes.
///
/// Uses `ConstrainedBox(minHeight: ...)` + `SingleChildScrollView` (not a
/// plain `Padding` + `Center`) specifically so short screens degrade by
/// becoming scrollable instead of the reserved bottom padding silently
/// eating all the available room and pushing the content past the FAB
/// anyway — every part of the empty state stays reachable regardless of
/// screen height.
class _EmptyStateArea extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? description;
  final Widget? action;

  const _EmptyStateArea({required this.icon, required this.title, this.description, this.action});

  @override
  Widget build(BuildContext context) {
    final bottomReserve =
        MediaQuery.paddingOf(context).bottom +
        _kFloatingElementGap +
        _kFloatingActionButtonHeight +
        _kFloatingElementGap;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          // Always scrollable, so pull-to-refresh works on an empty list too.
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                EmptyState(icon: icon, title: title, description: description, action: action),
                SizedBox(height: bottomReserve),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Above the office's records in a Dokyu or Tulong list.
class _OfficeHeader extends StatelessWidget {
  const _OfficeHeader({required this.first});

  /// Nothing of their own above it: no gap to keep.
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: first ? 0 : AppSpacing.md, bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('From the office'),
            style: const TextStyle(fontSize: AppTextSize.helper, fontWeight: FontWeight.w700, color: AppColors.navy900),
          ),
          const SizedBox(height: 2),
          Text(
            tr('Recorded for you before you had an account, or at the office counter. Tap one to see it.'),
            style: const TextStyle(fontSize: AppTextSize.label, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  final ServiceRequest request;
  final Color accent;
  const _RequestTile({required this.request, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.itemGap),
      child: AppCard(
        onTap: () =>
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => RequestDetailScreen(requestId: request.id))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                RequestClayIcon(request.category),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    request.typeName,
                    style: const TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w700, color: AppColors.navy900),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                // Capped, not Flexible: next to the Expanded title a Flexible
                // split the row 50/50, so a service name wrapped beside space
                // a short badge never used. The cap (StatusChip wraps its own
                // text inside it) still keeps a long label plus a long service
                // name from overflowing a narrow card.
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.4),
                  child: StatusChip.request(request.status, small: true, label: request.statusLabel),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              request.referenceNumber,
              style: const TextStyle(
                fontSize: AppTextSize.label,
                color: AppColors.textMuted,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            // The purpose filed, as the website's list shows it.
            if (request.category != ServiceCategory.sakunaIncident && request.purpose.isNotEmpty)
              Text(
                request.purpose,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: AppTextSize.label, color: AppColors.textMuted),
              ),
            const Divider(height: AppSpacing.xl),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Flexible: a spaceBetween Row sizes each child to its own
                // natural width — on a narrow phone "Submitted M/D/YYYY"
                // plus "Track >" can together exceed the card width (a
                // pre-existing overflow this task's new demo-seeded
                // requests newly exposed, since Dokyu/Tulong are no longer
                // always empty at narrow widths). Same fix pattern as
                // PostActionButton's own label elsewhere in this app.
                Flexible(
                  child: Text(
                    '${tr('Submitted on')} ${shortDate(request.submittedAt)}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: AppTextSize.fine, color: AppColors.textMuted),
                  ),
                ),
                Row(
                  children: [
                    Text(
                      tr('Track'),
                      style: TextStyle(fontSize: AppTextSize.label, fontWeight: FontWeight.w600, color: accent),
                    ),
                    Icon(Icons.chevron_right_rounded, size: 15, color: accent),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

}


/// The website's approval notice (components/citizen/approval-notice): a
/// resident sees their requests and Papeles, and files once verified.
class _ApprovalNotice extends StatelessWidget {
  final String service;
  const _ApprovalNotice({required this.service});

  @override
  Widget build(BuildContext context) {
    final status = context.watch<CitizenSessionService>().account?.status;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.orange50,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.orange500.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.hourglass_top_rounded, size: 18, color: AppColors.orange700),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [tr('Your account is waiting for approval'), ?status].join(' · '),
                  style: AppTypography.labelStrong.copyWith(color: AppColors.orange700),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${tr('You can file a')} $service ${tr('request once the LGU has checked your valid ID and verified your account. You will be notified when that is done.')}',
                  style: AppTypography.helper.copyWith(color: AppColors.slate700),
                ),
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 44)),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileScreen())),
                  child: Text(tr('View my account')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
