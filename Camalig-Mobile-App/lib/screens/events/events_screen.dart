import '../../utils/barangay_name.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/announcement.dart';
import '../../services/citizen_session_service.dart';
import '../../services/api_client.dart';
import '../../services/json_read.dart';
import '../../widgets/event_card.dart';
import '../../widgets/async_state_view.dart';
import '../home/root_shell.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/app_card.dart';
import '../../widgets/camalig_art.dart';

import '../../l10n/tr.dart';

/// Events — previously a segmented sub-tab inside Balita
/// (`BalitaScreen`'s `_EventsList`), promoted to its own bottom-nav
/// destination now that the navbar is Home / Balita / + / Events /
/// Emergency. Events stay deliberately distinct from the Balita social
/// feed: no like/comment/share affordances, just clear date/time/location
/// scanability and a tappable card that opens the full poster.
///
/// Real data now (GET /events, production-readiness programme,
/// 2026-09-25) instead of `MockCatalog.events` — see
/// [EventItem.fromApi]'s own doc comment for why a real event never has a
/// poster image, unlike the bundled artwork the old mock events shipped.
class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Clear, over RootShell's GlassBackdrop: the glass cards show its colour.
      backgroundColor: AppColors.clear,
      appBar: AppBar(leading: const ShellMenuButton(), title: Text(tr('Events')), actions: const [AlertsAction()]),
      body: AsyncStateView<List<EventItem>>(
        // Live (2026-11-15): the server counts events under Balita.
        liveTopics: const {'balita'},
        loader: () async {
          // Two reads, not one (QA 2026-11-18): the server lists events
          // oldest first and the history only grows, so the first 500 rows
          // would one day hold no upcoming event at all. What is not over
          // yet comes from `upcoming=1`; Past and the Calendar's earlier
          // months from the last year. One in both (today's, still on) is
          // listed once, by its key. The server's list of what is not over
          // is taken whole: one that just ended on the server's clock but not
          // yet on a phone whose clock is behind is in neither list as the
          // phone counts it, and used to vanish from every tab meanwhile.
          final now = DateTime.now();
          final day = DateFormat('yyyy-MM-dd');
          final reads = await Future.wait([
            api.getAllPages('/events', query: {'upcoming': 1, 'per_page': 100}, maxPages: 5),
            api.getAllPages(
              '/events',
              query: {'from': day.format(DateTime(now.year - 1, now.month, now.day)), 'to': day.format(now), 'per_page': 100},
              maxPages: 5,
            ),
          ]);
          // A row with no key (none should come) keeps the phone's own rule.
          final coming = JsonRead.rows(reads[0], EventItem.fromApi).where((e) => e.key != null || !e.isPast(now)).toList();
          final listed = {for (final e in coming) ?e.key};
          return EventItem.inCalendarOrder(
            [
              ...coming,
              ...JsonRead.rows(reads[1], EventItem.fromApi).where((e) => e.key == null ? e.isPast(now) : !listed.contains(e.key)),
            ].where((e) => e.title.isNotEmpty),
          );
        },
        builder: (context, events, reload) => _EventsBody(events: events, reload: reload),
      ),
    );
  }
}

/// PAAIPE's events list (Upupapp/PAAIPE-Mobile-APP `EventsView`): an
/// Upcoming / Past pill switch, then that period's cards. Past events used
/// to follow the upcoming ones on one list with nothing saying they were
/// over, so a finished clean-up drive read like the next thing on the
/// calendar.
class _EventsBody extends StatefulWidget {
  const _EventsBody({required this.events, required this.reload});

  final List<EventItem> events;
  final VoidCallback reload;

  @override
  State<_EventsBody> createState() => _EventsBodyState();
}

enum _Period { upcoming, past, calendar }

class _EventsBodyState extends State<_EventsBody> {
  _Period _period = _Period.upcoming;

  /// Only the resident's own barangay's events, as the website's "Barangay
  /// only" shows them: the municipality-wide ones were kept in the app and
  /// not on the website (parity check, 2026-10-26).
  bool _mine = false;

  @override
  Widget build(BuildContext context) {
    // To the minute: an event is past once its end time has gone by
    // (EventItem.isPast), not only from the next day.
    final now = DateTime.now();
    final home = context.watch<CitizenSessionService>().account?.barangay;
    final events = [
      for (final e in widget.events)
        if (!_mine || (e.barangay != null && e.barangay == home)) e,
    ];
    final list = [
      for (final e in events)
        if (e.isPast(now) == (_period == _Period.past)) e,
    ];
    final mineLabel = home == null ? null : '${brgyLabel(home)} only';
    // 2026-12-02 redesign: one slim white row under the app bar - the three
    // periods as underlined tabs, and "my barangay only" as a pin at its end
    // - that stays put while the events scroll.
    final header = Material(
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.lg, right: AppSpacing.xs),
            child: Row(
              children: [
                // Scrolls sideways rather than overflow on a narrow phone
                // or at a large text size.
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final p in _Period.values)
                          _PeriodTab(
                            label: switch (p) {
                              _Period.upcoming => 'Upcoming',
                              _Period.past => 'Past',
                              _Period.calendar => 'Calendar',
                            },
                            selected: _period == p,
                            onTap: () => setState(() => _period = p),
                          ),
                      ],
                    ),
                  ),
                ),
                if (mineLabel != null)
                  Semantics(
                    toggled: _mine,
                    child: IconButton(
                      tooltip: mineLabel,
                      onPressed: () => setState(() => _mine = !_mine),
                      style: IconButton.styleFrom(
                        backgroundColor: _mine ? AppColors.navy900 : AppColors.surface,
                        side: BorderSide(color: _mine ? AppColors.navy900 : AppColors.slate200),
                      ),
                      icon: Icon(Icons.place_rounded, size: AppSizes.iconBase, color: _mine ? AppColors.gold400 : AppColors.brand600),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.slate200),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => widget.reload(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                // The barangay filter, said in words while it is on, with
                // a way to clear it.
                if (_mine && mineLabel != null) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: InputChip(
                      label: Text(mineLabel),
                      labelStyle: AppTypography.labelText.copyWith(color: AppColors.surface),
                      backgroundColor: AppColors.navy900,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      deleteIcon: const Icon(Icons.close_rounded, size: AppSizes.iconSm, color: AppColors.surface),
                      deleteButtonTooltipMessage: 'Show all barangays',
                      onDeleted: () => setState(() => _mine = false),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (_period == _Period.calendar)
                  _MonthCalendar(events: events)
                else if (list.isEmpty)
                  EmptyState(
                    glyph: ClayGlyph.calendar,
                    title: 'No ${_period == _Period.upcoming ? 'upcoming' : 'past'} events right now.',
                    description: 'Municipal and barangay events appear here as they are announced.',
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl, horizontal: AppSpacing.lg),
                  )
                else
                  for (var i = 0; i < list.length; i++) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.itemGap),
                    EventCard(event: list[i]),
                  ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The events as a month (parity with the website's events calendar,
/// 2026-10-15): a dot on each day that has one; a tapped day lists them.
class _MonthCalendar extends StatefulWidget {
  const _MonthCalendar({required this.events});

  final List<EventItem> events;

  @override
  State<_MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<_MonthCalendar> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late DateTime _day = DateUtils.dateOnly(DateTime.now());

  List<EventItem> _on(DateTime day) => [
    for (final e in widget.events)
      if (e.startsAt != null && DateUtils.isSameDay(e.startsAt, day)) e,
  ];

  void _shift(int months) => setState(() {
    _month = DateTime(_month.year, _month.month + months);
    _day = _month;
  });

  String _dayLabel(DateTime day, int count) {
    final events = count == 0 ? 'no events' : (count == 1 ? '1 event' : '$count events');
    return '${DateFormat('MMMM d').format(day)}, $events';
  }

  @override
  Widget build(BuildContext context) {
    final first = _month;
    final days = DateUtils.getDaysInMonth(first.year, first.month);
    final lead = first.weekday % 7; // Sunday first
    final today = DateUtils.dateOnly(DateTime.now());
    final dayEvents = _on(_day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(tooltip: 'Previous month', onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left_rounded)),
                  Expanded(
                    child: Text(DateFormat('MMMM yyyy').format(first), textAlign: TextAlign.center, style: AppTypography.cardHeading),
                  ),
                  IconButton(tooltip: 'Next month', onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right_rounded)),
                ],
              ),
              Row(
                children: [
                  for (final d in const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'])
                    Expanded(
                      child: Text(d, textAlign: TextAlign.center, style: AppTypography.fine),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                  for (var d = 1; d <= days; d++) _dayCell(DateTime(first.year, first.month, d), today),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(DateFormat('EEEE, MMMM d').format(_day), style: AppTypography.subsectionLabel),
        const SizedBox(height: AppSpacing.sm),
        if (dayEvents.isEmpty)
          Text('No events on this day.', style: AppTypography.helper)
        else
          for (var i = 0; i < dayEvents.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.itemGap),
            EventCard(event: dayEvents[i]),
          ],
      ],
    );
  }

  Widget _dayCell(DateTime day, DateTime today) {
    final count = _on(day).length;
    final picked = DateUtils.isSameDay(day, _day);
    final isToday = DateUtils.isSameDay(day, today);
    return Semantics(
      button: true,
      selected: picked,
      label: _dayLabel(day, count),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => setState(() => _day = day),
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: picked ? AppColors.navy900 : null,
            border: isToday && !picked ? Border.all(color: AppColors.brand400) : null,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${day.day}',
                style: AppTypography.helper.copyWith(
                  color: picked ? AppColors.surface : AppColors.textPrimary,
                  fontWeight: count > 0 ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: count == 0 ? AppColors.clear : (picked ? AppColors.gold400 : AppColors.brand500),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One period tab (2026-12-02 redesign): plain text, underlined in gold and
/// bold when chosen, so the choice shows in more than colour. 44 pt tall.
class _PeriodTab extends StatelessWidget {
  const _PeriodTab({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSizes.minTouchTarget),
          margin: const EdgeInsets.only(right: AppSpacing.xl),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: selected ? AppColors.gold500 : AppColors.clear, width: 3)),
          ),
          child: Text(
            label,
            style: AppTypography.bodyText.copyWith(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? AppColors.textPrimary : AppColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
