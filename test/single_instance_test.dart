import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/platform/single_instance.dart';

void main() {
  test('--add takes the base64url JSON from the extension or a plain link', () {
    final payload = base64Url.encode(
      utf8.encode(
        jsonEncode({
          'url': 'https://youtu.be/abcdefghijk',
          'title': 'فيروز',
          'quality': 'audio',
        }),
      ),
    );
    expect(
      SingleInstance.linkFrom(['--add', payload.replaceAll('=', '')]),
      'https://youtu.be/abcdefghijk',
    );
    expect(
      SingleInstance.linkFrom(['--add', 'https://a.b/c.mp4']),
      'https://a.b/c.mp4',
    );
    expect(SingleInstance.linkFrom(['--add', 'garbage']), isNull);
    expect(SingleInstance.linkFrom([]), isNull);
  });

  test('a second launch hands its link to the running one', () async {
    SingleInstance.debugDir = Directory.systemTemp.createTempSync('shelf_si');
    final got = <String>[];
    await SingleInstance.serve(got.add);
    expect(await SingleInstance.forward('https://youtu.be/x'), isTrue);
    expect(await SingleInstance.forward(null), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(got, ['https://youtu.be/x', '']);
    await SingleInstance.close();
    expect(await SingleInstance.forward('https://youtu.be/y'), isFalse);
  });

  test('cookies come inline or from the bridge\'s file', () {
    String enc(Map<String, Object?> m) =>
        base64Url.encode(utf8.encode(jsonEncode(m)));
    const text = '.youtube.com\tTRUE\t/\tTRUE\t0\tSID\tx';
    expect(
      SingleInstance.cookiesFrom([
        '--add',
        enc({'url': 'https://a', 'cookies': text}),
      ]),
      text,
    );
    final f = File('${Directory.systemTemp.createTempSync().path}/yt.txt')
      ..writeAsStringSync(text);
    expect(
      SingleInstance.cookiesFrom([
        '--add',
        enc({'url': 'https://a', 'cookiesFile': f.path}),
      ]),
      text,
    );
    expect(
      SingleInstance.cookiesFrom([
        '--add',
        enc({'url': 'https://a'}),
      ]),
      isNull,
    );
  });
}
