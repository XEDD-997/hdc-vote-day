import 'package:flutter/material.dart';

import '../app_state.dart';
import '../calls.dart';
import '../config.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../widgets.dart';
import 'admin.dart';
import 'dashboard.dart';
import 'voter_list.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.repo, required this.isAdmin});
  final Repo repo;
  final bool isAdmin;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final AppState app;
  bool _leftForCall = false;
  bool _sheetOpen = false;

  @override
  void initState() {
    super.initState();
    app = AppState(widget.repo, isAdmin: widget.isAdmin);
    app.callPrompt.addListener(_onCallPrompt);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    app.updateAdmin(widget.isAdmin);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    app.callPrompt.removeListener(_onCallPrompt);
    app.dispose();
    super.dispose();
  }

  /// Back from the phone dialer: ask how the call went.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final nid = app.pendingCall;
    if (nid == null) {
      _leftForCall = false;
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _leftForCall = true;
    } else if (state == AppLifecycleState.resumed && _leftForCall) {
      _leftForCall = false;
      app.askCallOutcome(nid);
    }
  }

  void _onCallPrompt() {
    final nid = app.callPrompt.value;
    if (nid == null || _sheetOpen) return;
    final voter = app.voters[nid];
    if (voter == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _sheetOpen) return;
      _sheetOpen = true;
      try {
        await showCallOutcome(context, app, voter);
      } finally {
        _sheetOpen = false;
      }
    });
    // Make sure a frame runs so the sheet opens straight away.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _signOut() async {
    final ok = await confirmDialog(
      context,
      title: 'Sign out?',
      body: 'You will need your email and password to sign in again.',
      ok: 'Sign out',
    );
    if (ok) await widget.repo.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final admin = widget.isAdmin;
    return ValueListenableBuilder<int>(
      valueListenable: app.tab,
      builder: (context, tab, _) {
        final count = admin ? 3 : 2;
        final index = tab < count ? tab : 0;
        return Scaffold(
          appBar: AppBar(
            backgroundColor: brand,
            foregroundColor: Colors.white,
            elevation: 0,
            scrolledUnderElevation: 0,
            toolbarHeight: 64,
            titleSpacing: 14,
            title: Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: Image.asset('assets/logo.png',
                        width: 38, height: 38, fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(AppConfig.appName,
                          style: txt(20,
                              weight: FontWeight.w800,
                              color: Colors.white,
                              spacing: -0.4,
                              height: 1.1)),
                      Text(AppConfig.listTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: txt(12,
                              weight: FontWeight.w600,
                              color: mint)),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              ConnectionBadge(app: app),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                color: Colors.white,
                surfaceTintColor: Colors.transparent,
                onSelected: (v) {
                  if (v == 'signout') _signOut();
                },
                itemBuilder: (context) => [
                  PopupMenuItem<String>(
                    enabled: false,
                    child: Text('Signed in as ${widget.repo.userLabel}',
                        style: txt(14, color: muted)),
                  ),
                  if (!widget.repo.isDemo)
                    PopupMenuItem<String>(
                      value: 'signout',
                      child: Text('Sign out',
                          style: txt(14.5, weight: FontWeight.w700)),
                    ),
                ],
              ),
            ],
          ),
          body: Column(
            children: [
              if (widget.repo.isDemo)
                Container(
                  width: double.infinity,
                  color: brandDeep,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  child: Text(
                    'Test mode: taps stay on this phone and are not shared',
                    textAlign: TextAlign.center,
                    style: txt(12.5, weight: FontWeight.w600, color: mint),
                  ),
                ),
              Expanded(
                child: IndexedStack(
                  index: index,
                  children: [
                    DashboardScreen(app: app),
                    VoterListScreen(app: app),
                    if (admin) AdminScreen(app: app),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: Color(0x140B2A47),
                  blurRadius: 18,
                  offset: Offset(0, -4),
                ),
              ],
            ),
            child: NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (i) => app.tab.value = i,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.space_dashboard_outlined),
                  selectedIcon: Icon(Icons.space_dashboard_rounded),
                  label: 'Overview',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.people_outline_rounded),
                  selectedIcon: Icon(Icons.people_rounded),
                  label: 'People',
                ),
                if (admin)
                  const NavigationDestination(
                    icon: Icon(Icons.admin_panel_settings_outlined),
                    selectedIcon: Icon(Icons.admin_panel_settings_rounded),
                    label: 'Admin',
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
