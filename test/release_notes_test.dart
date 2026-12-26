import 'package:flutter_test/flutter_test.dart';
import 'package:typed/utils/app_version.dart';
import 'package:typed/utils/release_notes.dart';

void main() {
  List<int> builds(List<Release> releases) => [
    for (final r in releases) r.build,
  ];

  test('newest first and short', () {
    expect(kReleases, isNotEmpty);
    for (var i = 1; i < kReleases.length; i++) {
      expect(kReleases[i].build, lessThan(kReleases[i - 1].build));
    }
    for (final r in kReleases) {
      expect(r.items.length, inInclusiveRange(1, 4), reason: r.version);
      for (final item in r.items) {
        expect(item.title.length, lessThanOrEqualTo(36), reason: item.title);
        expect(item.body.length, lessThanOrEqualTo(110), reason: item.body);
        expect(
          item.moved?.length ?? 0,
          lessThanOrEqualTo(90),
          reason: item.moved,
        );
      }
    }
  });

  test('the entry for this build carries this version', () {
    for (final r in kReleases.where((r) => r.build == kAppBuild)) {
      expect(r.version, kAppVersion);
    }
  });

  test('a build never shows notes from a later one', () {
    expect(releasesUpTo(13).first.build, 13);
  });

  test('no record shows only the newest', () {
    expect(builds(unseenReleases(lastSeen: null, build: 14)), [14]);
  });

  test('everything since the last build seen', () {
    expect(builds(unseenReleases(lastSeen: 11, build: 14)), [14, 13, 12]);
  });

  test(
    'nothing when up to date, after a downgrade, or on an unknown build',
    () {
      expect(unseenReleases(lastSeen: 14, build: 14), isEmpty);
      expect(unseenReleases(lastSeen: 14, build: 13), isEmpty);
      expect(unseenReleases(lastSeen: 14, build: 15), isEmpty);
      expect(unseenReleases(lastSeen: null, build: 5), isEmpty);
    },
  );

  test('web and desktop leave out what only a phone has', () {
    const phoneTitles = [
      'One + for everything',
      'A better voice model',
      'Voice language',
      'Log an expense from the app icon',
      'A Today widget',
    ];
    List<String> titles(List<Release> releases) => [
      for (final r in releases)
        for (final i in r.items) i.title,
    ];
    final all = titles(releasesUpTo(14));
    expect(all, containsAll(phoneTitles));
    final shown = releasesUpTo(14, phone: false);
    expect(titles(shown), [
      for (final t in all)
        if (!phoneTitles.contains(t)) t,
    ]);
    expect(shown.every((r) => r.items.isNotEmpty), isTrue);
    expect(
      titles(unseenReleases(lastSeen: 9, build: 14, phone: false)),
      titles(shown.where((r) => r.build > 9).toList()),
    );
    expect(
      titles(unseenReleases(lastSeen: null, build: 13, phone: false)),
      ['Up next', 'Swipe tasks'],
    );
  });

  test('the typing move is told with the release that moved it', () {
    Release release(String version) =>
        kReleases.firstWhere((r) => r.version == version);
    final first = release('0.3.5').items.first;
    expect(first.title, 'A task and a spend in one line');
    expect(
      first.body,
      'Each goes where it belongs. On a phone, tap +, then Task, and type.',
    );
    expect(first.moved, isNull);
    expect(
      release('0.3.4').items
          .firstWhere((i) => i.title == 'One + for everything')
          .moved,
      'Typing moved from Home to +, then Task.',
    );
    expect(release('0.3.3').items.first.body, startsWith('Say or type “bukas”, '));
  });
}
