import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/browser/browser_session.dart';

void main() {
  test('site video pages get the page download button', () {
    for (final u in [
      'https://m.youtube.com/watch?v=abc',
      'https://www.youtube.com/shorts/abc',
      'https://youtu.be/abc',
      'https://www.instagram.com/reel/abc/',
      'https://www.tiktok.com/@a/video/123',
      'https://x.com/a/status/1',
      'https://vimeo.com/12345',
      'https://m.facebook.com/watch/?v=1',
    ]) {
      expect(isSiteMediaPage(u), isTrue, reason: u);
    }
    for (final u in [
      'https://m.youtube.com/',
      'https://www.youtube.com/results?search_query=a',
      'https://x.com/home',
      'https://example.com/watch?v=1',
    ]) {
      expect(isSiteMediaPage(u), isFalse, reason: u);
    }
  });

  test('tabs open, switch and close', () async {
    final b = BrowserSession.instance;
    expect(b.tabs.length, 1);
    expect(b.newTab(), isTrue);
    expect(b.tabs.length, 2);
    expect(b.index, 1);
    b.switchTo(0);
    expect(b.index, 0);
    await b.closeTab(0);
    expect(b.tabs.length, 1);
    expect(b.index, 0);
    await b.closeTab(0);
    expect(b.tabs.length, 1, reason: 'there is always one tab');
    for (var i = 0; i < 20; i++) {
      b.newTab();
    }
    expect(b.tabs.length, BrowserSession.maxTabs);
  });
}
