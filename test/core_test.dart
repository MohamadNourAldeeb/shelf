import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/core/format.dart';
import 'package:shelf/core/text.dart';
import 'package:shelf/core/urls.dart';
import 'package:shelf/data/models.dart';
import 'package:shelf/engine/errors.dart';
import 'package:shelf/engine/segments.dart';

void main() {
  group('urls', () {
    test('extracts the first link from shared text (FR-2)', () {
      expect(
        extractFirstUrl('شوف هاد https://example.com/a.mp4، حلو'),
        'https://example.com/a.mp4',
      );
      expect(
        extractFirstUrl('Check (https://x.org/v.webm).'),
        'https://x.org/v.webm',
      );
      expect(extractFirstUrl('no link here'), isNull);
    });

    test('normalises for duplicates (FR-8)', () {
      expect(
        normalizeUrl('HTTPS://Example.COM/Path/A.mp4#t=10'),
        'https://example.com/Path/A.mp4',
      );
    });

    test('sanitises names and keeps Arabic (FR-9, FR-10)', () {
      expect(sanitizeBaseName('محاضرة: الفيزياء/٣?'), 'محاضرة_ الفيزياء_٣_');
      expect(sanitizeBaseName('a' * 200).length, 120);
      expect(sanitizeBaseName('"كتّري يا شام" – بهاء'), 'كتّري يا شام – بهاء');
      expect(sanitizeBaseName('| song'), 'song');
      expect(sanitizeBaseName('sss'), 'sss');
    });

    test('reads RFC 5987 Content-Disposition names', () {
      expect(
        fileNameFromContentDisposition(
          "attachment; filename*=UTF-8''%D8%B1%D9%81.mp3",
        ),
        'رف.mp3',
      );
      expect(
        fileNameFromContentDisposition('attachment; filename="talk.mp4"'),
        'talk.mp4',
      );
    });
  });

  group('arabic search (FR-33)', () {
    test('normalises hamza, taa marbuta, alef maqsura, tashkeel, tatweel', () {
      expect(normalizeForSearch('أَحْمَد'), 'احمد');
      expect(normalizeForSearch('مدرسة'), 'مدرسه');
      expect(normalizeForSearch('مستشفى'), 'مستشفي');
      expect(normalizeForSearch('عـــلم'), 'علم');
    });

    test('finds the match range in the original title', () {
      expect(findNormalizedMatch('محاضرة إدارة', 'اداره'), (7, 12));
    });
  });

  group('format (D7)', () {
    final ar = ShelfFormat(arabicUnits: true, arabicDigits: true);
    final en = ShelfFormat(arabicUnits: false, arabicDigits: false);
    test('sizes and digits', () {
      expect(en.bytes(12400000), '12.4 MB');
      expect(ar.bytes(12400000), '١٢٫٤ م.ب');
      expect(ar.percent(0.62), '٦٢٪');
      expect(en.clock(const Duration(minutes: 3, seconds: 7)), '3:07');
    });
  });

  group('segments (FR-46, FR-49)', () {
    test('plan covers every byte exactly once', () {
      final s = planSegments(itemId: 1, total: 10000001, parts: 4);
      expect(s.first.start, 0);
      expect(s.last.end, 10000000);
      for (var i = 1; i < s.length; i++) {
        expect(s[i].start, s[i - 1].end + 1);
      }
    });

    test('work stealing splits the largest busy part', () {
      final s = planSegments(itemId: 1, total: 8000000, parts: 2);
      s[0].downloaded = s[0].length; // done
      final stolen = stealWork(s, busy: {s[1]})!;
      expect(stolen.end, 7999999);
      expect(s[1].end + 1, stolen.start);
    });

    test('no stealing below 2 × min part', () {
      final s = [Segment(itemId: 1, start: 0, end: 1500000)];
      expect(stealWork(s, busy: {s[0]}), isNull);
    });

    test('connection cap and server limit', () {
      expect(
        effectiveParts(
          requested: 8,
          serverLimit: 2,
          canSegment: true,
          connectionsInUse: 0,
        ),
        2,
      );
      expect(
        effectiveParts(
          requested: 8,
          serverLimit: null,
          canSegment: true,
          connectionsInUse: 12,
        ),
        4,
      );
      expect(
        effectiveParts(
          requested: 8,
          serverLimit: null,
          canSegment: false,
          connectionsInUse: 0,
        ),
        1,
      );
    });
  });

  group('errors (FR-24, FR-28)', () {
    test('status mapping', () {
      expect(errorForStatus(404, resumed: false).code, ErrorCode.notFound);
      expect(errorForStatus(403, resumed: true).code, ErrorCode.linkExpired);
      expect(errorForStatus(403, resumed: false).code, ErrorCode.forbidden);
      expect(
        errorForStatus(503, resumed: false, retryAfter: '120').retryAfter,
        const Duration(seconds: 120),
      );
      expect(
        errorForStatus(503, resumed: false, retryAfter: '99999').retryAfter,
        const Duration(minutes: 10),
      );
      expect(errorForStatus(502, resumed: false).code.isTransient, isTrue);
    });
  });
}
