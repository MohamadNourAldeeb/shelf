import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/core/urls.dart';

void main() {
  test('the same YouTube video is found whatever its link looks like', () {
    const id = 'ZCFhU0_kvyw';
    for (final u in [
      'https://www.youtube.com/watch?v=$id',
      'https://m.youtube.com/watch?feature=share&v=$id&pp=x',
      'https://youtu.be/$id?si=abc',
      'https://www.youtube.com/shorts/$id',
      'https://www.youtube.com/live/$id',
      'https://music.youtube.com/watch?v=$id&list=RD',
    ]) {
      expect(youtubeId(u), id, reason: u);
    }
    expect(youtubeId('https://example.com/a.mp4'), isNull);
  });
}
