import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/core/save_folders.dart';

void main() {
  test('platform folder per site', () {
    expect(platformFolder('https://www.youtube.com/watch?v=x'), 'YouTube');
    expect(platformFolder('https://youtu.be/x'), 'YouTube');
    expect(platformFolder('https://m.facebook.com/v/1'), 'Facebook');
    expect(platformFolder('https://x.com/a/status/1'), 'X');
    expect(platformFolder('https://cdn.example.com/a.mp4'), 'Example');
    expect(platformFolder('http://192.168.1.2/a.mp4'), isNull);
    expect(platformFolder(null), isNull);
  });

  test('folder names are safe', () {
    expect(safeFolderName('a/b:c?'), 'abc');
    expect(safeFolderName(' .. '), 'Shelf');
  });
}
