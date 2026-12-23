import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_state.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets.dart';

/// Opens the phone dialer. Nothing is logged yet: when the person comes back
/// to the app, they are asked how the call went, so a dial that was
/// cancelled is never counted.
Future<void> startCall(BuildContext context, AppState app, Voter v,
    {String? number}) async {
  final messenger = ScaffoldMessenger.of(context);
  app.beginCall(v.nid);
  var ok = false;
  try {
    ok = await launchUrl(Uri.parse('tel:${number ?? v.phone}'));
  } catch (_) {
    ok = false;
  }
  if (!ok) {
    app.pendingCall = null;
    messenger.showSnackBar(
      const SnackBar(content: Text('The phone dialer could not open')),
    );
    return;
  }
  // Safety net when leaving and returning to the app is not reported
  // (for example the iPhone web app, or a dial cancelled straight away).
  Timer(Duration(milliseconds: kIsWeb ? 1500 : 4000), () {
    if (app.pendingCall == v.nid) app.askCallOutcome(v.nid);
  });
}

(Color, Color, IconData, String) callLook(VoterStatus s) {
  if (!s.called) {
    return (brand, brandSoft, Icons.call_rounded, 'Not called yet');
  }
  switch (s.callResult) {
    case CallResult.reached:
      return (lagoon, lagoonSoft, Icons.phone_in_talk_rounded, 'Reached');
    case CallResult.wrongNumber:
      return (coral, coralSoft, Icons.phone_disabled_rounded, 'Wrong number');
    default:
      return (amber, amberSoft, Icons.phone_missed_rounded, 'No answer');
  }
}

/// Round phone button on each person. Tap to dial, hold to log a call made
/// from another phone. Its colour shows the last call result.
class CallButton extends StatelessWidget {
  const CallButton({
    super.key,
    required this.app,
    required this.voter,
    required this.status,
  });

  final AppState app;
  final Voter voter;
  final VoterStatus status;

  @override
  Widget build(BuildContext context) {
    if (voter.phone.isEmpty) return const SizedBox(width: 40);
    final (fg, soft, icon, label) = callLook(status);
    final called = status.called;
    return Tooltip(
      message: '$label. Tap to call, hold to log a call.',
      child: SizedBox(
        width: 42,
        height: 42,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Material(
                color: called ? fg : soft,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => startCall(context, app, voter),
                  onLongPress: () => app.askCallOutcome(voter.nid),
                  child: Icon(icon,
                      size: 20, color: called ? Colors.white : fg),
                ),
              ),
            ),
            if (status.callCount > 1)
              Positioned(
                right: -4,
                top: -4,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: brandDeep,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text('${status.callCount}',
                      style: numStyle(10.5, color: Colors.white)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> showCallOutcome(BuildContext context, AppState app, Voter v) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => CallOutcomeSheet(app: app, voter: v),
  );
}

class CallOutcomeSheet extends StatefulWidget {
  const CallOutcomeSheet({super.key, required this.app, required this.voter});
  final AppState app;
  final Voter voter;

  @override
  State<CallOutcomeSheet> createState() => _CallOutcomeSheetState();
}

class _CallOutcomeSheetState extends State<CallOutcomeSheet> {
  bool _reached = false;

  void _log(String result) {
    final app = widget.app;
    final messenger = ScaffoldMessenger.of(context);
    app.repo.logCall(widget.voter.nid, result).then((_) {}, onError: (Object e) {
      messenger.showSnackBar(SnackBar(content: Text('Not saved: $e')));
    });
    if (result == CallResult.reached) {
      setState(() => _reached = true);
      return;
    }
    Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(
      content: Text('Call logged: ${CallResult.label(result)}'),
      duration: const Duration(seconds: 2),
    ));
  }

  void _setStance(Stance stance) {
    final app = widget.app;
    final messenger = ScaffoldMessenger.of(context);
    final current = app.statusOf(widget.voter.nid).stance;
    if (stance != current) {
      app.repo.setStance(widget.voter.nid, stance).then((_) {},
          onError: (Object e) {
        messenger.showSnackBar(SnackBar(content: Text('Not saved: $e')));
      });
    }
    Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(
      content: Text(stance == current
          ? 'Call logged'
          : 'Call logged, marked ${stanceLabel(stance).toLowerCase()}'),
      duration: const Duration(seconds: 2),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.voter;
    final app = widget.app;
    final st = app.statusOf(v.nid);
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 10, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: line,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              VoterPhoto(
                voter: v,
                bytes: app.photos[v.nid],
                width: 48,
                height: 58,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(v.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: txt(17, weight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(
                      st.called
                          ? '${v.phone}   Called ${st.callCount}× before'
                          : v.phone,
                      style: txt(13.5, color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _reached ? _stanceStep(st) : _outcomeStep(),
          ),
        ],
      ),
    );
  }

  Widget _outcomeStep() {
    return Column(
      key: const ValueKey('outcome'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('How did the call go?',
            style: txt(20, weight: FontWeight.w800, spacing: -0.3)),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _Choice(
                icon: Icons.phone_in_talk_rounded,
                label: 'Reached',
                color: lagoon,
                soft: lagoonSoft,
                onTap: () => _log(CallResult.reached),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Choice(
                icon: Icons.phone_missed_rounded,
                label: 'No answer',
                color: amber,
                soft: amberSoft,
                onTap: () => _log(CallResult.noAnswer),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Choice(
                icon: Icons.phone_disabled_rounded,
                label: 'Wrong number',
                color: coral,
                soft: coralSoft,
                onTap: () => _log(CallResult.wrongNumber),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text("I didn't call",
              style: txt(15, weight: FontWeight.w700, color: muted)),
        ),
      ],
    );
  }

  Widget _stanceStep(VoterStatus st) {
    return Column(
      key: const ValueKey('stance'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Where do they stand?',
            style: txt(20, weight: FontWeight.w800, spacing: -0.3)),
        const SizedBox(height: 4),
        Text('The call is logged. Update their stance if it changed.',
            style: txt(13.5, color: muted)),
        const SizedBox(height: 14),
        StanceSwitch(stance: st.stance, onChanged: _setStance),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => _setStance(st.stance),
          child: Text('Keep as it is',
              style: txt(15, weight: FontWeight.w700, color: muted)),
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.label,
    required this.color,
    required this.soft,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color soft;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: soft,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: SizedBox(
          height: 98,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: Icon(icon, color: Colors.white, size: 22),
              ),
              const SizedBox(height: 8),
              Text(label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: txt(13, weight: FontWeight.w800, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}

String stanceLabel(Stance s) {
  switch (s) {
    case Stance.pledged:
      return 'Pledged';
    case Stance.undecided:
      return 'Undecided';
    case Stance.opposed:
      return 'Opposed';
  }
}

/// Three-way switch: Pledged / Undecided / Opposed.
class StanceSwitch extends StatelessWidget {
  const StanceSwitch({super.key, required this.stance, required this.onChanged});
  final Stance stance;
  final ValueChanged<Stance> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget seg(Stance s, IconData icon, Color bg, Color fg) {
      final on = s == stance;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(s),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            height: 46,
            decoration: BoxDecoration(
              color: on ? bg : Colors.transparent,
              borderRadius: BorderRadius.circular(13),
              boxShadow: on
                  ? [
                      BoxShadow(
                        color: bg.withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 17, color: on ? fg : muted),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    stanceLabel(s),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: txt(13.5,
                        weight: on ? FontWeight.w800 : FontWeight.w600,
                        color: on ? fg : muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: pageBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: line),
      ),
      child: Row(
        children: [
          seg(Stance.pledged, Icons.handshake_rounded, gold, ink),
          seg(Stance.undecided, Icons.help_outline_rounded, Colors.white, ink),
          seg(Stance.opposed, Icons.do_not_disturb_on_rounded, coral,
              Colors.white),
        ],
      ),
    );
  }
}
