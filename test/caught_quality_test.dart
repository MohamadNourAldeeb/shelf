import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/browser/browser_session.dart';

CaughtMedia v(String u, {int? h}) =>
    CaughtMedia(url: u, audio: false, page: '', title: '', height: h);

void main() {
  test('quality is read from the link, not the host', () {
    expect(v('https://cdn.x/v/clip_720p.mp4').quality, '720p');
    expect(v('https://cdn.x/v/1080/clip.mp4').quality, '1080p');
    expect(v('https://cdn720.x/v/clip.mp4').quality, isNull);
    expect(v('https://cdn.x/v/clip.mp4', h: 480).quality, '480p');
  });

  test('the same clip in several qualities shares one group', () {
    final a = v('https://cdn.x/v/clip_360p.mp4');
    final b = v('https://cdn.x/v/clip_720p.mp4');
    final c = v('https://cdn.x/v/other.mp4');
    expect(a.clip, b.clip);
    expect(a.clip, isNot(c.clip));
  });
}
