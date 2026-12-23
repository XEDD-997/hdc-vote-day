import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'models.dart';
import 'theme.dart';

/// Passport-style photo with a corner badge for the furthest stage reached.
class VoterPhoto extends StatelessWidget {
  const VoterPhoto({
    super.key,
    required this.voter,
    required this.bytes,
    this.width = 60,
    this.height = 72,
    this.status,
  });

  final Voter voter;
  final Uint8List? bytes;
  final double width;
  final double height;
  final VoterStatus? status;

  @override
  Widget build(BuildContext context) {
    final photo = bytes;
    final s = status;
    final radius = width * 0.22;
    Color? badge;
    IconData? badgeIcon;
    if (s != null && s.voted) {
      badge = brand;
      badgeIcon = Icons.how_to_vote_rounded;
    } else if (s != null && s.arrived) {
      badge = arrivedBlue;
      badgeIcon = Icons.check_rounded;
    }
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: photo != null
                  ? Image.memory(
                      photo,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.medium,
                    )
                  : Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [brandSoft, Color(0xFFB8EAD8)],
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        voter.initials,
                        style: txt(width * 0.3,
                            weight: FontWeight.w800, color: brand),
                      ),
                    ),
            ),
          ),
          if (badge != null)
            Positioned(
              right: -5,
              bottom: -5,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: badge,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                ),
                child: Icon(badgeIcon, color: Colors.white, size: 13),
              ),
            ),
        ],
      ),
    );
  }
}

/// Three short bars: pledged, arrived, voted. Lit bars show progress at a
/// glance without reading any text.
class StageTrack extends StatelessWidget {
  const StageTrack({super.key, required this.status, this.width = 84});
  final VoterStatus status;
  final double width;

  @override
  Widget build(BuildContext context) {
    final s = status;
    final lit = [s.pledged || s.opposed, s.arrived || s.voted, s.voted];
    final colors = [s.opposed ? coral : gold, arrivedBlue, brand];
    return SizedBox(
      width: width,
      child: Row(
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 5,
                decoration: BoxDecoration(
                  color: lit[i] ? colors[i] : line,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Live" / "Offline" pill shown in the header.
class ConnectionBadge extends StatelessWidget {
  const ConnectionBadge({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final on = app.connected;
        final demo = app.repo.isDemo;
        final label = demo ? 'This phone' : (on ? 'Live' : 'Offline');
        final dot = demo ? goldInk : (on ? lagoon : coral);
        return Tooltip(
          message: demo
              ? 'Test mode: taps stay on this phone'
              : on
                  ? 'Connected. Changes reach every phone instantly.'
                  : 'No connection. Taps are saved and sent when you are back online.',
          child: Container(
            margin: const EdgeInsets.only(right: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration:
                      BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(label, style: txt(12.5, weight: FontWeight.w700)),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Shows a spinner, an error, or an empty-list message until data is ready.
class DataGate extends StatelessWidget {
  const DataGate({super.key, required this.app, required this.child});
  final AppState app;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (app.error != null && app.active.isEmpty) {
      return EmptyMessage(
        icon: Icons.lock_outline_rounded,
        title: 'The list could not load',
        body: app.error!.contains('permission')
            ? 'This account is not approved yet. Ask an admin to approve it in the Admin tab.'
            : app.error!,
      );
    }
    if (!app.votersLoaded) {
      return const Center(
          child: CircularProgressIndicator(color: brand, strokeWidth: 3));
    }
    if (app.active.isEmpty) {
      return const EmptyMessage(
        icon: Icons.upload_file_rounded,
        title: 'No list yet',
        body: 'An admin uploads the list from a computer with list_manager.py. '
            'It appears here by itself.',
      );
    }
    return child;
  }
}

class EmptyMessage extends StatelessWidget {
  const EmptyMessage(
      {super.key, required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                  color: brandSoft, shape: BoxShape.circle),
              child: Icon(icon, size: 34, color: brand),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: txt(19, weight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(body,
                textAlign: TextAlign.center,
                style: txt(14, color: muted, height: 1.45)),
          ],
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 26, 4, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(text,
                style: txt(17, weight: FontWeight.w800, spacing: -0.2)),
          ),
          if (trailing != null)
            Text(trailing!, style: txt(13, color: muted)),
        ],
      ),
    );
  }
}

/// Plain white surface with a hairline edge.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.children, this.padding});
  final List<Widget> children;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String body,
  String ok = 'OK',
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(title, style: txt(19, weight: FontWeight.w800)),
      content: Text(body, style: txt(14.5, color: muted, height: 1.45)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text('Cancel',
              style: txt(15, weight: FontWeight.w700, color: muted)),
        ),
        FilledButton(
          style: danger
              ? FilledButton.styleFrom(backgroundColor: coral)
              : null,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Runs a save without blocking the screen. Offline saves are queued by
/// Firebase and finish later, so only real failures are shown.
void runAction(BuildContext context, Future<void> action) {
  final messenger = ScaffoldMessenger.of(context);
  action.then((_) {}, onError: (Object e) {
    messenger.showSnackBar(
      SnackBar(content: Text('Not saved: $e')),
    );
  });
}
