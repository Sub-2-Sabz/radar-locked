// Runs against the real Rust library: set RL_CORE_LIB to its path.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:radar_locked/core/native.dart';
import 'package:radar_locked/data/dnr.dart';
import 'package:radar_locked/data/insights.dart';
import 'package:radar_locked/data/models.dart';
import 'package:radar_locked/data/scanner.dart';
import 'package:radar_locked/data/settings.dart';
import 'package:radar_locked/services/discord.dart';
import 'package:radar_locked/ui/format.dart';
import 'package:radar_locked/ui/screens/snipe_screen.dart';

void main() {
  test('do-not-raid list matches the shared cases', () {
    final cases = jsonDecode(File('../shared/dnr_cases.json').readAsStringSync()) as Map<String, dynamic>;
    final dnr = DnrList.parse(cases['text'] as String);
    for (final (key, expected) in [('blocked', true), ('allowed', false)]) {
      for (final c in (cases[key] as List).cast<Map<String, dynamic>>()) {
        expect(
          dnr.blocks(
              nationId: c['nation_id'] as int,
              nation: c['nation'] as String,
              allianceId: c['alliance_id'] as int,
              alliance: c['alliance'] as String),
          expected,
          reason: '$c',
        );
      }
    }
  });

  test('loot is normalised through the native library', () {
    final prices = [1.0, for (var i = 0; i < 11; i++) 100.0];
    final loot = lastLoot({
      'id': '7',
      'recent': [
        {
          'end_date': '2026-12-22',
          'war_type': 'RAID',
          'winner_id': '9',
          'def_id': '7',
          'attacker': {'war_policy': 'PIRATE'},
          'attacks': [
            {'type': 'VICTORY', 'victor': '9', 'money_looted': 14000000, 'food_looted': 14000}
          ],
        }
      ],
    }, prices);
    expect(loot, closeTo(11000000, 0.01));
  });

  test('turn timing', () {
    const midnight = 1798243200;
    expect(Core.instance.exitUnix(midnight + 18000, 1), midnight + 21600);
    expect(Core.instance.declareMs(midnight), midnight * 1000 + 600500);
    expect(exitTime(midnight + 18000, 2, null), (midnight + 28800, false));
    expect(exitTime(midnight + 7260, 2, midnight + 14400), (midnight + 14400, false));
  });

  test('applicants pass, members need opting in', () {
    final me = Me.fromJson({'id': 1, 'score': 1000, 'alliance_id': 2});
    final now = DateTime.utc(2026, 12, 26);
    Map<String, dynamic> nation(String position, int alliance) =>
        {'id': 9, 'score': 1200, 'alliance_id': alliance, 'alliance_position': position, 'last_active': '2026-12-01'};
    bool passes(Map<String, dynamic> n, [Set<int> treaties = const {}]) =>
        passesFilters(n, Settings(), DnrList.parse(''), me, treaties, now);
    expect(passes(nation('APPLICANT', 5)), isTrue);
    expect(passes(nation('MEMBER', 5)), isFalse);
    expect(passes(nation('APPLICANT', 2)), isFalse);
    expect(passes(nation('APPLICANT', 5), {5}), isFalse);
  });

  test('beige chance through the native library', () {
    expect(Core.instance.beigeChance(1, 1, 1, 29, 100), closeTo(1, 1e-9));
    expect(Core.instance.beigeChance(1, 1, 1, 28, 100), 0);
    expect(Core.instance.beigeMove(0, 0, 1, 4, 10), 2);
  });

  test('war history and stats', () {
    final entries = warEntries([
      {
        'date': '2026-12-25T10:00:00+00:00',
        'att_id': '1',
        'def_id': '7',
        'winner_id': '1',
        'defender': {'nation_name': 'Them'},
        'attacks': [
          {'type': 'VICTORY', 'victor': '1', 'money_looted': 500}
        ],
      }
    ], 1, [1.0, for (var i = 0; i < 11; i++) 100.0]);
    final stats = RaidStats(entries);
    expect((stats.wins, stats.raids, stats.looted), (1, 1, 500.0));
    expect(stats.daily(DateTime.utc(2026, 12, 26)).map((d) => d.$2).toList(), [0, 0, 0, 0, 0, 500, 0]);
  });

  test('live changes', () {
    Intel intel(Map<String, dynamic> extra) => Intel.fromApi({'id': 7, 'soldiers': 100, ...extra});
    final changed = intel({
      'soldiers': 40,
      'wars': [
        {'def_id': '7', 'turns_left': 5}
      ]
    }).changesSince(intel({}));
    expect(changed, ['Soldiers ▼ 60 (now 40)', 'Defensive slots now 1 of 3']);
  });

  test('targets keep their profile fields when saved', () {
    final t = Target.fromApi({
      'id': 9,
      'flag': 'https://x/f.png',
      'alliance_id': 3,
      'alliance': {'name': 'A', 'acronym': 'AC', 'rank': 4},
    }, exitUnix: 1798243200);
    final back = Target.fromJson(jsonDecode(jsonEncode(t.toJson())) as Map<String, dynamic>);
    expect((back.flag, back.allianceAcronym, back.allianceRank), ('https://x/f.png', 'AC', 4));
    final embed = targetEmbed(back, 1e7, now: DateTime.utc(2026, 12, 26));
    expect((embed['thumbnail'] as Map)['url'], 'https://x/f.png');
  });

  test('snipe phases', () {
    expect(Phase.at(90000), Phase.wait);
    expect(Phase.at(19000), Phase.captcha);
    expect(Phase.at(0), Phase.declare);
    expect(Phase.at(-31000), Phase.missed);
  });

  test('formatting', () {
    expect(money(12340000), r'$12.3M');
    expect(countdown(249000), '04:09');
    expect(countdown(0), 'Open');
  });
}
