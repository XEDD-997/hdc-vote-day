import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../calls.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class VoterListScreen extends StatefulWidget {
  const VoterListScreen({super.key, required this.app});
  final AppState app;

  @override
  State<VoterListScreen> createState() => _VoterListScreenState();
}

class _VoterListScreenState extends State<VoterListScreen> {
  final _search = TextEditingController();
  String _query = '';
  String? _box;
  String? _expanded;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app, app.filter]),
      builder: (context, _) {
        return DataGate(app: app, child: _buildBody(context));
      },
    );
  }

  Future<void> _addStaff(BuildContext context) async {
    final q = _query.trim();
    // Prefill from the search: digits go to phone, anything else to name.
    final isNumber = RegExp(r'^\d{7}$').hasMatch(q);
    final key = await showAddStaff(
      context,
      widget.app,
      name: isNumber ? '' : q,
      phone: isNumber ? q : '',
    );
    if (key == null || !mounted) return;
    _search.clear();
    setState(() {
      _query = '';
      _expanded = key;
    });
    widget.app.filter.value = ListFilter.added;
  }

  Widget _buildBody(BuildContext context) {
    final app = widget.app;
    final boxes = app.boxes;
    final box = boxes.contains(_box) ? _box : null;
    final filter = app.filter.value;
    final q = _query.trim();

    // People in the chosen box, before the stage filter: used for chip counts.
    final inBox = box == null
        ? app.active
        : app.active.where((v) => v.box == box).toList();
    final counts = <ListFilter, int>{};
    for (final f in ListFilter.values) {
      var n = 0;
      for (final v in inBox) {
        if (f.test(v, app.statusOf(v.nid))) n++;
      }
      counts[f] = n;
    }
    final list = inBox
        .where((v) {
          final st = app.statusOf(v.nid);
          return filter.test(v, st) && v.matches(q, st.code);
        })
        .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            style: txt(15.5),
            decoration: field(
              hint: 'Search name, staff code, designation or phone',
              icon: Icons.search_rounded,
              suffix: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, color: muted),
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: [
              for (final f in ListFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _FilterPill(
                    label: f.label,
                    count: counts[f] ?? 0,
                    selected: filter == f,
                    onTap: () => app.filter.value = f,
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 10, 2),
          child: Row(
            children: [
              Text(
                list.length == app.active.length
                    ? '${list.length} people'
                    : '${list.length} of ${app.active.length}',
                style: txt(13.5, weight: FontWeight.w700, color: muted),
              ),
              const SizedBox(width: 12),
              if (boxes.isEmpty) const Spacer(),
              if (boxes.isNotEmpty)
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    value: box,
                    isDense: true,
                    isExpanded: true,
                    alignment: AlignmentDirectional.centerEnd,
                    borderRadius: BorderRadius.circular(16),
                    icon: const Icon(Icons.inbox_rounded,
                        color: muted, size: 19),
                    style: txt(13.5, weight: FontWeight.w700),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        alignment: AlignmentDirectional.centerEnd,
                        child: Text('All boxes  '),
                      ),
                      for (final b in boxes)
                        DropdownMenuItem<String?>(
                          value: b,
                          alignment: AlignmentDirectional.centerEnd,
                          child: Text('$b  ', overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _box = v),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _addStaff(context),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
                label: Text('Add staff',
                    style: txt(13.5, weight: FontWeight.w700, color: brand)),
              ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const EmptyMessage(
                      icon: Icons.person_search_rounded,
                      title: 'No one here',
                      body: 'Try another filter or clear the search. '
                          'Not on the list? Add them as new staff.',
                    ),
                    FilledButton.icon(
                      onPressed: () => _addStaff(context),
                      icon: const Icon(Icons.person_add_alt_1_rounded),
                      label: const Text('Add new staff'),
                    ),
                  ],
                )
              : ListView.builder(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 28),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final v = list[i];
                    return VoterTile(
                      key: ValueKey(v.nid),
                      app: app,
                      voter: v,
                      status: app.statusOf(v.nid),
                      photo: app.photos[v.nid],
                      expanded: _expanded == v.nid,
                      onToggle: () => setState(() {
                        _expanded = _expanded == v.nid ? null : v.nid;
                      }),
                    );
                  },
                ),
        ),
      ],
    );
  }
}


/// Form for adding someone who is not on the uploaded list. Any team member
/// can use it. Returns the new person's key, or null if cancelled.
Future<String?> showAddStaff(BuildContext context, AppState app,
    {String name = '', String phone = ''}) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => _AddStaffDialog(app: app, name: name, phone: phone),
  );
}

class _AddStaffDialog extends StatefulWidget {
  const _AddStaffDialog(
      {required this.app, required this.name, required this.phone});
  final AppState app;
  final String name;
  final String phone;

  @override
  State<_AddStaffDialog> createState() => _AddStaffDialogState();
}

class _AddStaffDialogState extends State<_AddStaffDialog> {
  late final _name = TextEditingController(text: widget.name);
  final _desg = TextEditingController();
  late final _phone = TextEditingController(text: widget.phone);
  final _code = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _desg.dispose();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  /// Someone already on the app with this phone number or staff code.
  Voter? _existing() {
    final phone = _phone.text.trim();
    final code = _code.text.trim().toLowerCase();
    for (final v in widget.app.active) {
      if (phone.isNotEmpty && (v.phone == phone || v.phone2 == phone)) return v;
      if (code.isNotEmpty &&
          widget.app.statusOf(v.nid).code.trim().toLowerCase() == code) {
        return v;
      }
    }
    return null;
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter the name');
      return;
    }
    final same = _existing();
    if (same != null) {
      final ok = await confirmDialog(
        context,
        title: 'Already on the list?',
        body: '${same.name}${same.house.isEmpty ? '' : ' (${same.house})'} '
            'has the same phone number or staff code. Add $name anyway?',
        ok: 'Add anyway',
      );
      if (!ok || !mounted) return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final key = await widget.app.repo.addStaff(
        name: name,
        designation: _desg.text,
        phone: _phone.text,
        code: _code.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$name added')));
      Navigator.of(context).pop(key);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().contains('permission')
            ? 'Not allowed yet. The admin needs to update the database rules '
                'for adding staff.'
            : 'Not saved: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text('Add new staff', style: txt(19, weight: FontWeight.w800)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('For someone who is not on the list. Everyone on the team '
                'sees them right away.',
                style: txt(13.5, color: muted, height: 1.4)),
            const SizedBox(height: 14),
            TextField(
              controller: _name,
              autofocus: widget.name.isEmpty,
              textCapitalization: TextCapitalization.words,
              style: txt(15),
              decoration:
                  field(label: 'Name', icon: Icons.person_outline_rounded),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _desg,
              textCapitalization: TextCapitalization.words,
              style: txt(15),
              decoration: field(
                  label: 'Designation (optional)',
                  icon: Icons.work_outline_rounded),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              style: txt(15),
              decoration: field(
                  label: 'Phone (optional)', icon: Icons.phone_outlined),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _code,
              textCapitalization: TextCapitalization.characters,
              style: txt(15),
              decoration: field(
                  label: 'Staff code (optional)', icon: Icons.badge_outlined),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: txt(13, color: coral, height: 1.35)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Adding…' : 'Add'),
        ),
      ],
    );
  }
}

/// Small dialog to set or change a staff code.
Future<void> editStaffCode(
    BuildContext context, AppState app, Voter voter, VoterStatus status) async {
  final ctrl = TextEditingController(text: status.code);
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text('Staff code', style: txt(19, weight: FontWeight.w800)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(voter.name, style: txt(14, color: muted)),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            style: txt(16),
            decoration:
                field(label: 'Staff code', icon: Icons.badge_outlined),
            onSubmitted: (v) => Navigator.of(ctx).pop(v),
          ),
        ],
      ),
      actions: [
        if (status.hasCode)
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(''),
            child: Text('Clear', style: txt(14, color: coral)),
          ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(ctrl.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  if (result == null || !context.mounted) return;
  if (result.trim() == status.code.trim()) return;
  runAction(context, app.repo.setCode(voter.nid, result));
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? brandDeep : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? brandDeep : line, width: 1.2),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: txt(13.5,
                    weight: FontWeight.w700,
                    color: selected ? Colors.white : ink),
              ),
              const SizedBox(width: 7),
              Container(
                constraints: const BoxConstraints(minWidth: 26),
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: selected ? mint : pageBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  textAlign: TextAlign.center,
                  style: numStyle(12, color: ink, weight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VoterTile extends StatelessWidget {
  const VoterTile({
    super.key,
    required this.app,
    required this.voter,
    required this.status,
    required this.photo,
    required this.expanded,
    required this.onToggle,
  });

  final AppState app;
  final Voter voter;
  final VoterStatus status;
  final Uint8List? photo;
  final bool expanded;
  final VoidCallback onToggle;

  (String, Color) _stageLabel() {
    final s = status;
    if (s.voted) {
      return (
        s.votedAt != null ? 'Voted at ${formatTime(s.votedAt)}' : 'Voted',
        brand
      );
    }
    if (s.arrived) {
      return (
        s.arrivedAt != null
            ? 'Arrived at ${formatTime(s.arrivedAt)}'
            : 'Arrived',
        arrivedBlue
      );
    }
    if (s.pledged) return ('Pledged', goldInk);
    if (s.opposed) return ('Opposed', coral);
    return ('Undecided', faint);
  }

  @override
  Widget build(BuildContext context) {
    final s = status;
    final (stageText, stageColor) = _stageLabel();
    final edge = s.voted ? brand : (s.arrived ? arrivedBlue : null);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: edge != null
                ? edge.withValues(alpha: 0.35)
                : (expanded ? const Color(0xFFCCD5E0) : line),
            width: edge != null ? 1.5 : 1.1,
          ),
          boxShadow: expanded
              ? const [
                  BoxShadow(
                    color: Color(0x1A0B2A47),
                    blurRadius: 22,
                    offset: Offset(0, 10),
                  ),
                ]
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onToggle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      VoterPhoto(voter: voter, bytes: photo, status: s),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    voter.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: txt(16,
                                        weight: FontWeight.w800,
                                        height: 1.2,
                                        spacing: -0.2),
                                  ),
                                ),
                                if (voter.isAdded)
                                  _Indicator(
                                    icon: Icons.person_add_alt_1_rounded,
                                    color: violet,
                                    bg: violetSoft,
                                    tooltip: 'Added on the app by '
                                        '${voter.addedBy}',
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            if (voter.house.isNotEmpty)
                              Text(
                                voter.house,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: txt(13.5, color: muted),
                              ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                if (s.hasCode) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: brandSoft,
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    child: Text(s.code,
                                        style: txt(12,
                                            weight: FontWeight.w800,
                                            color: brandDeep)),
                                  ),
                                  const SizedBox(width: 8),
                                ] else if (voter.hasIdCard) ...[
                                  Text(voter.nid,
                                      style: txt(12.5,
                                          weight: FontWeight.w700,
                                          color: ink)),
                                  const SizedBox(width: 10),
                                ],
                                if (voter.phone.isNotEmpty) ...[
                                  const Icon(Icons.phone_rounded,
                                      size: 13, color: faint),
                                  const SizedBox(width: 3),
                                  Text(voter.phone,
                                      style: txt(12.5, color: muted)),
                                ],
                                const Spacer(),
                                if (voter.box.isNotEmpty)
                                  Text(shortBox(voter.box),
                                      style: txt(12,
                                          weight: FontWeight.w700,
                                          color: faint)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                StageTrack(status: s, width: 66),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    stageText,
                                    style: txt(12.5,
                                        weight: FontWeight.w700,
                                        color: stageColor),
                                  ),
                                ),
                                AnimatedRotation(
                                  turns: expanded ? 0.5 : 0,
                                  duration: const Duration(milliseconds: 200),
                                  child: const Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      color: faint,
                                      size: 22),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      CallButton(app: app, voter: voter, status: s),
                    ],
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: expanded
                      ? _Details(app: app, voter: voter, status: s)
                      : const SizedBox(width: double.infinity),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Indicator extends StatelessWidget {
  const _Indicator({
    required this.icon,
    required this.color,
    required this.bg,
    required this.tooltip,
  });

  final IconData icon;
  final Color color;
  final Color bg;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Container(
        margin: const EdgeInsets.only(left: 6),
        width: 24,
        height: 24,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        child: Icon(icon, size: 15, color: color),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({
    required this.app,
    required this.voter,
    required this.status,
  });

  final AppState app;
  final Voter voter;
  final VoterStatus status;

  void _snack(BuildContext context, String text, VoidCallback undo) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(text),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(label: 'Undo', onPressed: undo),
      ),
    );
  }

  void _setStance(BuildContext context, Stance next) {
    final repo = app.repo;
    final nid = voter.nid;
    final before = status.stance;
    if (next == before) return;
    runAction(context, repo.setStance(nid, next));
    _snack(
      context,
      '${voter.name}: ${stanceLabel(next).toLowerCase()}',
      () => repo.setStance(nid, before),
    );
  }

  Future<void> _arrival(BuildContext context) async {
    final repo = app.repo;
    final nid = voter.nid;
    if (!status.arrived) {
      runAction(context, repo.setArrived(nid, true));
      _snack(context, '${voter.name} arrived',
          () => repo.setArrived(nid, false));
      return;
    }
    final ok = await confirmDialog(
      context,
      title: 'Remove arrival?',
      body: status.voted
          ? 'This removes the arrival and the vote for ${voter.name}.'
          : 'This removes the arrival time for ${voter.name}.',
      ok: 'Remove',
      danger: true,
    );
    if (ok && context.mounted) runAction(context, repo.setArrived(nid, false));
  }

  Future<void> _vote(BuildContext context) async {
    final repo = app.repo;
    final nid = voter.nid;
    if (!status.voted) {
      final alsoArrive = !status.arrived;
      runAction(context, repo.setVoted(nid, true, markArrived: alsoArrive));
      _snack(
        context,
        alsoArrive
            ? '${voter.name} marked arrived and voted'
            : '${voter.name} voted',
        () => alsoArrive
            ? repo.setArrived(nid, false)
            : repo.setVoted(nid, false),
      );
      return;
    }
    final ok = await confirmDialog(
      context,
      title: 'Remove vote?',
      body: '${voter.name} stays marked as arrived.',
      ok: 'Remove vote',
      danger: true,
    );
    if (ok && context.mounted) runAction(context, repo.setVoted(nid, false));
  }

  Future<void> _remove(BuildContext context) async {
    final ok = await confirmDialog(
      context,
      title: 'Remove ${voter.name}?',
      body: 'This removes them from the app with their pledge, calls and '
          'marks.',
      ok: 'Remove',
      danger: true,
    );
    if (ok && context.mounted) {
      runAction(context, app.repo.removeStaff(voter.nid));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = status;
    final log = <String>[
      if (s.pledged && s.pledgedBy != null)
        'Pledge marked by ${s.pledgedBy}'
            '${s.pledgedAt != null ? ', ${formatDateTime(s.pledgedAt)}' : ''}',
      if (s.opposed && s.opposedBy != null)
        'Opposed, marked by ${s.opposedBy}'
            '${s.opposedAt != null ? ', ${formatDateTime(s.opposedAt)}' : ''}',
      if (s.arrived && s.arrivedBy != null)
        'Arrival marked by ${s.arrivedBy}'
            '${s.arrivedAt != null ? ', ${formatDateTime(s.arrivedAt)}' : ''}',
      if (s.voted && s.votedBy != null)
        'Vote marked by ${s.votedBy}'
            '${s.votedAt != null ? ', ${formatDateTime(s.votedAt)}' : ''}',
    ];

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Color(0xFFF7F9FB),
        border: Border(top: BorderSide(color: line)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StanceSwitch(
            stance: s.stance,
            onChanged: (next) => _setStance(context, next),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _StageButton(
                  done: s.arrived || s.voted,
                  color: arrivedBlue,
                  onColor: Colors.white,
                  icon: Icons.directions_walk_rounded,
                  title: 'Arrived',
                  todo: 'Mark arrived',
                  doneText: formatTime(s.arrivedAt ?? s.votedAt),
                  onTap: () => _arrival(context),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StageButton(
                  done: s.voted,
                  color: brand,
                  onColor: Colors.white,
                  icon: Icons.how_to_vote_rounded,
                  title: 'Voted',
                  todo: 'Mark voted',
                  doneText: formatTime(s.votedAt),
                  onTap: () => _vote(context),
                ),
              ),
            ],
          ),
          if (log.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final l in log)
              Padding(
                padding: const EdgeInsets.only(bottom: 2, left: 2),
                child: Text(l, style: txt(12, color: muted)),
              ),
          ],
          const SizedBox(height: 12),
          _CallPanel(app: app, voter: voter, status: s),
          const SizedBox(height: 12),
          if (voter.address.isNotEmpty)
            _InfoLine(Icons.home_rounded, voter.address),
          if (voter.box.isNotEmpty) _InfoLine(Icons.inbox_rounded, voter.box),
          _CodeLine(app: app, voter: voter, status: s),
          if (voter.isAdded) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.person_add_alt_1_rounded,
                    size: 17, color: violet),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Added on the app by ${voter.addedBy}'
                    '${voter.addedAt != null ? ', ${formatDateTime(voter.addedAt)}' : ''}',
                    style: txt(12.5, color: muted),
                  ),
                ),
                if (app.isAdmin ||
                    voter.addedByEmail == app.repo.userEmail.toLowerCase())
                  TextButton(
                    onPressed: () => _remove(context),
                    child: Text('Remove',
                        style: txt(13, weight: FontWeight.w700, color: coral)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Call card inside the open person: dial, log a call made elsewhere, and
/// see the last result.
class _CallPanel extends StatelessWidget {
  const _CallPanel({
    required this.app,
    required this.voter,
    required this.status,
  });

  final AppState app;
  final Voter voter;
  final VoterStatus status;

  @override
  Widget build(BuildContext context) {
    final s = status;
    if (voter.phone.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: line),
        ),
        child: Row(
          children: [
            const Icon(Icons.phone_disabled_rounded, color: faint, size: 20),
            const SizedBox(width: 10),
            Text('No phone number on the list',
                style: txt(13.5, color: muted)),
          ],
        ),
      );
    }
    final (fg, soft, icon, label) = callLook(s);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: line),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: soft, shape: BoxShape.circle),
            child: Icon(icon, color: fg, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(voter.phone,
                    style: numStyle(16, color: ink, weight: FontWeight.w700)),
                if (voter.phone2.isNotEmpty)
                  InkWell(
                    onTap: () => startCall(context, app, voter,
                        number: voter.phone2),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text('Also ${voter.phone2}  ·  tap to call',
                          style: txt(12.5,
                              weight: FontWeight.w600, color: brand)),
                    ),
                  ),
                const SizedBox(height: 3),
                Text(
                  s.called
                      ? '$label${s.callCount > 1 ? ', ${s.callCount} calls' : ''}'
                          '${s.callAt != null ? ', last ${formatDateTime(s.callAt)}' : ''}'
                          '${s.callBy != null ? ' by ${s.callBy}' : ''}'
                      : 'Not called yet',
                  style: txt(12.5, color: s.called ? fg : muted),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => app.askCallOutcome(voter.nid),
            child: Text('Log',
                style: txt(14, weight: FontWeight.w700, color: muted)),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: lagoon,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            onPressed: () => startCall(context, app, voter),
            icon: const Icon(Icons.call_rounded, size: 18),
            label: const Text('Call'),
          ),
        ],
      ),
    );
  }
}

class _StageButton extends StatelessWidget {
  const _StageButton({
    required this.done,
    required this.color,
    required this.onColor,
    required this.icon,
    required this.title,
    required this.todo,
    required this.doneText,
    required this.onTap,
  });

  final bool done;
  final Color color;
  final Color onColor;
  final IconData icon;
  final String title;
  final String todo;
  final String doneText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = done ? onColor : color;
    final label = done ? title : todo;
    final sub = done ? (doneText.isEmpty ? 'Done' : doneText) : 'Tap';
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 92,
      decoration: BoxDecoration(
        color: done ? color : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: done ? color : color.withValues(alpha: 0.45),
          width: 1.6,
        ),
        boxShadow: done
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.30),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(done ? Icons.check_circle_rounded : icon,
                    color: fg, size: 26),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: txt(13.5, weight: FontWeight.w800, color: fg),
                ),
                const SizedBox(height: 1),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: fontFamily,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: done ? onColor.withValues(alpha: 0.85) : faint,
                    fontFeatures: tabular,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: faint),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: txt(13, color: muted, height: 1.35)),
          ),
        ],
      ),
    );
  }
}

/// Staff code inside the open person, with a button to add or change it.
class _CodeLine extends StatelessWidget {
  const _CodeLine(
      {required this.app, required this.voter, required this.status});
  final AppState app;
  final Voter voter;
  final VoterStatus status;

  @override
  Widget build(BuildContext context) {
    final s = status;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: line),
      ),
      child: Row(
        children: [
          const Icon(Icons.badge_outlined, size: 19, color: muted),
          const SizedBox(width: 10),
          Expanded(
            child: s.hasCode
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.code,
                          style: txt(15, weight: FontWeight.w800, color: ink)),
                      if (s.codeBy != null)
                        Text('Staff code, added by ${s.codeBy}',
                            style: txt(11.5, color: muted)),
                    ],
                  )
                : Text('No staff code yet', style: txt(13.5, color: muted)),
          ),
          TextButton(
            onPressed: () => editStaffCode(context, app, voter, s),
            child: Text(s.hasCode ? 'Edit' : 'Add code',
                style: txt(14, weight: FontWeight.w700, color: brand)),
          ),
        ],
      ),
    );
  }
}
