import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_legal.dart';
import 'club.dart';
import 'config.dart';
import 'geo.dart';
import 'manage.dart';
import 'messages.dart';
import 'models.dart';
import 'events.dart';
import 'anleitung.dart';
import 'push.dart';
import 'online.dart';
import 'saison.dart';
import 'mehr.dart';
import 'ticker.dart';
import 'aushilfen.dart';
import 'merkliste.dart';
import 'mitteilungen.dart';
import 'share.dart';
import 'sports.dart';
import 'stats.dart';
import 'tippspiel.dart';
import 'pitches.dart';
import 'theme.dart';
import 'transfers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadThemeMode();
  await loadSport();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  trackVisit();
  initPush();
  runApp(const FussballBoerseApp());
}

class FussballBoerseApp extends StatelessWidget {
  const FussballBoerseApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<AppPalette>(
        valueListenable: paletteNotifier,
        builder: (context, palette, _) => MaterialApp(
          key: ValueKey<String>(palette.id),
          title: 'Fußball-Börse Deutschland',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: palette.dark ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) => DecoratedBox(
            decoration: isDark(context)
                ? BoxDecoration(gradient: LinearGradient(begin: AppColors.bgBegin, end: AppColors.bgEnd, colors: AppColors.bg))
                : const BoxDecoration(color: Color(0xFFDDE7E1)),
            child: Stack(children: [
              if (isDark(context)) const Positioned.fill(child: GlassGlow()),
              Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: child),
              ),
              const Positioned.fill(child: SaisonOverlay()),
            ]),
          ),
          home: const HomeScreen(),
        ),
      );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  String _query = '';
  String _kind = 'Alle';
  String _state = 'Alle Bundesländer';
  late Future<List<Offer>> _future;
  Set<String> _myClubs = <String>{};
  StreamSubscription<AuthState>? _sub;

  @override
  void initState() {
    super.initState();
    _future = _loadOffers();
    ensureProfile();
    Geo.init().then((_) {
      if (mounted) setState(() {});
    }).catchError((_) {});
    _loadMyClubs();
    _sub = db.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.signedIn) ensureProfile();
      if (state.event == AuthChangeEvent.passwordRecovery) _askNewPassword();
      _loadMyClubs();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _askNewPassword() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    final ok = await showDialog<bool>(context: context, barrierDismissible: false, builder: (_) => const _NewPasswordDialog());
    if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dein neues Passwort ist gespeichert.')));
    }
  }

  Future<List<Offer>> _loadOffers() async {
    final rows = await db.from('match_posts').select(offerColumns).eq('status', 'open').gte('match_date', isoDate(DateTime.now())).order('match_date');
    return (rows as List).map((r) => Offer.fromMap(r as Map<String, dynamic>)).toList();
  }

  void _reload() => setState(() => _future = _loadOffers());

  Future<void> _loadMyClubs() async {
    final user = db.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _myClubs = <String>{});
      return;
    }
    try {
      final rows = await db.from('club_memberships').select('club_id').eq('user_id', user.id);
      final ids = {for (final r in (rows as List)) '${r['club_id']}'};
      if (mounted) setState(() => _myClubs = ids);
    } catch (_) {
      // Die Liste wird beim nächsten Wechsel erneut versucht.
    }
  }

  String? _distLabel(Offer o) {
    final d = Geo.distanceKm(Geo.myPlz, o.plz);
    return d == null ? null : 'ca. ${d.round()} km entfernt';
  }

  Future<void> _pickLocation() async {
    final changed = await showLocationDialog(context);
    if (changed && mounted) setState(() {});
  }

  void _openNearby() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NearbyClubsScreen())).then((_) {
        if (mounted) setState(() {});
      });

  bool _matches(Offer o) {
    final text = '${o.club} ${o.team} ${o.city} ${o.state} ${o.notes}'.toLowerCase();
    final stateOk = _state == 'Alle Bundesländer' || o.state == _state;
    final kindOk = _kind == 'Alle' || o.kindLabel == _kind;
    var radiusOk = true;
    if (Geo.radiusKm != null && Geo.myPlz != null) {
      final d = Geo.distanceKm(Geo.myPlz, o.plz);
      radiusOk = d != null && d <= Geo.radiusKm!;
    }
    return text.contains(_query.toLowerCase()) && stateOk && kindOk && radiusOk && sportMatches(o.sport);
  }

  Future<void> _pickState() async {
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Bundesland'),
        children: [
          for (final s in ['Alle Bundesländer', ...bundeslaender]) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, s), child: Text(s)),
        ],
      ),
    );
    if (result != null) setState(() => _state = result);
  }

  Future<void> _newOffer() async {
    if (db.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bitte melde dich zuerst im Bereich Profil an.')));
      setState(() => _tab = 4);
      return;
    }
    final created = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const CreatePostScreen()));
    if (created == true && mounted) {
      _reload();
      setState(() => _tab = 0);
    }
  }

  Future<void> _edit(Offer o) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EditPostScreen(offer: o)));
    if (changed == true && mounted) {
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Änderungen gespeichert.')));
    }
  }

  Future<void> _delete(Offer o) async {
    final done = await confirmDeleteOffer(context, o);
    if (done && mounted) {
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Spielgesuch gelöscht.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return _scaffold(context);
  }

  Widget _scaffold(BuildContext context) => Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: const SportHeader(),
          actions: const [HelpButton(), NotificationBell()],
        ),
        body: _swipeSports(_sceneSync(IndexedStack(index: _tab, children: [
          ValueListenableBuilder<String>(valueListenable: sportNotifier, builder: (_, __, ___) => _homeView()),
          const TransferTab(),
          const ClubTab(),
          const MessagesTab(),
          const ProfileTab(),
        ]))),
        floatingActionButton: _tab == 0
            ? FloatingActionButton.extended(heroTag: null, onPressed: _newOffer, icon: const Icon(Icons.add), label: const Text('Spiel anbieten'))
            : null,
        bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
          const Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.only(left: 8, bottom: 4), child: OnlineBadge())),
          if (_tab == 0) const NewsTicker(),
          NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (value) => setState(() => _tab = value),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Start'),
            NavigationDestination(icon: Icon(Icons.swap_horiz), selectedIcon: Icon(Icons.swap_horizontal_circle), label: 'Transfers'),
            NavigationDestination(icon: Icon(Icons.shield_outlined), selectedIcon: Icon(Icons.shield), label: 'Verein'),
            NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat), label: 'Nachrichten'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
          ],
        ),
        ]),
      );

  Widget _swipeSports(Widget child) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (d) {
          if (_tab > 1) return;
          final v = d.primaryVelocity ?? 0;
          if (v < -300) {
            cycleSport(1);
          } else if (v > 300) {
            cycleSport(-1);
          }
        },
        child: child,
      );

  Widget _sceneSync(Widget child) {
    final scene = const [0, 2, 1, 2, 1][_tab];
    if (neonSceneNotifier.value != scene) {
      WidgetsBinding.instance.addPostFrameCallback((_) => neonSceneNotifier.value = scene);
    }
    return child;
  }

  Widget _homeView() => RefreshIndicator(
        onRefresh: () async {
          _reload();
          try {
            await _future;
          } catch (_) {}
        },
        child: FutureBuilder<List<Offer>>(
          future: _future,
          builder: (context, snap) {
            final children = <Widget>[_hero(), const SizedBox(height: 16), const TippEntryCard(), const SizedBox(height: 16), const AushilfenEntryCard(), const SizedBox(height: 16), const MehrEntryCard(), const SizedBox(height: 16), const ClubOfMonthCard(), _filters()];
            if (snap.connectionState != ConnectionState.done) {
              children.add(const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())));
            } else if (snap.hasError) {
              children.add(const Padding(
                padding: EdgeInsets.only(top: 16),
                child: InfoBox(title: 'Laden nicht möglich', body: 'Die Einträge konnten nicht geladen werden. Prüfe deine Internetverbindung und ziehe die Liste zum Aktualisieren nach unten.'),
              ));
            } else {
              final all = snap.data ?? <Offer>[];
              final offers = all.where(_matches).toList();
              children.add(SectionTitle('Aktuelle Spielgesuche', trailing: '${offers.length} ${offers.length == 1 ? 'Eintrag' : 'Einträge'}'));
              if (offers.isEmpty) {
                children.add(InfoBox(
                  title: all.isEmpty ? 'Noch keine Spielgesuche' : 'Nichts gefunden',
                  body: all.isEmpty ? 'Sobald Vereine Spiele einstellen, erscheinen sie hier.' : 'Ändere Suchbegriff oder Filter.',
                ));
              } else {
                children.addAll(offers.map(_offerCard));
              }
            }
            return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 16, 16, 110), children: children);
          },
        ),
      );

  Widget _hero() => PitchHero(
        badge: 'KOSTENLOS FÜR ALLE VEREINE',
        title: 'Dein nächster Gegner ist nur einen Klick entfernt.',
        subtitle: 'Testspiele anbieten, Ersatzgegner finden und Spieler suchen – bundesweit.',
        child: Wrap(spacing: 10, runSpacing: 10, children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: isDark(context) ? Colors.black : AppColors.deep),
            onPressed: _newOffer,
            icon: const Icon(Icons.add),
            label: const Text('Spiel anbieten'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70)),
            onPressed: () => setState(() => _tab = 1),
            icon: const Icon(Icons.swap_horiz),
            label: const Text('Transfermarkt'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70)),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PitchMarketScreen())),
            icon: const Icon(Icons.stadium_outlined),
            label: const Text('Platzbörse'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70)),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const HallEventsScreen())),
            icon: const Icon(Icons.emoji_events_outlined),
            label: const Text('Hallen-Events'),
          ),
        ]),
      );

  Widget _filters() => AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Verein, Ort oder Stichwort',
              filled: true,
              fillColor: fieldColor(context),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final k in ['Alle', 'Gegner gesucht', 'Spiel angeboten']) ChoiceChip(label: Text(k), selected: _kind == k, onSelected: (_) => setState(() => _kind = k)),
          ]),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 4, children: [
            ActionChip(avatar: const Icon(Icons.map_outlined, size: 18), label: Text(_state), onPressed: _pickState),
            ActionChip(
              avatar: const Icon(Icons.my_location, size: 18),
              label: Text(Geo.myPlz == null ? 'Standort (PLZ) festlegen' : 'PLZ ${Geo.myPlz} · ${Geo.radiusKm == null ? 'ohne Umkreis' : '${Geo.radiusKm!.round()} km'}'),
              onPressed: _pickLocation,
            ),
            ActionChip(avatar: const Icon(Icons.groups_2_outlined, size: 18), label: const Text('Vereine in der Nähe'), onPressed: _openNearby),
          ]),
        ]),
      );

  Widget _offerCard(Offer o) {
    final mine = _myClubs.contains(o.clubId);
    return AppCard(
      accent: o.seeksOpponent ? AppColors.green : AppColors.blue,
      onTap: () => _openDetails(o),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Crest(o.club),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.club, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5)),
              const SizedBox(height: 2),
              Text(o.team, style: const TextStyle(color: AppColors.muted, fontSize: 13.5)),
            ]),
          ),
          TagChip(o.kindLabel, color: o.seeksOpponent ? AppColors.green : AppColors.blue),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          InfoPill(sportIcon(o.sport), o.sport),
          InfoPill(Icons.calendar_month_outlined, o.date),
          InfoPill(Icons.location_on_outlined, '${o.city} · ${o.state}'),
          if (_distLabel(o) != null) InfoPill(Icons.near_me_outlined, _distLabel(o)!),
        ]),
        if (o.notes.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(o.notes, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.35)),
        ],
        if (mine)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('Dein Verein', style: TextStyle(color: accent(context), fontWeight: FontWeight.w700, fontSize: 12.5)),
          ),
      ]),
    );
  }

  void _openDetails(Offer o) {
    final mine = _myClubs.contains(o.clubId);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark(context) ? AppColors.panel : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Crest(o.club, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o.club, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19)),
                  Text(o.team, style: const TextStyle(color: AppColors.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            TagChip(o.kindLabel, color: o.seeksOpponent ? AppColors.green : AppColors.blue),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              InfoPill(Icons.calendar_month_outlined, o.date),
              InfoPill(Icons.location_on_outlined, '${o.city} · ${o.state}'),
            ]),
            if (o.notes.isNotEmpty) ...[const SizedBox(height: 14), Text(o.notes, style: const TextStyle(height: 1.4))],
            const SizedBox(height: 20),
            ShareButtons(
              text: '📣 ${o.kindLabel}: ${o.club}${o.team.isEmpty ? '' : ' (${o.team})'} am ${o.date} in ${o.city}.\n\nAlle Gesuche, kostenlos in der Fußball-Börse: ${regionUrl(o.state, football: o.sport == 'Fußball')}',
            ),
            const SizedBox(height: 10),
            if (mine)
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _edit(o);
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Bearbeiten'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFE5534B)),
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _delete(o);
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Löschen'),
                  ),
                ),
              ])
            else ...[
              if (o.rawKind != 'reschedule_contact') ...[
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    requestMatch(context, o);
                  },
                  icon: const Icon(Icons.handshake_outlined),
                  label: const Text('Spiel anfragen'),
                ),
                const SizedBox(height: 8),
              ],
              SaveOfferButton(postId: o.id),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  startConversation(context, otherClubId: o.clubId, otherClubName: o.club, postId: o.id);
                },
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Nachricht senden'),
              ),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  reportContent(context, 'post', o.id);
                },
                icon: const Icon(Icons.flag_outlined),
                label: const Text('Melden'),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}


class _NewPasswordDialog extends StatefulWidget {
  const _NewPasswordDialog();
  @override
  State<_NewPasswordDialog> createState() => _NewPasswordDialogState();
}

class _NewPasswordDialogState extends State<_NewPasswordDialog> {
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_password.text.length < 8) {
      setState(() => _error = 'Das Passwort braucht mindestens 8 Zeichen.');
      return;
    }
    if (_password.text != _repeat.text) {
      setState(() => _error = 'Die beiden Passwörter stimmen nicht überein.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await db.auth.updateUser(UserAttributes(password: _password.text));
      if (!mounted) return;
      Navigator.pop(context, true);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Das hat nicht geklappt. Prüfe deine Internetverbindung.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Neues Passwort festlegen'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'Neues Passwort (mind. 8 Zeichen)')),
          TextField(controller: _repeat, obscureText: true, decoration: const InputDecoration(labelText: 'Passwort wiederholen')),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: const TextStyle(color: Color(0xFFE5534B)))),
        ]),
        actions: [FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Wird gespeichert ...' : 'Speichern'))],
      );
}
