import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../config.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => DataGate(app: app, child: _body(context)),
    );
  }

  Widget _body(BuildContext context) {
    final s = app.stats;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 32),
      children: [
        _Hero(stats: s, app: app),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _Tile(
                value: '${s.pledgedVoted}',
                caption: 'of ${s.pledged} pledges have voted',
                percent: frac(s.pledgedVoted, s.pledged),
                color: brand,
                onTap: () => app.openList(ListFilter.pledgedNotVoted),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Tile(
                value: '${s.total - s.voted}',
                caption: 'people still to vote',
                percent: frac(s.total - s.voted, s.total),
                color: goldInk,
                onTap: () => app.openList(ListFilter.notArrived),
              ),
            ),
          ],
        ),
        const SectionTitle('Support and calls'),
        _Outreach(app: app, stats: s),
        const SectionTitle('Needs attention'),
        Panel(
          children: [
            _ActionRow(
              icon: Icons.directions_walk_rounded,
              color: coral,
              label: 'Pledged, not here yet',
              hint: 'Call or arrange transport',
              count: s.pledgedNotArrived,
              onTap: () => app.openList(ListFilter.pledgedNotArrived),
            ),
            _ActionRow(
              icon: Icons.how_to_vote_rounded,
              color: brand,
              label: 'Here, not voted yet',
              hint: 'Arrived but no vote marked',
              count: s.arrivedNotVoted,
              onTap: () => app.openList(ListFilter.arrivedNotVoted),
            ),
            _ActionRow(
              icon: Icons.call_rounded,
              color: brand,
              label: 'Not called yet',
              hint: 'Has a phone number, no call logged',
              count: s.notCalled,
              onTap: () => app.openList(ListFilter.notCalled),
            ),
            _ActionRow(
              icon: Icons.priority_high_rounded,
              color: coral,
              label: 'Special requests',
              hint: 'Transport, wheelchair and similar',
              count: s.requests,
              onTap: () => app.openList(ListFilter.notes),
            ),
            _ActionRow(
              icon: Icons.person_add_alt_1_rounded,
              color: arrivedBlue,
              label: 'Walk-ins',
              hint: 'Arrived without a pledge',
              count: s.walkIns,
              onTap: () => app.openList(ListFilter.arrivedNoPledge),
            ),
            _ActionRow(
              icon: Icons.help_outline_rounded,
              color: muted,
              label: 'Undecided',
              hint: 'Neither pledged nor opposed',
              count: s.undecided,
              onTap: () => app.openList(ListFilter.undecided),
              last: true,
            ),
          ],
        ),
        // Only worth showing when the list has more than one box.
        if (s.byBox.length > 1) ...[
          const SectionTitle('By box'),
          _BoxList(stats: s),
        ],
        SectionTitle('Through the day',
            trailing: s.arrivalsByHour.isEmpty ? null : 'per hour'),
        _HourChart(stats: s),
        const SectionTitle('Latest'),
        _Recent(app: app, stats: s),
      ],
    );
  }
}

/// The ballot track: three bands that fill as people pledge, arrive and vote.
class _Hero extends StatelessWidget {
  const _Hero({required this.stats, required this.app});
  final Stats stats;
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final meta = app.meta;
    final status = app.repo.isDemo
        ? 'Test mode'
        : (meta.locked ? 'Live, list locked' : 'Live');
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [brandDeep, brandDeepLight, brand],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x330B2A47),
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  AppConfig.listTitle,
                  style: txt(14,
                      weight: FontWeight.w700,
                      color: Colors.white.withValues(alpha: 0.78)),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (meta.locked && !app.repo.isDemo) ...[
                      const Icon(Icons.lock_rounded,
                          size: 12, color: mint),
                      const SizedBox(width: 4),
                    ],
                    Text(status,
                        style: txt(11.5,
                            weight: FontWeight.w700, color: mint)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${s.voted}',
                  style: numStyle(64, color: Colors.white)
                      .copyWith(letterSpacing: -2.5)),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text(
                    'voted\nof ${s.total} on the list',
                    style: txt(14,
                        weight: FontWeight.w600,
                        height: 1.25,
                        color: Colors.white.withValues(alpha: 0.85)),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(pct(s.voted, s.total),
                    style: numStyle(26, color: mint)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (context, t, _) => Column(
              children: [
                _Band(
                  label: 'Pledged',
                  value: s.pledged,
                  total: s.total,
                  color: gold,
                  t: t,
                  onTap: () => app.openList(ListFilter.pledged),
                ),
                _Band(
                  label: 'Arrived',
                  value: s.arrived,
                  total: s.total,
                  color: const Color(0xFF8DBDFF),
                  t: t,
                  onTap: () => app.openList(ListFilter.arrived),
                ),
                _Band(
                  label: 'Voted',
                  value: s.voted,
                  total: s.total,
                  color: mint,
                  t: t,
                  onTap: () => app.openList(ListFilter.voted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Band extends StatelessWidget {
  const _Band({
    required this.label,
    required this.value,
    required this.total,
    required this.color,
    required this.t,
    required this.onTap,
  });

  final String label;
  final int value;
  final int total;
  final Color color;
  final double t;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = frac(value, total) * t;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            SizedBox(
              width: 64,
              child: Text(label,
                  style: txt(13,
                      weight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.8))),
            ),
            Expanded(
              child: Container(
                height: 14,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(7),
                ),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: f <= 0 ? 0.0001 : f,
                  child: Container(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 52,
              child: Text('$value',
                  textAlign: TextAlign.end,
                  style: numStyle(17, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.value,
    required this.caption,
    required this.percent,
    required this.color,
    required this.onTap,
  });

  final String value;
  final String caption;
  final double percent;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: numStyle(30, color: color)),
              const SizedBox(height: 6),
              Text(caption,
                  maxLines: 2,
                  style: txt(13, color: muted, height: 1.3)),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: percent,
                  minHeight: 5,
                  color: color,
                  backgroundColor: pageBg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.hint,
    required this.count,
    required this.onTap,
    this.last = false,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String hint;
  final int count;
  final VoidCallback onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          border: last ? null : const Border(bottom: BorderSide(color: line)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: txt(14.5, weight: FontWeight.w700)),
                  const SizedBox(height: 1),
                  Text(hint, style: txt(12.5, color: muted)),
                ],
              ),
            ),
            Text('$count',
                style: numStyle(20, color: count > 0 ? color : faint)),
            const SizedBox(width: 2),
            const Icon(Icons.chevron_right_rounded, color: faint),
          ],
        ),
      ),
    );
  }
}

class _BoxList extends StatelessWidget {
  const _BoxList({required this.stats});
  final Stats stats;

  @override
  Widget build(BuildContext context) {
    final boxes = stats.byBox.keys.toList()..sort();
    return Panel(
      children: [
        for (var i = 0; i < boxes.length; i++)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              border: i == boxes.length - 1
                  ? null
                  : const Border(bottom: BorderSide(color: line)),
            ),
            child: _BoxRow(
              name: boxes[i].isEmpty ? 'No box' : boxes[i],
              b: stats.byBox[boxes[i]]!,
            ),
          ),
      ],
    );
  }
}

class _BoxRow extends StatelessWidget {
  const _BoxRow({required this.name, required this.b});
  final String name;
  final BoxStats b;

  @override
  Widget build(BuildContext context) {
    Widget layer(int n, Color c) => FractionallySizedBox(
          widthFactor: n <= 0 ? 0.0001 : frac(n, b.total),
          child: Container(
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        );
    Widget legend(Color c, String label, int n) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text('$label $n',
                style: TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 12.5,
                  color: muted,
                  fontWeight: FontWeight.w600,
                  fontFeatures: tabular,
                )),
          ],
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: txt(14.5, weight: FontWeight.w700)),
            ),
            Text('${b.voted} of ${b.total} voted',
                style: TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: brand,
                  fontFeatures: tabular,
                )),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          height: 10,
          decoration: BoxDecoration(
            color: pageBg,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: layer(b.pledged, gold)),
              ),
              Positioned.fill(
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: layer(b.arrived, arrivedBlue)),
              ),
              Positioned.fill(
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: layer(b.voted, brand)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 9),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            legend(gold, 'Pledged', b.pledged),
            legend(arrivedBlue, 'Arrived', b.arrived),
            legend(brand, 'Voted', b.voted),
          ],
        ),
      ],
    );
  }
}

class _HourChart extends StatelessWidget {
  const _HourChart({required this.stats});
  final Stats stats;

  @override
  Widget build(BuildContext context) {
    final arrivals = stats.arrivalsByHour;
    final votes = stats.votesByHour;
    final hours = {...arrivals.keys, ...votes.keys}.toList()..sort();
    if (hours.isEmpty) {
      return const Panel(
        padding: EdgeInsets.all(20),
        children: [
          Text('Arrivals and votes appear here hour by hour.',
              style: TextStyle(fontFamily: fontFamily, color: muted)),
        ],
      );
    }
    final first = hours.first;
    final last = hours.last;
    var maxCount = 1;
    for (final c in [...arrivals.values, ...votes.values]) {
      if (c > maxCount) maxCount = c;
    }
    const barArea = 110.0;
    Widget bar(int n, Color c) => Container(
          width: 9,
          height: 3 + barArea * n / maxCount,
          decoration: BoxDecoration(
            color: n > 0 ? c : line,
            borderRadius: BorderRadius.circular(4),
          ),
        );
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var h = first; h <= last; h++)
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        bar(arrivals[h] ?? 0, arrivedBlue.withValues(alpha: 0.55)),
                        const SizedBox(width: 2),
                        bar(votes[h] ?? 0, brand),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(h > 12 ? '${h - 12}p' : (h == 12 ? '12p' : '${h}a'),
                        style: txt(10.5, weight: FontWeight.w600, color: faint)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _Key(color: arrivedBlue.withValues(alpha: 0.55), label: 'Arrived'),
            const SizedBox(width: 16),
            const _Key(color: brand, label: 'Voted'),
          ],
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 6),
        Text(label, style: txt(12.5, weight: FontWeight.w600, color: muted)),
      ],
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent({required this.app, required this.stats});
  final AppState app;
  final Stats stats;

  @override
  Widget build(BuildContext context) {
    if (stats.recent.isEmpty) {
      return const Panel(
        padding: EdgeInsets.all(20),
        children: [
          Text('Nobody has arrived yet.',
              style: TextStyle(fontFamily: fontFamily, color: muted)),
        ],
      );
    }
    final items = stats.recent;
    return Panel(
      children: [
        for (var i = 0; i < items.length; i++)
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
            decoration: BoxDecoration(
              border: i == items.length - 1
                  ? null
                  : const Border(bottom: BorderSide(color: line)),
            ),
            child: Row(
              children: [
                VoterPhoto(
                  voter: items[i].voter,
                  bytes: app.photos[items[i].voter.nid],
                  width: 40,
                  height: 48,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(items[i].voter.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: txt(14, weight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(
                        items[i].by == null
                            ? shortBox(items[i].voter.box)
                            : 'Marked by ${items[i].by}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: txt(12.5, color: muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Tag(
                      label: items[i].kind == ActivityKind.voted
                          ? 'Voted'
                          : 'Arrived',
                      bg: items[i].kind == ActivityKind.voted
                          ? brandSoft
                          : arrivedSoft,
                      fg: items[i].kind == ActivityKind.voted
                          ? brand
                          : arrivedBlue,
                    ),
                    const SizedBox(height: 4),
                    Text(formatTime(items[i].at),
                        style: numStyle(13, color: ink)),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}


class _Seg {
  const _Seg(this.label, this.value, this.color, this.filter);
  final String label;
  final int value;
  final Color color;
  final ListFilter filter;
}

/// Two rings side by side: where people stand, and how the calling is going.
class _Outreach extends StatelessWidget {
  const _Outreach({required this.app, required this.stats});
  final AppState app;
  final Stats stats;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final support = [
      _Seg('Pledged', s.pledged, gold, ListFilter.pledged),
      _Seg('Undecided', s.undecided, const Color(0xFFB9C4D0),
          ListFilter.undecided),
      _Seg('Opposed', s.opposed, coral, ListFilter.opposed),
    ];
    final calls = [
      _Seg('Reached', s.reached, lagoon, ListFilter.called),
      _Seg('No answer', s.noAnswer, amber, ListFilter.called),
      _Seg('Wrong number', s.wrongNumber, coral, ListFilter.called),
    ];
    final noPhone = s.total - s.withPhone;
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1300),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _RingBlock(
                    app: app,
                    segments: support,
                    total: s.total,
                    t: t,
                    big: pct(s.pledged, s.total),
                    caption: 'pledged',
                    extra: null,
                  ),
                ),
                Container(
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: line,
                ),
                Expanded(
                  child: _RingBlock(
                    app: app,
                    segments: calls,
                    total: s.withPhone,
                    t: t,
                    big: pct(s.calledWithPhone, s.withPhone),
                    caption: 'called',
                    extra: _Seg('Not called', s.notCalled,
                        const Color(0xFFDDE3EA), ListFilter.notCalled),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (noPhone > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              '$noPhone people have no phone number on the list.',
              textAlign: TextAlign.center,
              style: txt(12, color: faint),
            ),
          ),
      ],
    );
  }
}

class _RingBlock extends StatelessWidget {
  const _RingBlock({
    required this.app,
    required this.segments,
    required this.total,
    required this.t,
    required this.big,
    required this.caption,
    required this.extra,
  });

  final AppState app;
  final List<_Seg> segments;
  final int total;
  final double t;
  final String big;
  final String caption;
  final _Seg? extra;

  @override
  Widget build(BuildContext context) {
    final legend = [...segments, if (extra != null) extra!];
    return Column(
      children: [
        SizedBox(
          width: 132,
          height: 132,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _RingPainter(
                    values: [for (final g in segments) g.value],
                    colors: [for (final g in segments) g.color],
                    total: total,
                    t: t,
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(big, style: numStyle(28, color: ink)),
                  const SizedBox(height: 3),
                  Text(caption,
                      style: txt(12, weight: FontWeight.w600, color: muted)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final g in legend)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => app.openList(g.filter),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
              child: Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration:
                        BoxDecoration(color: g.color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(g.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: txt(12.5, weight: FontWeight.w600, color: muted)),
                  ),
                  Text('${g.value}', style: numStyle(13.5, color: ink)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.values,
    required this.colors,
    required this.total,
    required this.t,
  });

  final List<int> values;
  final List<Color> colors;
  final int total;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 13.0;
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: radius);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = const Color(0xFFEDF1F5);
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    if (total <= 0) return;

    final shown = values.where((v) => v > 0).length;
    // Round caps stick out by half the stroke; leave a small gap between parts.
    final cap = (stroke / 2) / radius;
    final gap = shown > 1 ? 0.06 : 0.0;
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v <= 0) continue;
      final sweep = math.pi * 2 * (v / total) * t;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = colors[i];
      final inner = sweep - 2 * cap - gap;
      if (inner > 0.001) {
        canvas.drawArc(rect, start + cap + gap / 2, inner, false, paint);
      } else if (sweep > 0.001) {
        // Too small for a rounded bar: draw a dot in the middle of its slice.
        final mid = start + sweep / 2;
        final c = rect.center +
            Offset(math.cos(mid) * radius, math.sin(mid) * radius);
        canvas.drawCircle(c, stroke / 2, Paint()..color = colors[i]);
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.t != t || old.total != total || !_same(old.values, values);

  static bool _same(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
