// Runs against the real Rust library: set RL_CORE_LIB to its path.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:radar_locked/core/native.dart';
import 'package:radar_locked/data/attack_plan.dart';
import 'package:radar_locked/data/dnr.dart';
import 'package:radar_locked/data/insights.dart';
import 'package:radar_locked/data/library.dart';
import 'package:radar_locked/data/warco/actions.dart';
import 'package:radar_locked/data/warco/providers.dart';
import 'package:radar_locked/data/models.dart';
import 'package:radar_locked/data/scanner.dart';
import 'package:radar_locked/data/settings.dart';
import 'package:radar_locked/services/discord.dart';
import 'package:radar_locked/services/updater.dart';
import 'package:radar_locked/ui/format.dart';
import 'package:radar_locked/ui/screens/snipe_screen.dart';
import 'package:radar_locked/version.dart';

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

  test('app version matches pubspec and has release notes', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: $appVersion+'));
    expect(File('assets/CHANGELOG.md').readAsStringSync(), contains('## $appVersion\n'));
  });

  test('update picks the newest matching release', () {
    Map<String, dynamic> release(String tag, {String host = 'github.com', bool pre = false}) => {
          'tag_name': tag,
          'prerelease': pre,
          'assets': [
            {
              'name': 'radar-locked-linux-x64.tar.gz',
              'digest': 'sha256:abc',
              'size': 5,
              'browser_download_url': 'https://$host/Sub-2-Sabz/radar-locked/releases/download/$tag/x',
            }
          ],
        };
    final found = newestRelease(
        [release('v3.1.0'), release('v3.2.0'), release('v4.0.0', pre: true), release('rlra900')],
        '3.0.0',
        assetName('linux', const []));
    expect((found!.version, found.asset!.sha256), ('3.2.0', 'abc'));
    expect(newestRelease([release('v3.0.0')], '3.0.0', 'x'), isNull);
    expect(
        newestRelease([release('v3.1.0', host: 'evil.example')], '3.0.0', assetName('linux', const []))!.asset, isNull);
    expect(assetName('android', const ['armeabi-v7a']), 'radar-locked-android-armeabi-v7a.apk');
    expect(compareVersions('3.10.0', '3.9.9'), greaterThan(0));
  });

  test('Warco proposals are limited and clamped', () {
    final (text, actions) = splitReply('Do this\n```action\n{"type":"filters","minLoot":9e12}\n```\n'
        '```action\n{"type":"declare_war","nation_id":1}\n```\n```action\nnot json\n```');
    expect(text, 'Do this');
    expect(actions.length, 1);
    expect((actions.single as SetFilters).values['minLoot'], 100000000);
  });

  test('Warco requests keep the key out of the address', () {
    for (final kind in AiKind.values) {
      final ai = AiProvider(kind, 'SECRET', baseUrl: 'https://api.openai.com/v1/');
      final (uri, body) = ai.request('rules', const [ChatMessage(false, 'old'), ChatMessage(true, 'hi')]);
      expect(uri.scheme, 'https');
      expect('$uri ${jsonEncode(body)}', isNot(contains('SECRET')));
      expect(jsonEncode(body), isNot(contains('old')));
      ai.close();
    }
    expect(() => AiProvider(AiKind.openai, 'k', baseUrl: 'http://x').request('s', const []),
        throwsA(isA<AiException>()));
  });

  test('backups round-trip without secrets', () {
    final text = encodeBackup(
        settings: Settings()..accent = 'gold', dnr: 'nation:1', notes: {7: const Note('hi', ['farm'])}, presets: {});
    final b = Backup.parse(text);
    expect((b.settings.accent, b.dnr, b.notes[7]!.tags.single), ('gold', 'nation:1', 'farm'));
    expect(() => Backup.parse('{}'), throwsFormatException);
  });

  test('attack plan uses the fewest MAPs and times each attack', () {
    final me = Me.fromJson({'id': 1, 'soldiers': 100000, 'tanks': 1000, 'aircraft': 1000, 'ships': 100});
    const nowMs = 1798261200000; // 05:00 UTC
    final plan = planWar({
      'id': 5,
      'att_id': '1',
      'def_id': '9',
      'att_points': 6,
      'def_resistance': 100,
      'turns_left': 60,
      'defender': {'nation_name': 'Them'},
    }, me, nowMs);
    expect(plan.averageMaps, 29);
    expect(plan.steps.fold<int>(0, (sum, s) => sum + attackCosts[s.kind]), 29);
    expect(plan.steps.first.turns, 0);
    expect(plan.steps.last.turns, 23);
    expect(plan.steps.last.resistanceAfter, 0);
    expect(plan.finishes, isTrue);
    expect(plan.steps.last.atMs, greaterThan(nowMs));
  });

  test('old settings are widened once', () {
    final old = Settings.fromJson({'minLoot': 8000000, 'hoursAhead': 24});
    expect((old.minLoot, old.hoursAhead), (3e6, 144));
    final kept = Settings.fromJson((Settings()..hoursAhead = 12).toJson());
    expect(kept.hoursAhead, 12);
  });

  test('loot estimate', () {
    final now = DateTime.utc(2026, 12, 30);
    final (value, confidence) = estimateLoot([(base: 100.0, date: DateTime.utc(2026, 12, 28))], DateTime.utc(2026, 12, 1), now);
    expect((value, confidence), (90.0, 2));
    expect(estimateLoot(const [], null, now), (null, 0));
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
