import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/announcement.dart';
import '../../models/citizen_account.dart';
import '../../models/request_milestones.dart';
import '../../models/service_request.dart';
import '../../services/api_client.dart';
import '../../services/balita_service.dart';
import '../../services/json_read.dart';
import '../../services/notifications_service.dart';
import '../../services/citizen_session_service.dart';
import '../../services/requests_service.dart';
import '../../services/resident_profile_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_shadows.dart';
import '../../theme/app_spacing.dart';
import '../../theme/tulong_status.dart';
import '../../theme/app_typography.dart';
import '../../utils/ambient_motion.dart';
import '../../utils/app_image.dart';
import '../../utils/barangay_name.dart';
import '../../utils/demo_resident_photo.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/camalig_art.dart';
import '../../widgets/event_card.dart';
import '../../utils/banner_memory.dart';
import '../../widgets/occasion_greeting_popup.dart';
import '../../widgets/home_welcome_banner.dart';
import '../../widgets/live_banners.dart';
import '../../widgets/live_refresh.dart';
import '../../widgets/sakuna_alerts_ui.dart';
import '../../widgets/resident_profile_status_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/service_launcher_menu.dart';
import '../../widgets/status_chip.dart';
import '../auth/login_screen.dart';
import '../auth/register_screen.dart';
import '../balita/balita_post_screen.dart';
import '../directory/directory_screen.dart';
import '../shared/documents_uploaded_screen.dart';
import '../shared/my_requests_screen.dart';
import '../profile/resident_profile/resident_profile_overview_screen.dart';
import 'root_shell.dart';
import '../../models/access_level.dart';
import '../../services/mock_catalog.dart';
import '../../widgets/access_guard.dart';
import '../shared/service_search_screen.dart';

import '../../l10n/tr.dart';
/// Mirrors citizen/dashboard.blade.php in what it shows: navy hero with
/// greeting + barangay identity, quick actions, stat tiles, active-requests
/// preview, the latest LGU announcements, upcoming events preview. Laid out
/// to the 2026-10 design refresh. Renders a reduced Guest variant
/// (Section 6) when no account is signed in — Balita/Events previews stay
/// visible (public content), account-specific sections (stat tiles,
/// Resident Profile status, Active Requests) don't.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _scrollController = ScrollController();

  // Fetched once per session-entry (RootShell keeps this screen alive via
  // IndexedStack) -- a plain Future, not AsyncStateView, since this is a
  // small teaser tucked inside a much larger dashboard: a fetch failure
  // here should just show nothing,
  // never a full-screen error/retry state that blocks everything else on
  // Home (see sakuna_screen.dart's own doc comment on this exact class of
  // mistake).
  //
  // Fetched again when the app comes back to the foreground (owner,
  // 2026-11-06): an app left open all day kept showing events that had
  // ended. [_shownEvents] keeps the last list on screen while it reloads.
  late Future<List<EventItem>> _eventsFuture = _loadEvents();
  List<EventItem> _shownEvents = const [];

  /// The banners staff publish to the dashboard; nothing shows when none
  /// are live or the list cannot be read.
  late Future<List<LiveBanner>> _bannersFuture = LiveBanner.load();

  /// [quiet]: a live refresh's, which throws on a failure so the events
  /// already shown stay.
  Future<List<EventItem>> _loadEvents({bool quiet = false}) async {
    try {
      // From today, as the website asks (parity check, 2026-10-22): the
      // server lists events oldest first, so without it 20 past events
      // filled the page and nothing upcoming was left. More than the two it
      // shows, since the server's order is not calendar order.
      final now = DateTime.now();
      final from =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      // `upcoming=1` (2026-11-06): the server leaves out events whose end
      // time has passed today; `from` stays for an older server.
      final res = await api.get('/events', query: {'from': from, 'upcoming': 1, 'per_page': 20});
      final events = EventItem.inCalendarOrder(JsonRead.rows(res.list, EventItem.fromApi).where((e) => e.title.isNotEmpty));
      // Upcoming only: under an "Upcoming Events" heading, a past event
      // (which calendar order puts after the upcoming ones) must not fill a
      // slot when fewer than two are coming up.
      final at = DateTime.now();
      return events.where((e) => !e.isPast(at)).toList();
    } on ApiException {
      // Caught, not rethrown: this teaser has no retry affordance of its
      // own (see the class-level doc comment), so a failure here should
      // read as "nothing to preview right now," not an error the rest of
      // Home has to account for.
      if (quiet) rethrow;
      return const [];
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The Resident Profile card shows what the barangay decided, not what
    // this phone last knew (live test 2026-10-07, BUG-9).
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncResidentProfile());
    // The opening pop-ups, after the first real frame (the standard safe
    // point to open a dialog from initState): this is the first frame after
    // signing in, or after the opening animation for someone already signed
    // in. Offered once per launch or sign-in - the session keeps that, not
    // this State, so Home being built again (a sign-in from guest mode, the
    // shell rebuilt) never asks the server twice (2026-10-21).
    //
    // First the server's occasion pop-up, when one is due - a fiesta, a
    // holiday, the resident's birthday (the server's since 2026-10-21; the
    // phone no longer works the birthday out for a pop-up). Then the welcome
    // poster, so the two never stack. A resident who followed the pop-up to
    // its post is on that page now: the poster waits for next time instead
    // of opening over it.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !context.read<CitizenSessionService>().takeLaunchPopups()) return;
      final account = context.read<CitizenSessionService>().account;
      final wentOn = await OccasionGreetingPopup.showIfAny(context, account);
      if (!mounted || wentOn) return;
      // A demo build shows the welcome poster at every launch and sign-in
      // (owner, 2026-12-02): it is part of what a demonstration shows, and
      // once per phone meant it was gone after the first run.
      if (demoBuild) {
        HomeWelcomeBanner.show(context);
        return;
      }
      BannerMemory.showOnce(HomeWelcomeBanner.assetPath, () {
        if (mounted) HomeWelcomeBanner.show(context);
      });
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncResidentProfile();
      _refreshEvents();
    }
  }

  void _refreshEvents() {
    if (!mounted) return;
    // A block, not an arrow: an arrow returns the Future, which setState
    // refuses.
    setState(() {
      _eventsFuture = _loadEvents();
    });
  }

  /// GET /citizen/resident-profile. Offline, the card keeps what it shows.
  Future<void> _syncResidentProfile() async {
    if (!mounted) return;
    final account = context.read<CitizenSessionService>().account;
    if (account == null) return;
    try {
      await context.read<ResidentProfileService>().sync(account);
    } on ApiException {
      // The status on file stands until the next try.
    }
  }

  /// Live updates (2026-11-15): what moved on the server is read again,
  /// quietly, while Home shows - the request counts and Active Requests, the
  /// latest Balita with the banners and upcoming events (`balita` covers
  /// all three), and the Resident Profile card. The alerts card follows
  /// `sakuna` itself, and the bell `notifications` (RootShell).
  Future<void> _refreshLive(Set<String> moved) async {
    final signedIn = context.read<CitizenSessionService>().account != null;
    final requests = context.read<RequestsService>();
    final balita = context.read<BalitaService?>();
    await Future.wait([
      if (moved.contains('requests') && signedIn) requests.refreshRequests(),
      if (moved.contains('balita')) ...[?balita?.refreshFeed(), _refreshEventsQuietly(), _refreshBannersQuietly()],
      if (moved.contains('residents')) _syncResidentProfile(),
    ]);
  }

  Future<void> _refreshEventsQuietly() async {
    final events = await _loadEvents(quiet: true);
    if (!mounted) return;
    setState(() {
      _eventsFuture = Future.value(events);
    });
  }

  Future<void> _refreshBannersQuietly() async {
    final banners = await LiveBanner.fetch();
    if (!mounted) return;
    setState(() {
      _bannersFuture = Future.value(banners);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LiveRefresh(
    topics: const {'requests', 'balita', 'residents'},
    onChange: _refreshLive,
    child: _buildHome(context),
  );

  Widget _buildHome(BuildContext context) {
    final session = context.watch<CitizenSessionService>();
    final account = session.account;
    final requests = context.watch<RequestsService>();
    // Dokyu and Tulong only, as View all (MyRequestsScreen) lists them:
    // Sakuna incident reports join RequestsService.all once Incident Reports
    // has loaded, and a tap here would open them on the Tulong tab.
    final activeRequests = requests.all
        .where((r) => r.category != ServiceCategory.sakunaIncident && !RequestStatusView(r.status).isDone)
        .toList()
      ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    final residentProfile = account != null ? context.watch<ResidentProfileService>().profileFor(account) : null;
    final updates = _latestUpdates(context);

    // The request figures, shown on the Active Requests card's band.
    final overview = account == null
        ? null
        : _OverviewStrip(
            figures: [
              _OverviewFigure(
                label: tr('Dokyu Requests'),
                value: '${requests.byCategory(ServiceCategory.dokyu).length}',
                onTap: () => RootShell.openService(context, ServiceLauncherTarget.dokyu),
              ),
              _OverviewFigure(
                label: tr('Tulong Requests'),
                value: '${requests.byCategory(ServiceCategory.tulong).length}',
                onTap: () => RootShell.openService(context, ServiceLauncherTarget.tulong),
              ),
              _OverviewFigure(
                label: tr('Active Requests'),
                value: '${activeRequests.length}',
              ),
              _OverviewFigure(
                // "Account Details", not "Profile Complete": the server's
                // profile_completeness, the same figure as the Resident
                // Profile card and the website (one rule since 20 Nov).
                label: tr('Account Details'),
                value: '${account.profileCompleteness}%',
                progress: account.profileCompleteness / 100,
              ),
            ],
          );

    // 2026-10 refresh: a full-bleed navy hero under the status bar (light
    // icons over it), a quick-actions card riding its lower edge, then the
    // dashboard on the light page. No SafeArea: the hero pads itself below
    // the status bar, and RootShell's floating navbar is cleared by the
    // list's own bottom padding (see the note on it below).
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Stack(
          children: [
            // The soft colour wash the frosted panels blur (2026-10 design).
            const Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: SoftBackdropPainter()))),
            RefreshIndicator(
          // It only waited half a second: the counts and Active Requests
          // stayed as loaded at start-up (Camalig bugs QA item 10, seen on
          // the emulator). Pulling down now re-reads requests and the bell.
          onRefresh: () async {
            try {
              await Future.wait([
                context.read<RequestsService>().loadRequests(),
                context.read<NotificationsService>().loadServer(),
              ]);
            } on ApiException catch (e) {
              if (context.mounted) AppDialogs.toast(context, e.message(), success: false);
            }
          },
          child: ListView(
            controller: _scrollController,
            // Bottom clearance for the floating navbar, transparent rather
            // than SafeArea's opaque inset (see RequestListScreen).
            padding: const EdgeInsets.only(bottom: AppSpacing.page),
            children: [
              _Hero(account: account, scrollController: _scrollController),
              // The shortcuts strip rides up over the hero's lower edge.
              Transform.translate(
                offset: const Offset(0, -_Hero.overlap),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  child: _QuickActions(signedIn: account != null),
                ),
              ),
              // Shifted up by the same amount, so the overlap leaves no gap.
              Transform.translate(
                offset: const Offset(0, -_Hero.overlap + AppSpacing.xl),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 2026-12-02 redesign, in order of what a resident
                      // checks: alerts in force, the banners staff publish
                      // (seen without scrolling), their own requests, the
                      // Resident Profile, the news, then the events.
                      ActiveAlertsCard(onOpen: () => RootShell.jumpTo(context, 3)),
                      // The banners staff publish; the municipal card when
                      // none are live, so the slot is never empty.
                      FutureBuilder<List<LiveBanner>>(
                        future: _bannersFuture,
                        builder: (context, snapshot) {
                          final banners = snapshot.data ?? const <LiveBanner>[];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sectionGap),
                            child: banners.isEmpty ? const _PromoCard() : LiveBannersStrip(banners: banners),
                          );
                        },
                      ),
                      if (account != null) ...[
                        SectionHeader(
                          title: tr('Active Requests'),
                          actionLabel: activeRequests.isNotEmpty ? tr('View all') : null,
                          // Track Requests lists Dokyu and Tulong together: View all
                          // opened Dokyu even when the active request was Tulong
                          // (2026-11-13).
                          onAction: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyRequestsScreen())),
                        ),
                        _RequestsCard(
                          overview: overview!,
                          rows: [
                            if (activeRequests.isEmpty)
                              const _NoActiveRequests()
                            else
                              ...activeRequests.take(3).map((r) => _RequestPreviewTile(request: r)),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.itemGap),
                        ResidentProfileStatusCard(
                          profile: residentProfile!,
                          percent: account.profileCompleteness,
                          onTap: () => Navigator.of(
                            context,
                          ).push(MaterialPageRoute(builder: (_) => const ResidentProfileOverviewScreen())),
                        ),
                        const SizedBox(height: AppSpacing.sectionGap),
                      ],
                      // The two newest LGU announcements; the whole feed stays
                      // on the Balita tab.
                      if (updates.isNotEmpty) ...[
                        SectionHeader(
                          title: tr('Latest Updates'),
                          actionLabel: tr('View all'),
                          onAction: () => RootShell.jumpTo(context, 1),
                        ),
                        _UpdatesCard(posts: updates),
                        const SizedBox(height: AppSpacing.sectionGap),
                      ],
                      SectionHeader(
                        title: tr('Upcoming Events'),
                        actionLabel: tr('View all'),
                        onAction: () => RootShell.jumpTo(context, 2), // Events — see RootShell's 4-tab index space
                      ),
                      FutureBuilder<List<EventItem>>(
                        future: _eventsFuture,
                        builder: (context, snapshot) {
                          if (snapshot.hasData) _shownEvents = snapshot.data!;
                          // Checked again on every build, so one that ends
                          // while Home is open drops off at the next redraw.
                          final now = DateTime.now();
                          final events = _shownEvents.where((e) => !e.isPast(now)).take(3).toList();
                          if (events.isEmpty) return const SizedBox.shrink();
                          // A row swiped sideways (2026-12-02 redesign), not a
                          // tall list; every card is built, none lazily.
                          return SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            clipBehavior: Clip.none,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (var i = 0; i < events.length; i++) ...[
                                  if (i > 0) const SizedBox(width: AppSpacing.itemGap),
                                  SizedBox(
                                    width: events.length == 1 ? MediaQuery.sizeOf(context).width - 2 * AppSpacing.lg : 260,
                                    child: EventCard(event: events[i], compact: true),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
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

/// The two newest LGU announcements from the Balita feed RootShell loads.
/// Empty where no feed is provided (a Home shown on its own).
List<Announcement> _latestUpdates(BuildContext context) {
  try {
    return context.watch<BalitaService>().posts.take(2).toList();
  } on ProviderNotFoundException {
    return const [];
  }
}

/// The hero (2026-12-02 redesign, approved on the design canvas): a Camalig
/// landscape after the welcome photos - Mayon at dusk, a tree line, palms and
/// rice fields - under the masthead, the day, the greeting and the barangay on
/// the left and the resident's photo in a gold ring on the right. The
/// shortcuts strip rides over its lower edge.
class _Hero extends StatelessWidget {
  final CitizenAccount? account;
  final ScrollController scrollController;
  const _Hero({required this.account, required this.scrollController});

  /// How far the shortcuts strip rides up over the hero.
  static const double overlap = 60;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        const Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _HeroLandscapePainter()))),
        Padding(
          padding: EdgeInsets.fromLTRB(AppSpacing.lg, top + AppSpacing.sm, AppSpacing.lg, overlap + AppSpacing.xxxl),
          child: account != null ? _signedInContent(context, account!) : _guestContent(context),
        ),
      ],
    );
  }

  Widget _frosted({required Widget child}) => ClipOval(
    child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.surface.withValues(alpha: 0.24), AppColors.surface.withValues(alpha: 0.08)],
          ),
          border: Border.all(color: AppColors.surface.withValues(alpha: 0.30)),
        ),
        child: child,
      ),
    ),
  );

  Widget _menuButton() => Builder(
    builder: (context) => _frosted(
      child: IconButton(
        tooltip: tr('Menu'),
        onPressed: () => RootShell.openDrawer(context),
        icon: const Icon(Icons.menu_rounded, color: AppColors.surface, size: 22),
      ),
    ),
  );

  // The circle frames the button only; the unread count sits on its rim,
  // outside the clip (see AlertsAction.frame).
  Widget _bell() => AlertsAction(
    color: AppColors.surface,
    edgePadding: false,
    frame: (button) => _frosted(child: button),
  );

  /// Menu, the "Camalig" wordmark centred, the bell.
  Widget _topRow() => Row(
    children: [
      _menuButton(),
      const SizedBox(width: AppSpacing.md),
      const Expanded(child: _Wordmark()),
      const SizedBox(width: AppSpacing.md),
      _bell(),
    ],
  );

  Widget _signedInContent(BuildContext context, CitizenAccount account) {
    final personal = context.watch<ResidentProfileService>().profileFor(account).personal;
    // A photo the LGU has not approved (still waiting, or not approved) is
    // not the resident's photo yet: the phone's copy of it is not shown, as
    // on Profile and Personal Information (QA sweep 2026-11-18).
    final serverPhoto = context.watch<CitizenSessionService>().photo;
    final unapproved = serverPhoto != null && (serverPhoto.isPending || serverPhoto.isRejected);
    final photo = profileImageFor(
      account,
      unapproved ? null : personal,
      approvedUrl: serverPhoto?.approvedUrl,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _topRow(),
        const SizedBox(height: AppSpacing.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _TodayEyebrow(),
                  const SizedBox(height: 2),
                  Text(
                    'Magandang araw, ${account.firstName}',
                    // Wraps, never truncates: on a 390pt phone one line cut
                    // the greeting at "Magandang araw,…" and the name, the
                    // whole point of it, never showed. Lora, the opening's
                    // display face.
                    style: const TextStyle(
                      fontFamily: AppTypography.display,
                      color: AppColors.surface,
                      fontSize: AppTextSize.page,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                  // The barangay under the name (owner, 2026-12-02): on a
                  // row of its own it floated, unrelated to anything.
                  const SizedBox(height: AppSpacing.sm),
                  _Pill(icon: Icons.place_rounded, label: brgyLabel(account.barangay)),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            _PhotoRing(
              photo: photo,
              initials: account.initials,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const _SearchBar(),
      ],
    );
  }

  Widget _guestContent(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _topRow(),
        const SizedBox(height: AppSpacing.xl),
        const _TodayEyebrow(),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${tr('Welcome, Guest')} 👋',
          style: TextStyle(color: AppColors.surface, fontSize: AppTextSize.section, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          tr("You're browsing public content. Sign in or create an account for full access."),
          style: TextStyle(color: AppColors.surface.withValues(alpha: 0.85), fontSize: AppTextSize.helper, height: 1.35),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: tr('Create Account'),
                variant: AppButtonVariant.gold,
                size: AppButtonSize.sm,
                fullWidth: true,
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterScreen())),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppButton(
                label: tr('Sign In'),
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.sm,
                fullWidth: true,
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen())),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const _SearchBar(),
      ],
    );
  }
}

/// "Camalig" in Lora with a gold dot: the hero's masthead.
class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: AppSpacing.sm,
          height: AppSpacing.sm,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.gold400),
        ),
        const SizedBox(width: AppSpacing.sm),
        const Flexible(
          child: Text(
            'Camalig',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTypography.display,
              color: AppColors.surface,
              fontSize: AppTextSize.section,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ],
    );
  }
}

/// Today's date as a gold eyebrow over the greeting ("TUESDAY, DECEMBER 2").
class _TodayEyebrow extends StatelessWidget {
  const _TodayEyebrow();

  @override
  Widget build(BuildContext context) {
    return Text(
      DateFormat('EEEE, MMMM d').format(DateTime.now()).toUpperCase(),
      style: AppTypography.eyebrow.copyWith(color: AppColors.gold300),
    );
  }
}

/// The resident's photo in a faint gold ring that reads as part of the
/// background: a still hairline, a dashed inner ring, a soft glow, and one
/// thicker arc of light that sweeps slowly round (18 s a lap). The sweep is
/// ambient motion, so it stands still under reduce-motion and in tests.
class _PhotoRing extends StatefulWidget {
  const _PhotoRing({required this.photo, required this.initials});

  final ImageProvider? photo;
  final String initials;

  static const double size = 124;
  static const double avatar = 80;

  @override
  State<_PhotoRing> createState() => _PhotoRingState();
}

class _PhotoRingState extends State<_PhotoRing> with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(vsync: this, duration: const Duration(seconds: 18));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AmbientMotion.of(context)) {
      if (!_sweep.isAnimating) _sweep.repeat();
    } else {
      _sweep.stop();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    return SizedBox(
      width: _PhotoRing.size,
      height: _PhotoRing.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _RingPainter(_sweep)),
            ),
          ),
          Container(
            width: _PhotoRing.avatar,
            height: _PhotoRing.avatar,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.gold200, AppColors.gold500, AppColors.gold600],
              ),
              boxShadow: [BoxShadow(color: AppColors.navy950.withValues(alpha: 0.45), blurRadius: 24, offset: const Offset(0, 10), spreadRadius: -6)],
            ),
            child: CircleAvatar(
              backgroundColor: AppColors.navy700,
              backgroundImage: photo,
              onBackgroundImageError: photo != null ? (error, stackTrace) {} : null,
              child: photo == null
                  ? Text(
                      widget.initials,
                      style: const TextStyle(color: AppColors.surface, fontWeight: FontWeight.w700, fontSize: AppTextSize.card),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.sweep) : super(repaint: sweep);

  final Animation<double> sweep;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;

    // The glow: a slight warmth behind the photo.
    canvas.drawCircle(
      c,
      r + 12,
      Paint()
        ..shader = RadialGradient(
          colors: [AppColors.gold400.withValues(alpha: 0.12), AppColors.gold400.withValues(alpha: 0.04), AppColors.gold400.withValues(alpha: 0)],
          stops: const [0, 0.45, 0.7],
        ).createShader(Rect.fromCircle(center: c, radius: r + 12)),
    );
    // The still hairline.
    canvas.drawCircle(
      c,
      r - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppColors.gold300.withValues(alpha: 0.16),
    );
    // The dashed inner ring.
    final inner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppColors.surface.withValues(alpha: 0.07);
    const dashes = 48;
    final innerRect = Rect.fromCircle(center: c, radius: r - 13);
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(innerRect, i * 2 * math.pi / dashes, math.pi / dashes, false, inner);
    }
    // The sweep: one thicker arc of light travelling round the line.
    final rect = Rect.fromCircle(center: c, radius: r - 2);
    final turn = sweep.value * 2 * math.pi;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(turn);
    canvas.translate(-c.dx, -c.dy);
    canvas.drawArc(
      rect,
      200 * math.pi / 180,
      160 * math.pi / 180,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: 200 * math.pi / 180,
          endAngle: 360 * math.pi / 180,
          colors: [
            AppColors.gold300.withValues(alpha: 0),
            AppColors.gold200.withValues(alpha: 0.5),
            AppColors.gold500.withValues(alpha: 0.5),
          ],
          stops: const [0, 0.6, 1],
        ).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.sweep != sweep;
}

/// The hero's ground (2026-12-02 redesign), after the welcome photos: a deep
/// forest sky warming toward the bottom, a golden glow behind the photo,
/// Mayon faint in the distance with haze at its foot, far hills, two rows of
/// tree canopy with sunlit tops, a palm at each edge, and rice-field terraces
/// running into the page under a gold hairline. Drawn on a 390 x 420 design
/// anchored to the bottom edge, so a taller hero only shows more sky.
class _HeroLandscapePainter extends CustomPainter {
  const _HeroLandscapePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final s = w / 390;
    Offset p(double x, double y) => Offset(x * s, h - (420 - y) * s);

    // Sky.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.navy950, AppColors.navy900, AppColors.navy700],
          stops: [0, 0.5, 1],
        ).createShader(Offset.zero & size),
    );
    // Golden glow behind the photo.
    final sun = p(300, 215);
    canvas.drawCircle(
      sun,
      150 * s,
      Paint()
        ..shader = RadialGradient(colors: [AppColors.gold400.withValues(alpha: 0.26), AppColors.gold400.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: sun, radius: 150 * s)),
    );

    // Mayon, faint behind the photo.
    final mayon = Path()
      ..moveTo(p(30, 330).dx, p(30, 330).dy)
      ..cubicTo(p(130, 302).dx, p(130, 302).dy, p(214, 226).dx, p(214, 226).dy, p(262, 182).dx, p(262, 182).dy)
      ..quadraticBezierTo(p(276, 170).dx, p(276, 170).dy, p(290, 182).dx, p(290, 182).dy)
      ..cubicTo(p(338, 226).dx, p(338, 226).dy, p(422, 302).dx, p(422, 302).dy, p(520, 330).dx, p(520, 330).dy)
      ..close();
    final mayonBounds = mayon.getBounds();
    canvas.drawPath(
      mayon,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.brand700.withValues(alpha: 0.75), AppColors.navy800.withValues(alpha: 0.75)],
        ).createShader(mayonBounds),
    );
    canvas.drawPath(
      Path()
        ..moveTo(p(262, 182).dx, p(262, 182).dy)
        ..quadraticBezierTo(p(276, 170).dx, p(276, 170).dy, p(290, 182).dx, p(290, 182).dy)
        ..lineTo(p(284, 190).dx, p(284, 190).dy)
        ..lineTo(p(276, 184).dx, p(276, 184).dy)
        ..lineTo(p(268, 191).dx, p(268, 191).dy)
        ..close(),
      Paint()..color = AppColors.brand200.withValues(alpha: 0.35),
    );
    // Haze at the foot of the mountain.
    final haze = Rect.fromPoints(p(0, 240), p(390, 340));
    canvas.drawRect(
      haze,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.brand300.withValues(alpha: 0), AppColors.brand300.withValues(alpha: 0.22)],
        ).createShader(haze),
    );

    // Far hills.
    canvas.drawPath(
      Path()
        ..moveTo(p(0, 300).dx, p(0, 300).dy)
        ..cubicTo(p(60, 282).dx, p(60, 282).dy, p(120, 294).dx, p(120, 294).dy, p(180, 286).dx, p(180, 286).dy)
        ..cubicTo(p(250, 276).dx, p(250, 276).dy, p(320, 292).dx, p(320, 292).dy, p(390, 280).dx, p(390, 280).dy)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = AppColors.navy700,
    );

    void trees(List<(double, double, double)> crowns, Color color) {
      final paint = Paint()..color = color;
      for (final (x, y, r) in crowns) {
        canvas.drawCircle(p(x, y), r * s, paint);
      }
    }

    // Back canopy, front canopy, sunlit tops.
    trees(const [
      (8, 304, 22), (44, 298, 20), (80, 306, 24), (120, 300, 19), (156, 308, 23), (198, 302, 20),
      (236, 308, 22), (276, 300, 19), (314, 306, 23), (352, 300, 20), (388, 306, 22),
    ], AppColors.navy600);
    trees(const [
      (24, 326, 20), (62, 330, 17), (100, 324, 21), (140, 332, 16), (250, 330, 18), (290, 324, 21),
      (330, 332, 17), (368, 326, 20),
    ], AppColors.brand700);
    trees(const [(18, 318, 8), (94, 316, 9), (284, 316, 9), (362, 318, 8), (150, 298, 7), (308, 298, 7)],
        AppColors.brand500.withValues(alpha: 0.55));

    // Palms.
    final trunk = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = AppColors.navy950.withValues(alpha: 0.85);
    void palm(List<Offset> stem, Offset crown, List<List<Offset>> fronds, double width) {
      canvas.drawPath(
        Path()
          ..moveTo(stem[0].dx, stem[0].dy)
          ..cubicTo(stem[1].dx, stem[1].dy, stem[2].dx, stem[2].dy, crown.dx, crown.dy),
        trunk..strokeWidth = width * s,
      );
      for (final f in fronds) {
        canvas.drawPath(
          Path()
            ..moveTo(crown.dx, crown.dy)
            ..cubicTo(f[0].dx, f[0].dy, f[1].dx, f[1].dy, f[2].dx, f[2].dy),
          trunk..strokeWidth = (width - 0.6) * s,
        );
      }
    }

    palm([p(30, 344), p(32, 316), p(36, 292)], p(44, 272), [
      [p(34, 266), p(24, 268), p(16, 276)],
      [p(40, 262), p(32, 258), p(24, 258)],
      [p(50, 262), p(58, 260), p(68, 262)],
      [p(54, 268), p(62, 272), p(68, 280)],
      [p(44, 262), p(48, 254), p(54, 250)],
    ], 3);
    palm([p(356, 342), p(356, 322), p(360, 304)], p(366, 290), [
      [p(358, 284), p(350, 286), p(344, 292)],
      [p(364, 282), p(358, 278), p(352, 278)],
      [p(372, 282), p(380, 280), p(388, 282)],
      [p(374, 288), p(380, 292), p(384, 298)],
    ], 2.6);

    // Rice fields and their terraces.
    final rice = Path()
      ..moveTo(p(0, 338).dx, p(0, 338).dy)
      ..cubicTo(p(100, 326).dx, p(100, 326).dy, p(260, 348).dx, p(260, 348).dy, p(390, 332).dx, p(390, 332).dy)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      rice,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.brand500, AppColors.brand400],
        ).createShader(rice.getBounds()),
    );
    final terrace = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppColors.brand200.withValues(alpha: 0.3);
    for (final (a, b, c) in const [(350.0, 340.0, 346.0), (362.0, 352.0, 358.0), (374.0, 366.0, 370.0)]) {
      canvas.drawPath(
        Path()
          ..moveTo(p(0, a).dx, p(0, a).dy)
          ..cubicTo(p(120, b).dx, p(120, b).dy, p(250, a + 10).dx, p(250, a + 10).dy, p(390, c).dx, p(390, c).dy),
        terrace,
      );
    }

    // Into the page, under a gold hairline (the 390 x 90 strip at the foot).
    Offset q(double x, double y) => Offset(x * s, h - (90 - y) * s);
    final edge = Path()
      ..moveTo(q(0, 56).dx, q(0, 56).dy)
      ..cubicTo(q(66, 76).dx, q(66, 76).dy, q(120, 68).dx, q(120, 68).dy, q(195, 52).dx, q(195, 52).dy)
      ..cubicTo(q(270, 36).dx, q(270, 36).dy, q(324, 68).dx, q(324, 68).dy, q(390, 50).dx, q(390, 50).dy);
    canvas.drawPath(
      Path.from(edge)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = AppColors.background,
    );
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = AppColors.gold400.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(_HeroLandscapePainter old) => false;
}

/// The frosted search bar in the hero (2026-10 design). Opens Service
/// Search behind the same access guard as the Dokyu and Tulong tabs; the
/// duplicate demo account is sent to RootShell's own prompt instead.
class _SearchBar extends StatelessWidget {
  const _SearchBar();

  void _open(BuildContext context) {
    final session = context.read<CitizenSessionService>();
    if (session.account?.id == MockCatalog.duplicateVerifiedDemoAccount.id) {
      RootShell.openService(context, ServiceLauncherTarget.dokyu);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const AccessGuard(
          required: AccessLevel.verified,
          featureName: 'Service search',
          child: ServiceSearchScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tr('Search services, permits, or documents'),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => _open(context),
        // A darker frosted pill, readable over the landscape's greenery.
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.navy950.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(AppRadius.full),
                border: Border.all(color: AppColors.surface.withValues(alpha: 0.25)),
              ),
              child: Row(
            children: [
              Icon(Icons.search_rounded, color: AppColors.surface.withValues(alpha: 0.9), size: 20),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  tr('Search services, permits, or documents'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.surface.withValues(alpha: 0.85), fontSize: AppTextSize.helper),
                ),
              ),
              Icon(Icons.tune_rounded, color: AppColors.gold300, size: 20),
            ],
          ),
            ),
          ),
        ),
      ),
    );
  }
}


class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Pill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      dark: true,
      blur: 10,
      borderRadius: BorderRadius.circular(AppRadius.full),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs + 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.gold300),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.surface, fontSize: AppTextSize.label, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// How a shortcut's icon moves, as the welcome screen's icons do.
enum _Motion { bob, beat, ping }

/// One shortcut's look: the welcome screen's icon style - a dark tile with a
/// lit hairline and a filled icon - each in its own colour of the palette.
class _ShortcutStyle {
  const _ShortcutStyle(this.icon, this.from, this.to, this.ink, [this.motion = _Motion.bob]);

  final IconData icon;
  final Color from;
  final Color to;
  final Color ink;
  final _Motion motion;
}

/// The four shortcuts under the hero, one compact white strip (2026-12-02
/// redesign: the 2 x 2 cards took too much room). Every request shortcut goes
/// through RootShell.openService, the one gateway that applies access and
/// duplicate-account rules (a Home shortcut once pushed TulongScreen raw and
/// let an unverified citizen past the tab's gate).
class _QuickActions extends StatefulWidget {
  final bool signedIn;
  const _QuickActions({required this.signedIn});

  @override
  State<_QuickActions> createState() => _QuickActionsState();
}

class _QuickActionsState extends State<_QuickActions> with SingleTickerProviderStateMixin {
  /// One clock for the strip's small motions; still under reduce-motion and
  /// in tests (AmbientMotion).
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AmbientMotion.of(context)) {
      if (!_clock.isAnimating) _clock.repeat();
    } else {
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void push(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    // The English in both languages (owner, 2026-10-23): "Bagong
    // Kahilingan sa Dokyu" was too long for a tile.
    final actions = [
      _QuickAction(
        label: 'New Dokyu Request',
        look: _dokyuLook,
        clock: _clock,
        order: 0,
        onTap: () => RootShell.openService(context, ServiceLauncherTarget.dokyu),
      ),
      _QuickAction(
        label: 'New Tulong Request',
        look: _tulongLook,
        clock: _clock,
        order: 1,
        onTap: () => RootShell.openService(context, ServiceLauncherTarget.tulong),
      ),
      if (widget.signedIn) ...[
        _QuickAction(
          label: tr('My Documents'),
          look: const _ShortcutStyle(Icons.folder_rounded, AppColors.brand400, AppColors.brand600, AppColors.surface),
          clock: _clock,
          order: 2,
          onTap: () => push(const DocumentsUploadedScreen()),
        ),
        _QuickAction(
          label: 'Track Requests',
          look: const _ShortcutStyle(Icons.trending_up_rounded, AppColors.gold300, AppColors.gold500, AppColors.navy900),
          clock: _clock,
          order: 3,
          onTap: () => push(const MyRequestsScreen()),
        ),
      ] else ...[
        _QuickAction(
          label: tr('Directory'),
          look: const _ShortcutStyle(Icons.account_balance_rounded, AppColors.navy600, AppColors.navy800, AppColors.brand200),
          clock: _clock,
          order: 2,
          onTap: () => push(const DirectoryScreen()),
        ),
        _QuickAction(
          label: tr('Emergency'),
          look: const _ShortcutStyle(Icons.health_and_safety_rounded, AppColors.rose500, AppColors.rose700, AppColors.surface, _Motion.ping),
          clock: _clock,
          order: 3,
          onTap: () => RootShell.jumpTo(context, 3),
        ),
      ],
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.md, AppSpacing.sm, AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.surface),
        boxShadow: [
          BoxShadow(color: AppColors.navy900.withValues(alpha: 0.20), blurRadius: 30, offset: const Offset(0, 14), spreadRadius: -10),
          BoxShadow(color: AppColors.navy900.withValues(alpha: 0.05), blurRadius: 3, offset: const Offset(0, 1)),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.xs),
            Expanded(child: actions[i]),
          ],
        ],
      ),
    );
  }
}

const _dokyuLook = _ShortcutStyle(Icons.description_rounded, AppColors.navy700, AppColors.navy950, AppColors.gold400);
const _tulongLook = _ShortcutStyle(Icons.favorite_rounded, AppColors.gold600, AppColors.gold700, AppColors.gold200, _Motion.beat);

/// A shortcut's tile: a dark rounded square in its colour, a lit hairline,
/// the sheen of the welcome screen's tiles, and the filled icon.
class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({required this.look, this.size = 52, this.iconSize = 26, this.radius = 16, this.child});

  final _ShortcutStyle look;
  final double size;
  final double iconSize;
  final double radius;

  /// The icon, when it moves; a still icon otherwise.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [look.from, look.to]),
        border: Border.all(color: AppColors.surface.withValues(alpha: 0.16)),
        boxShadow: [BoxShadow(color: AppColors.navy900.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 8), spreadRadius: -6)],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.center,
          colors: [AppColors.surface.withValues(alpha: 0.22), AppColors.surface.withValues(alpha: 0)],
        ),
      ),
      alignment: Alignment.center,
      child: child ?? Icon(look.icon, size: iconSize, color: look.ink),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final String label;
  final _ShortcutStyle look;
  final Animation<double> clock;
  final int order;
  final VoidCallback onTap;
  const _QuickAction({required this.label, required this.look, required this.clock, required this.order, required this.onTap});

  Widget _moving(Widget icon) => AnimatedBuilder(
    animation: clock,
    child: icon,
    builder: (context, child) {
      final t = clock.value;
      switch (look.motion) {
        case _Motion.bob:
          // A gentle bob, each tile a little after the one before it.
          final y = -3 * (0.5 - 0.5 * math.cos(2 * math.pi * ((t + order * 0.18) % 1)));
          return Transform.translate(offset: Offset(0, y), child: child);
        case _Motion.beat:
          // Two quick beats, then rest.
          final k = t < 0.12 ? t / 0.12 : (t < 0.24 ? (0.24 - t) / 0.12 : (t < 0.36 ? (t - 0.24) / 0.12 * 0.7 : (t < 0.48 ? (0.48 - t) / 0.12 * 0.7 : 0)));
          return Transform.scale(scale: 1 + 0.14 * k, child: child);
        case _Motion.ping:
          final k = Curves.easeOut.transform((t * 1.5) % 1);
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              if (clock.isAnimating)
                Transform.scale(
                  scale: 0.9 + 0.8 * k,
                  child: Opacity(
                    opacity: 0.75 * (1 - k),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.gold400, width: 2)),
                    ),
                  ),
                ),
              child!,
            ],
          );
      }
    },
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            children: [
              _ShortcutTile(look: look, child: _moving(Icon(look.icon, size: 26, color: look.ink))),
              const SizedBox(height: AppSpacing.sm),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: AppTextSize.label, fontWeight: FontWeight.w600, color: AppColors.textPrimary, height: 1.25),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The municipal card shown when staff have no banner live, with a gold
/// arrow into the government directory. The painted navy scene holds the
/// headline on the left and blends, through a gradient, into a photo of the
/// the town and Mayon on the right; the gold ribbon sweeps across both.
class _PromoCard extends StatelessWidget {
  const _PromoCard();

  /// Stand-in until the LGU has a licensed photo of its Municipal Hall: Mayon over
  /// the town of Camalig (owner's photo, 2026-12-02, enhanced). Also the sign-in photo.
  static const _townHallPhoto = 'assets/images/camalig_town_hall.jpg';

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tr('A more accessible government for you. Open the Government Directory.'),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DirectoryScreen())),
        child: Container(
          // A floor, not a fixed height: at a large text size the headline
          // takes more lines and the card grows with it.
          constraints: const BoxConstraints(minHeight: 176),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), boxShadow: AppShadows.float),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              const Positioned.fill(
                child: CustomPaint(
                  painter: CamaligScenePainter(focusX: 0.70, sunX: 0.90, sun: 0.24, ground: 0.80, showHall: false),
                ),
              ),
              // The town hall photo on the right 70%, fading in from its
              // left edge so the painted scene flows into it.
              Positioned.fill(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FractionallySizedBox(
                    widthFactor: 0.70,
                    heightFactor: 1,
                    child: ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (bounds) => const LinearGradient(
                        colors: [AppColors.clear, AppColors.navy950],
                        stops: [0, 0.45],
                      ).createShader(bounds),
                      child: Image.asset(
                        _townHallPhoto,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0.1, 0),
                        excludeFromSemantics: true,
                        errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              ),
              // A navy scrim from the left, so the white headline never sits
              // on the pale facade.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.navy950.withValues(alpha: 0.55),
                        AppColors.navy950.withValues(alpha: 0.35),
                        AppColors.navy950.withValues(alpha: 0),
                      ],
                      stops: const [0, 0.48, 0.72],
                    ),
                  ),
                ),
              ),
              // The gold ribbon and ground over everything: the card's sweep
              // runs unbroken from the scene across the photo.
              const Positioned.fill(
                child: CustomPaint(painter: CamaligScenePainter(ground: 0.80, foregroundOnly: true)),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FractionallySizedBox(
                      widthFactor: 0.56,
                      child: Text(
                        tr('A more accessible government for you.'),
                        style: TextStyle(
                          color: AppColors.surface,
                          fontSize: AppTextSize.card,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                          shadows: [Shadow(color: AppColors.navy950, blurRadius: 8)],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(colors: [AppColors.gold300, AppColors.gold500]),
                        boxShadow: [BoxShadow(color: AppColors.gold400.withValues(alpha: 0.5), blurRadius: 14, offset: const Offset(0, 4))],
                      ),
                      child: const Icon(Icons.arrow_forward_rounded, color: AppColors.navy950, size: 22),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


/// "Latest Updates" (2026-12-02 redesign): the two newest posts as rows of
/// one card, each with its first photo (a clay megaphone when it has none),
/// its category and date, the headline and two lines of it.
class _UpdatesCard extends StatelessWidget {
  final List<Announcement> posts;
  const _UpdatesCard({required this.posts});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < posts.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.slate100),
            _UpdateTile(post: posts[i]),
          ],
        ],
      ),
    );
  }
}

class _UpdateTile extends StatelessWidget {
  final Announcement post;
  const _UpdateTile({required this.post});

  /// The first photo of the post, never a video's frame.
  String? get _photo {
    for (final m in post.media) {
      if (!m.isVideo && m.url != null) return m.url;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final lines = post.body.split('\n').where((l) => l.trim().isNotEmpty).toList();
    final title = post.title ?? (lines.isNotEmpty ? lines.first : tr('Announcement'));
    final rest = post.title != null ? lines.where((l) => l.trim() != post.title!.trim()).join(' ') : lines.skip(1).join(' ');
    final photo = _photo;
    const thumb = 64.0;
    const fallback = ClayTile(size: thumb, radius: 14, child: ClayIcon(ClayGlyph.megaphone, size: 38));
    final eyebrow = [
      ?post.category,
      if (post.at != null) DateFormat('MMM d').format(post.at!.toLocal()),
    ].join(' · ');
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => BalitaPostScreen(announcementId: post.remoteId)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (photo != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: appImage(
                  photo,
                  fit: BoxFit.cover,
                  width: thumb,
                  height: thumb,
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, stackTrace) => fallback,
                ),
              )
            else
              fallback,
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (eyebrow.isNotEmpty) ...[
                    Text(eyebrow.toUpperCase(), style: AppTypography.eyebrow.copyWith(color: AppColors.brand600)),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyText.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary, height: 1.3),
                  ),
                  if (rest.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      rest,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.helper.copyWith(color: AppColors.slate600),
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
}

/// Active Requests (2026-12-02 redesign): one card - the request figures on
/// a deep green band, then the active requests as rows (or a way to start
/// one when there are none).
class _RequestsCard extends StatelessWidget {
  final Widget overview;
  final List<Widget> rows;
  const _RequestsCard({required this.overview, required this.rows});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            overview,
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: AppColors.slate100),
              rows[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// The request figures on a deep green band, with hairlines between them.
/// Four across where they fit; two by two on a narrow phone or at a large
/// text size, so a figure never overflows.
class _OverviewStrip extends StatelessWidget {
  final List<_OverviewFigure> figures;
  const _OverviewStrip({required this.figures});

  /// The narrowest a figure's column may be at 1x text.
  static const double _minColumn = 76;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final hairline = AppColors.surface.withValues(alpha: 0.14);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.navy700, AppColors.navy900, AppColors.navy950],
          stops: [0, 0.6, 1],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.md),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final perRow = constraints.maxWidth / figures.length >= _minColumn * scale ? figures.length : 2;
            final rows = <List<_OverviewFigure>>[
              for (var i = 0; i < figures.length; i += perRow) figures.sublist(i, i + perRow > figures.length ? figures.length : i + perRow),
            ];
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var r = 0; r < rows.length; r++) ...[
                  if (r > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm, horizontal: AppSpacing.md),
                      child: Container(height: 1, color: hairline),
                    ),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < rows[r].length; i++) ...[
                          if (i > 0) Container(width: 1, color: hairline),
                          Expanded(child: rows[r][i]),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _OverviewFigure extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onTap;

  /// 0-1: a thin gold bar under the figure (Account Details).
  final double? progress;

  const _OverviewFigure({required this.label, required this.value, this.onTap, this.progress});

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: AppTextSize.section,
                fontWeight: FontWeight.w700,
                color: AppColors.surface,
                height: 1.2,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: AppTextSize.fine, fontWeight: FontWeight.w600, color: AppColors.brand200, height: 1.25),
          ),
          if (progress != null) ...[
            const SizedBox(height: AppSpacing.xs),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.full),
              child: SizedBox(
                width: 44,
                height: 4,
                child: ColoredBox(
                  color: AppColors.navy600,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: progress!.clamp(0.0, 1.0).toDouble(),
                      heightFactor: 1,
                      child: const ColoredBox(color: AppColors.gold500),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return Semantics(
      button: onTap != null,
      label: '$value $label',
      excludeSemantics: true,
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(AppRadius.md), child: content),
            ),
    );
  }
}

/// Active Requests with none active: one short row and a way to start,
/// through the same Dokyu / Tulong choice as the navbar's "+".
class _NoActiveRequests extends StatelessWidget {
  const _NoActiveRequests();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ClayTile(size: 44, radius: 14, child: ClayIcon(ClayGlyph.box, size: 28)),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('No active requests'),
                  style: const TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  tr('Start a Dokyu or Tulong request and track it here.'),
                  style: const TextStyle(fontSize: AppTextSize.label, color: AppColors.textMuted, height: 1.3),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: tr('Start a request'),
                  size: AppButtonSize.sm,
                  onPressed: () => ServiceLauncherMenu.show(
                    context,
                    onSelect: (target) => RootShell.openService(context, target),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One active request, as a row of the card: its service's tile (the same
/// colours as its shortcut), the name and reference, how far along it is,
/// and its status.
class _RequestPreviewTile extends StatelessWidget {
  final ServiceRequest request;
  const _RequestPreviewTile({required this.request});

  /// The steps reached, of the request's forward sequence (the same
  /// sequence and reading as its tracking timeline); 0 when unknown.
  (int, int) _progress() {
    final isTulong = request.category == ServiceCategory.tulong;
    final sequence = isTulong ? TulongStatus.mainSequence : RequestMilestones.sequence;
    var at = sequence.indexOf(isTulong ? TulongStatus.stepFor(request.status) : request.status);
    if (at < 0) {
      for (final e in request.statusHistory) {
        final i = sequence.indexOf(e.status);
        if (i > at) at = i;
      }
    }
    return (at + 1, sequence.length);
  }

  @override
  Widget build(BuildContext context) {
    final isDokyu = request.category == ServiceCategory.dokyu;
    final (done, total) = _progress();
    return InkWell(
      onTap: () {
        final target = isDokyu ? ServiceLauncherTarget.dokyu : ServiceLauncherTarget.tulong;
        RootShell.openService(context, target);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Row(
          children: [
            _ShortcutTile(look: isDokyu ? _dokyuLook : _tulongLook, size: 40, iconSize: 20, radius: 12),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    request.typeName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: AppTextSize.helper, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(request.referenceNumber, style: const TextStyle(fontSize: AppTextSize.fine, color: AppColors.textMuted)),
                  if (total > 0) ...[
                    const SizedBox(height: AppSpacing.sm),
                    ExcludeSemantics(
                      child: Row(
                        children: [
                          for (var i = 0; i < total; i++) ...[
                            if (i > 0) const SizedBox(width: 3),
                            Expanded(
                              child: Container(
                                height: 4,
                                decoration: BoxDecoration(
                                  color: i < done ? AppColors.brand400 : AppColors.slate200,
                                  borderRadius: BorderRadius.circular(AppRadius.full),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            StatusChip.request(request.status, small: true, label: request.statusLabel),
          ],
        ),
      ),
    );
  }
}
