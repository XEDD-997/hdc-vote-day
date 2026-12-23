import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final repo = app.repo;
    final myKey = emailKey(repo.userEmail);
    // People who already have access never show as waiting.
    final requests = app.requests.entries
        .where((r) => !app.allowed.containsKey(r.key))
        .toList()
      ..sort((a, b) => (a.value.at ?? 0).compareTo(b.value.at ?? 0));
    final team = app.allowed.entries.toList()
      ..sort((a, b) {
        if (a.value != b.value) return a.value == 'admin' ? -1 : 1;
        return a.key.compareTo(b.key);
      });
    final meta = app.meta;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
      children: [
        if (repo.isDemo)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              'Test mode: approving people works once the app is connected '
              'to Firebase. Everything here stays on this phone.',
              style: TextStyle(fontFamily: fontFamily, color: muted, height: 1.4),
            ),
          ),
        SectionTitle('Waiting for approval',
            trailing: requests.isEmpty ? null : '${requests.length}'),
        _Card(
          children: requests.isEmpty
              ? const [
                  Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No one is waiting.',
                        style: TextStyle(color: muted)),
                  ),
                ]
              : [
                  for (final r in requests)
                    ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: goldSoft,
                        child: Icon(Icons.person_outline_rounded,
                            color: goldInk),
                      ),
                      title: Text(r.value.name.isEmpty
                          ? r.value.email
                          : r.value.name),
                      subtitle: Text(r.value.email.isEmpty
                          ? emailFromKey(r.key)
                          : r.value.email),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Dismiss',
                            icon: const Icon(Icons.close),
                            onPressed: () => runAction(
                                context,
                                repo.dismissRequest(
                                    emailFromKey(r.key))),
                          ),
                          FilledButton(
                            onPressed: () => runAction(
                                context,
                                repo.setAccess(
                                    emailFromKey(r.key), 'volunteer')),
                            child: const Text('Approve'),
                          ),
                        ],
                      ),
                    ),
                ],
        ),
        SectionTitle('Team', trailing: '${team.length} people'),
        _Card(
          children: [
            for (final m in team)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor:
                      m.value == 'admin' ? brandDeep : brandSoft,
                  child: Icon(
                    m.value == 'admin'
                        ? Icons.admin_panel_settings
                        : Icons.person,
                    color: m.value == 'admin' ? mint : brand,
                  ),
                ),
                title: Text(emailFromKey(m.key)),
                subtitle: Text(m.key == myKey
                    ? '${m.value} (you)'
                    : m.value),
                trailing: m.key == myKey
                    ? null
                    : PopupMenuButton<String>(
                        onSelected: (choice) async {
                          final email = emailFromKey(m.key);
                          if (choice == 'remove') {
                            final ok = await confirmDialog(
                              context,
                              title: 'Remove access?',
                              body:
                                  '$email will no longer see or change the list.',
                              ok: 'Remove',
                              danger: true,
                            );
                            if (!ok || !context.mounted) return;
                            runAction(context, repo.setAccess(email, null));
                          } else {
                            runAction(context, repo.setAccess(email, choice));
                          }
                        },
                        itemBuilder: (context) => [
                          if (m.value != 'admin')
                            const PopupMenuItem(
                                value: 'admin', child: Text('Make admin')),
                          if (m.value != 'volunteer')
                            const PopupMenuItem(
                                value: 'volunteer',
                                child: Text('Make volunteer')),
                          const PopupMenuItem(
                              value: 'remove', child: Text('Remove access')),
                        ],
                      ),
              ),
            const Divider(height: 1),
            _AddMember(app: app),
          ],
        ),
        const SectionTitle('The list'),
        _Card(
          children: [
            ListTile(
              leading: const Icon(Icons.people_outline),
              title: const Text('People on the list'),
              trailing: Text('${app.active.length}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: Text('Version ${meta.version}'),
              subtitle: Text(
                  'Updated ${formatDateTime(meta.updatedAt)}'
                  '${meta.source.isEmpty ? '' : ' from ${meta.source}'}'),
            ),
            SwitchListTile(
              secondary: Icon(meta.locked ? Icons.lock : Icons.lock_open),
              title: const Text('Go live (lock the list)'),
              subtitle: Text(meta.locked
                  ? 'Locked. List updates and clearing test data are blocked.'
                  : 'Practice period. You can update the list and clear practice marks.'),
              value: meta.locked,
              onChanged: (v) async {
                final ok = await confirmDialog(
                  context,
                  title: v ? 'Go live?' : 'Unlock the list?',
                  body: v
                      ? 'This locks the list for voting day. Clearing practice '
                          'marks and uploading a new list are blocked until '
                          'you unlock.'
                      : 'Unlocking allows list uploads and clearing marks. '
                          'Only do this if you really need to.',
                  ok: v ? 'Go live' : 'Unlock',
                  danger: !v,
                );
                if (ok && context.mounted) {
                  runAction(context, repo.setLocked(v));
                }
              },
            ),
          ],
        ),
        const SectionTitle('Practice data'),
        _Card(
          children: [
            ListTile(
              enabled: !meta.locked,
              leading: const Icon(Icons.restart_alt_rounded, color: coral),
              title: const Text('Clear practice arrivals and votes'),
              subtitle: const Text(
                  'Removes every Arrived and Voted mark. Pledges, remarks and '
                  'special requests stay.'),
              onTap: () async {
                final ok = await confirmDialog(
                  context,
                  title: 'Clear arrivals and votes?',
                  body:
                      'All ${app.stats.arrived} arrivals and ${app.stats.voted} '
                      'votes will be removed for everyone. This cannot be undone.',
                  ok: 'Clear',
                  danger: true,
                );
                if (!ok || !context.mounted) return;
                final messenger = ScaffoldMessenger.of(context);
                try {
                  final n = await repo.clearArrivals(app.status);
                  messenger.showSnackBar(
                      SnackBar(content: Text('Cleared marks for $n people')));
                } catch (e) {
                  messenger.showSnackBar(
                      SnackBar(content: Text('Could not clear: $e')));
                }
              },
            ),
            const Divider(height: 1),
            ListTile(
              enabled: !meta.locked,
              leading: const Icon(Icons.phone_disabled_rounded, color: coral),
              title: const Text('Clear practice calls'),
              subtitle: const Text(
                  'Removes every logged call. Pledged and opposed stay.'),
              onTap: () async {
                final ok = await confirmDialog(
                  context,
                  title: 'Clear the call log?',
                  body: 'All ${app.stats.called} logged calls will be removed '
                      'for everyone. This cannot be undone.',
                  ok: 'Clear',
                  danger: true,
                );
                if (!ok || !context.mounted) return;
                final messenger = ScaffoldMessenger.of(context);
                try {
                  final n = await repo.clearCalls(app.status);
                  messenger.showSnackBar(
                      SnackBar(content: Text('Cleared calls for $n people')));
                } catch (e) {
                  messenger.showSnackBar(
                      SnackBar(content: Text('Could not clear: $e')));
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: Column(children: children),
      ),
    );
  }
}

class _AddMember extends StatefulWidget {
  const _AddMember({required this.app});
  final AppState app;

  @override
  State<_AddMember> createState() => _AddMemberState();
}

class _AddMemberState extends State<_AddMember> {
  final _email = TextEditingController();
  String _role = 'volunteer';

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _add() {
    final email = _email.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid email address')));
      return;
    }
    runAction(context, widget.app.repo.setAccess(email, _role));
    _email.clear();
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('$email can now sign in as $_role')));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Add someone by email',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration:
                field(hint: 'name@example.com', icon: Icons.alternate_email),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              DropdownButton<String>(
                value: _role,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 'volunteer', child: Text('Volunteer')),
                  DropdownMenuItem(value: 'admin', child: Text('Admin')),
                ],
                onChanged: (v) => setState(() => _role = v ?? 'volunteer'),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _add,
                icon: const Icon(Icons.person_add),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'They create their own account in the app with this email.',
            style: TextStyle(fontSize: 12, color: muted),
          ),
        ],
      ),
    );
  }
}
