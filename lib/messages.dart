import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'theme.dart';

void _toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

// Meldet ein Gesuch, einen Verein oder eine Unterhaltung an den Betreiber.
Future<void> reportContent(BuildContext context, String type, String id) async {
  final user = db.auth.currentUser;
  if (user == null) {
    _toast(context, 'Bitte melde dich zuerst im Bereich Profil an.');
    return;
  }
  final reason = await showDialog<String>(context: context, builder: (_) => const _ReportDialog());
  if (reason == null || !context.mounted) return;
  try {
    await db.from('reports').insert({'reporter_id': user.id, 'target_type': type, 'target_id': id, 'reason': reason});
    if (context.mounted) _toast(context, 'Danke. Deine Meldung ist eingegangen und wird geprüft.');
  } catch (e) {
    if (context.mounted) _toast(context, friendlyError(e));
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();
  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _reason = TextEditingController();
  bool _showError = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Inhalt melden'),
        content: TextField(
          controller: _reason,
          maxLines: 4,
          maxLength: 1000,
          decoration: InputDecoration(
            labelText: 'Was ist das Problem?',
            errorText: _showError ? 'Bitte beschreibe das Problem in mindestens 5 Zeichen.' : null,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
          FilledButton(
            onPressed: () {
              final text = _reason.text.trim();
              if (text.length < 5) {
                setState(() => _showError = true);
                return;
              }
              Navigator.pop(context, text);
            },
            child: const Text('Melden'),
          ),
        ],
      );
}

// Startet (oder öffnet) eine Unterhaltung mit dem Verein, der ein Gesuch eingestellt hat.
Future<void> startConversation(BuildContext context, {required String otherClubId, required String otherClubName, String? postId, String? pitchId}) async {
  final user = db.auth.currentUser;
  if (user == null) {
    _toast(context, 'Bitte melde dich zuerst im Bereich Profil an.');
    return;
  }
  try {
    final memberships = await db.from('club_memberships').select('club_id, clubs(name, status)').eq('user_id', user.id);
    final names = <String, String>{};
    for (final m in (memberships as List)) {
      final c = m['clubs'];
      if (c is Map && c['status'] == 'approved' && '${m['club_id']}' != otherClubId) {
        names['${m['club_id']}'] = '${c['name']}';
      }
    }
    if (!context.mounted) return;
    if (names.isEmpty) {
      _toast(context, 'Für Nachrichten brauchst du einen aktiven Verein.');
      return;
    }
    final String myClub;
    if (names.length == 1) {
      myClub = names.keys.first;
    } else {
      final labels = names.values.toList();
      final chosen = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Als welcher Verein schreibst du?'),
          children: [for (final l in labels) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, l), child: Text(l))],
        ),
      );
      if (chosen == null) return;
      myClub = names.entries.firstWhere((e) => e.value == chosen).key;
    }
    final base = db.from('conversations').select('id').eq('club_a', myClub).eq('club_b', otherClubId);
    final existing = await (pitchId != null ? base.eq('pitch_id', pitchId) : base.eq('post_id', postId ?? '')).maybeSingle();
    final String conversationId;
    if (existing != null) {
      conversationId = '${existing['id']}';
    } else {
      final created = await db.from('conversations').insert({'club_a': myClub, 'club_b': otherClubId, if (postId != null) 'post_id': postId, if (pitchId != null) 'pitch_id': pitchId}).select('id').single();
      conversationId = '${created['id']}';
    }
    if (!context.mounted) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => ChatScreen(conversationId: conversationId, title: otherClubName)));
  } catch (e) {
    if (context.mounted) _toast(context, friendlyError(e));
  }
}

class _ConversationItem {
  _ConversationItem(this.id, this.otherName, this.myName);
  final String id, otherName, myName;
}

class MessagesTab extends StatefulWidget {
  const MessagesTab({super.key});
  @override
  State<MessagesTab> createState() => _MessagesTabState();
}

class _MessagesTabState extends State<MessagesTab> {
  late Future<List<_ConversationItem>> _future;
  StreamSubscription<AuthState>? _sub;

  @override
  void initState() {
    super.initState();
    _future = _load();
    _sub = db.auth.onAuthStateChange.listen((_) {
      if (mounted) _refresh();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _refresh() => setState(() => _future = _load());

  Future<List<_ConversationItem>> _load() async {
    final user = db.auth.currentUser;
    if (user == null) return <_ConversationItem>[];
    final memberships = await db.from('club_memberships').select('club_id').eq('user_id', user.id);
    final mine = {for (final m in (memberships as List)) '${m['club_id']}'};
    final rows = await db
        .from('conversations')
        .select('id, club_a, club_b, created_at, a:clubs!conversations_club_a_fkey(name), b:clubs!conversations_club_b_fkey(name)')
        .order('created_at', ascending: false);
    final items = <_ConversationItem>[];
    for (final r in (rows as List)) {
      final a = '${r['club_a']}';
      final b = '${r['club_b']}';
      if (!mine.contains(a) && !mine.contains(b)) continue;
      final other = mine.contains(a) ? r['b'] : r['a'];
      final own = mine.contains(a) ? r['a'] : r['b'];
      items.add(_ConversationItem('${r['id']}', other is Map ? '${other['name']}' : 'Verein', own is Map ? '${own['name']}' : ''));
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    if (db.auth.currentUser == null) {
      return ListView(padding: const EdgeInsets.all(16), children: const [
        Text('Nachrichten', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
        SizedBox(height: 12),
        InfoBox(title: 'Anmeldung nötig', body: 'Melde dich im Bereich Profil an, um Nachrichten mit anderen Vereinen zu schreiben.'),
      ]);
    }
    return RefreshIndicator(
      onRefresh: () async {
        _refresh();
        try {
          await _future;
        } catch (_) {}
      },
      child: FutureBuilder<List<_ConversationItem>>(
        future: _future,
        builder: (context, snap) {
          final children = <Widget>[
            Row(children: [
              const Expanded(child: Text('Nachrichten', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800))),
              TextButton(onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const BlockedClubsScreen())), child: const Text('Blockierte Vereine')),
            ]),
            const SizedBox(height: 12),
          ];
          if (snap.connectionState != ConnectionState.done) {
            children.add(const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator())));
          } else if (snap.hasError) {
            children.add(const InfoBox(title: 'Laden nicht möglich', body: 'Prüfe deine Internetverbindung und ziehe die Seite zum Aktualisieren nach unten.'));
          } else {
            final items = snap.data ?? <_ConversationItem>[];
            if (items.isEmpty) {
              children.add(const InfoBox(title: 'Noch keine Nachrichten', body: 'Tippe bei einem Spielgesuch auf Details und dann auf Nachricht senden, um einen anderen Verein anzuschreiben.'));
            }
            for (final c in items) {
              children.add(Card(
                child: ListTile(
                  leading: CircleAvatar(backgroundColor: isDark(context) ? AppColors.panelHigh : const Color(0xFFE6F4EC), child: Icon(Icons.chat_bubble_outline, color: accent(context))),
                  title: Text(c.otherName, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(c.myName.isEmpty ? '' : 'als ${c.myName}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => ChatScreen(conversationId: c.id, title: c.otherName)));
                    if (mounted) _refresh();
                  },
                ),
              ));
            }
          }
          return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: children);
        },
      ),
    );
  }
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.conversationId, required this.title});
  final String conversationId, title;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _messages = <Map<String, dynamic>>[];
  Timer? _timer;
  RealtimeChannel? _channel;
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _channel = db
        .channel('chat-${widget.conversationId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'conversation_id', value: widget.conversationId),
          callback: (_) => _load(),
        )
        .subscribe();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_channel != null) db.removeChannel(_channel!);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await db.from('messages').select('id, sender_id, body, created_at').eq('conversation_id', widget.conversationId).order('created_at');
      if (!mounted) return;
      final list = List<Map<String, dynamic>>.from(rows as List);
      final grew = list.length != _messages.length;
      setState(() {
        _messages = list;
        _loading = false;
        _error = null;
      });
      if (grew) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Nachrichten konnten nicht geladen werden.';
      });
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    final user = db.auth.currentUser;
    if (text.isEmpty || user == null || _sending) return;
    setState(() => _sending = true);
    try {
      await db.from('messages').insert({'conversation_id': widget.conversationId, 'sender_id': user.id, 'body': text});
      _input.clear();
      await _load();
    } catch (e) {
      if (mounted) _toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _block() async {
    final user = db.auth.currentUser;
    if (user == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Verein blockieren?'),
        content: const Text('Ihr könnt euch danach keine Nachrichten mehr schicken. Du kannst die Blockierung unter Nachrichten, Blockierte Vereine, wieder aufheben.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Blockieren')),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      final conv = await db.from('conversations').select('club_a, club_b').eq('id', widget.conversationId).single();
      final memberships = await db.from('club_memberships').select('club_id').eq('user_id', user.id);
      final mine = {for (final m in (memberships as List)) '${m['club_id']}'};
      final a = '${conv['club_a']}';
      final b = '${conv['club_b']}';
      final blocker = mine.contains(a) ? a : b;
      final blocked = blocker == a ? b : a;
      await db.from('club_blocks').insert({'blocker_club': blocker, 'blocked_club': blocked});
      if (!mounted) return;
      _toast(context, 'Verein blockiert.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) _toast(context, friendlyError(e));
    }
  }

  String _time(String raw) {
    final t = DateTime.tryParse(raw)?.toLocal();
    if (t == null) return '';
    return '${t.day}.${t.month}. ${t.hour}:${t.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final myId = db.auth.currentUser?.id;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'report') reportContent(context, 'conversation', widget.conversationId);
              if (v == 'block') _block();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'report', child: Text('Unterhaltung melden')),
              PopupMenuItem(value: 'block', child: Text('Verein blockieren')),
            ],
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : (_error != null && _messages.isEmpty)
                  ? Padding(padding: const EdgeInsets.all(16), child: InfoBox(title: 'Laden nicht möglich', body: _error!))
                  : _messages.isEmpty
                      ? const Padding(padding: EdgeInsets.all(16), child: InfoBox(title: 'Noch keine Nachricht', body: 'Schreibe die erste Nachricht an diesen Verein.'))
                      : ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.all(12),
                          itemCount: _messages.length,
                          itemBuilder: (context, i) {
                            final m = _messages[i];
                            final mine = m['sender_id'] == myId;
                            return Align(
                              alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.symmetric(vertical: 4),
                                padding: const EdgeInsets.all(12),
                                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                                decoration: BoxDecoration(color: mine ? (isDark(context) ? AppColors.panelHigh : const Color(0xFFD6EFE1)) : (isDark(context) ? AppColors.panel : Colors.white),
          border: isDark(context) ? Border.all(color: (mine ? AppColors.neon : AppColors.neonCyan).withValues(alpha: 0.5)) : null, borderRadius: BorderRadius.circular(14)),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('${m['body']}'),
                                  const SizedBox(height: 4),
                                  Text(_time('${m['created_at']}'), style: const TextStyle(fontSize: 11, color: Colors.black45)),
                                ]),
                              ),
                            );
                          },
                        ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 2000,
                  decoration: InputDecoration(
                    hintText: 'Nachricht schreiben',
                    counterText: '',
                    filled: true,
                    fillColor: fieldColor(context),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: _sending ? null : _send, icon: const Icon(Icons.send)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class BlockedClubsScreen extends StatefulWidget {
  const BlockedClubsScreen({super.key});
  @override
  State<BlockedClubsScreen> createState() => _BlockedClubsScreenState();
}

class _BlockedClubsScreenState extends State<BlockedClubsScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await db.from('club_blocks').select('blocker_club, blocked_club, blocked:clubs!club_blocks_blocked_club_fkey(name)');
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> _unblock(Map<String, dynamic> row) async {
    try {
      await db.from('club_blocks').delete().eq('blocker_club', '${row['blocker_club']}').eq('blocked_club', '${row['blocked_club']}');
      if (!mounted) return;
      setState(() => _future = _load());
    } catch (e) {
      if (mounted) _toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Blockierte Vereine')),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return const Padding(padding: EdgeInsets.all(16), child: InfoBox(title: 'Laden nicht möglich', body: 'Prüfe deine Internetverbindung.'));
            final rows = snap.data ?? <Map<String, dynamic>>[];
            if (rows.isEmpty) return const Padding(padding: EdgeInsets.all(16), child: InfoBox(title: 'Keine Blockierungen', body: 'Du hast keinen Verein blockiert.'));
            return ListView(padding: const EdgeInsets.all(16), children: [
              for (final r in rows)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.block),
                    title: Text(r['blocked'] is Map ? '${(r['blocked'] as Map)['name']}' : 'Verein'),
                    trailing: TextButton(onPressed: () => _unblock(r), child: const Text('Aufheben')),
                  ),
                ),
            ]);
          },
        ),
      );
}
