import 'config.dart';
import 'sports.dart';

const playingPositions = ['Torwart', 'Abwehr', 'Mittelfeld', 'Angriff', 'Egal'];
const ageGroups = ['Bambini', 'F-Jugend', 'E-Jugend', 'D-Jugend', 'C-Jugend', 'B-Jugend', 'A-Jugend', 'Herren', 'Frauen', 'Alte Herren'];

const offerColumns = 'id, club_id, kind, match_date, venue_city, federal_state, notes, clubs(name, postal_code, sport), teams(name, age_group)';
const transferColumns = 'id, kind, club_id, created_by, playing_position, age_group, level, federal_state, city, description, contact_info, status, expires_at, sport, image_paths, clubs(name)';

class Offer {
  Offer({
    required this.id,
    required this.clubId,
    required this.club,
    required this.team,
    required this.city,
    required this.state,
    required this.date,
    required this.isoDate,
    required this.rawKind,
    required this.notes,
    this.plz = '',
    this.sport = 'Fußball',
  });

  factory Offer.fromMap(Map<String, dynamic> m) {
    final club = m['clubs'];
    final team = m['teams'];
    final iso = m['match_date'] as String? ?? '';
    return Offer(
      id: '${m['id']}',
      clubId: '${m['club_id']}',
      club: club is Map ? (club['name'] as String? ?? 'Verein') : 'Verein',
      team: team is Map ? '${team['name']} (${team['age_group']})' : '',
      city: m['venue_city'] as String? ?? '',
      state: m['federal_state'] as String? ?? '',
      date: germanDate(iso),
      isoDate: iso,
      rawKind: m['kind'] as String? ?? '',
      notes: m['notes'] as String? ?? '',
      plz: club is Map ? '${club['postal_code'] ?? ''}'.trim() : '',
      sport: sportOfClub(club),
    );
  }

  final String id, clubId, club, team, city, state, date, isoDate, rawKind, notes, plz;
  final String sport;

  bool get seeksOpponent => rawKind == 'opponent_needed';
  String get kindLabel => rawKind == 'opponent_needed' ? 'Gegner gesucht' : (rawKind == 'match_offered' ? 'Spiel angeboten' : 'Anfrage');
}

class Transfer {
  Transfer.fromMap(Map<String, dynamic> m)
      : id = '${m['id']}',
        kind = '${m['kind']}',
        clubId = m['club_id'] == null ? null : '${m['club_id']}',
        createdBy = '${m['created_by']}',
        position = '${m['playing_position']}',
        ageGroup = '${m['age_group']}',
        level = m['level'] as String?,
        state = '${m['federal_state']}',
        city = '${m['city']}',
        description = m['description'] as String?,
        contact = m['contact_info'] as String?,
        clubName = m['clubs'] is Map ? '${(m['clubs'] as Map)['name']}' : null,
        expiresAt = DateTime.tryParse('${m['expires_at']}')?.toLocal(),
        sport = '${m['sport'] ?? 'Fußball'}',
        images = [for (final p in (m['image_paths'] as List? ?? const [])) '$p'];

  final String id, kind, createdBy, position, ageGroup, state, city;
  final String sport;
  final List<String> images;
  final String? clubId, level, description, contact, clubName;
  final DateTime? expiresAt;

  bool get isPlayer => kind == 'player_seeks_club';
  bool get isCoach => kind == 'coach_seeks_club';
  bool get isClub => kind == 'club_seeks_player' || kind == 'club_seeks_coach';
  bool get isClubCoach => kind == 'club_seeks_coach';
  String get title => isPlayer ? 'Spieler sucht Verein' : (isCoach ? 'Trainer sucht Verein' : (isClubCoach ? '${clubName ?? 'Ein Verein'} sucht Trainer' : '${clubName ?? 'Ein Verein'} sucht Spieler'));

  int? get daysLeft {
    final e = expiresAt;
    return e == null ? null : e.difference(DateTime.now()).inDays;
  }
}
