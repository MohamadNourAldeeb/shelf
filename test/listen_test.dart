import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/listen/listen.dart';

void main() {
  test('search answers from NewPipe and yt-dlp both parse', () {
    final pipe = jsonEncode({
      'shelf_search': [
        {
          'id': 'abcdefghijk',
          'title': 'Song',
          'channel': 'Ch',
          'duration': 231,
          'url': 'x',
        },
        {'id': 'bad', 'title': 'skip me'},
      ],
    });
    final a = parseSearch(pipe);
    expect(a, hasLength(1));
    expect(a.first.seconds, 231);
    expect(a.first.url, 'https://www.youtube.com/watch?v=abcdefghijk');

    final ytdlp = jsonEncode({
      '_type': 'playlist',
      'entries': [
        {
          'id': 'zyxwvutsrqp',
          'title': 'Talk',
          'uploader': 'Pod',
          'duration': 3600.0,
        },
      ],
    });
    final b = parseSearch(ytdlp);
    expect(b.single.channel, 'Pod');
    expect(b.single.seconds, 3600);
  });

  test('picks an m4a sound-only stream before others', () {
    final json = jsonEncode({
      'formats': [
        {
          'url': 'https://a/webm',
          'ext': 'webm',
          'vcodec': 'none',
          'acodec': 'opus',
          'abr': 160,
        },
        {
          'url': 'https://a/m4a',
          'ext': 'm4a',
          'vcodec': 'none',
          'acodec': 'mp4a',
          'abr': 128,
          'http_headers': {'User-Agent': 'UA', 'Accept': '*/*'},
        },
        {
          'url': 'https://a/hls',
          'ext': 'm4a',
          'vcodec': 'none',
          'acodec': 'mp4a',
          'abr': 256,
          'protocol': 'm3u8_native',
        },
        {
          'url': 'https://a/mp4',
          'ext': 'mp4',
          'vcodec': 'avc1',
          'acodec': 'mp4a',
          'height': 360,
        },
      ],
    });
    final s = pickAudioStream(json);
    expect(s.url, 'https://a/m4a');
    expect(s.headers, {'User-Agent': 'UA'});
  });

  test('falls back to a muxed stream', () {
    final json = jsonEncode({
      'formats': [
        {
          'url': 'https://a/720',
          'ext': 'mp4',
          'vcodec': 'avc1',
          'acodec': 'mp4a',
          'height': 720,
        },
        {
          'url': 'https://a/360',
          'ext': 'mp4',
          'vcodec': 'avc1',
          'acodec': 'mp4a',
          'height': 360,
        },
      ],
    });
    expect(pickAudioStream(json).url, 'https://a/360');
  });

  test('video ids from links', () {
    expect(videoIdOf('https://youtu.be/abcdefghijk?si=1'), 'abcdefghijk');
    expect(
      videoIdOf('https://m.youtube.com/watch?feature=x&v=abcdefghijk'),
      'abcdefghijk',
    );
    expect(
      videoIdOf('https://www.youtube.com/shorts/abcdefghijk'),
      'abcdefghijk',
    );
    expect(videoIdOf('fairuz'), isNull);
  });

  test('video pick: muxed only, 720p MP4 first, no manifests', () {
    final json = jsonEncode({
      'http_headers': {'User-Agent': 'UA', 'Accept': 'x'},
      'formats': [
        {
          'url': 'https://a/a',
          'vcodec': 'none',
          'acodec': 'mp4a',
          'ext': 'm4a',
        },
        {
          'url': 'https://a/1080',
          'vcodec': 'avc1',
          'acodec': 'none',
          'height': 1080,
          'ext': 'mp4',
        },
        {
          'url': 'https://a/360',
          'vcodec': 'avc1',
          'acodec': 'mp4a',
          'height': 360,
          'ext': 'mp4',
        },
        {
          'url': 'https://a/720w',
          'vcodec': 'vp9',
          'acodec': 'opus',
          'height': 720,
          'ext': 'webm',
        },
        {
          'url': 'https://a/720',
          'vcodec': 'avc1',
          'acodec': 'mp4a',
          'height': 720,
          'ext': 'mp4',
        },
        {
          'url': 'https://a/hls',
          'vcodec': 'avc1',
          'acodec': 'mp4a',
          'height': 1080,
          'ext': 'mp4',
          'protocol': 'm3u8_native',
        },
      ],
    });
    final v = pickVideoStream(json);
    expect(v.url, 'https://a/720');
    expect(v.headers, {'User-Agent': 'UA'});
    expect(
      () => pickVideoStream(jsonEncode({'formats': []})),
      throwsFormatException,
    );
  });
}
