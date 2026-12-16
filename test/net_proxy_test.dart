import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/core/net_proxy.dart';

void main() {
  test('proxy addresses parse', () {
    expect(
      ProxyAddress.parse('127.0.0.1:10809')?.url,
      'http://127.0.0.1:10809',
    );
    expect(ProxyAddress.parse('socks5://127.0.0.1:10808')?.isHttp, false);
    expect(
      ProxyAddress.parse('http://u:p@1.2.3.4:80')?.label,
      'http://1.2.3.4:80',
    );
    expect(ProxyAddress.parse('socks=127.0.0.1:1'), isNull);
    expect(ProxyAddress.parse('no-port'), isNull);
    expect(ProxyAddress.parse(''), isNull);
  });

  test('a PAC gives its first proxy', () {
    expect(
      NetProxy.pacProxy('return "PROXY 127.0.0.1:10809; DIRECT";')?.url,
      'http://127.0.0.1:10809',
    );
    expect(
      NetProxy.pacProxy('return "SOCKS5 127.0.0.1:1080";')?.url,
      'socks5://127.0.0.1:1080',
    );
  });

  test('a typed proxy routes the app, localhost stays direct', () {
    NetProxy.setManual('127.0.0.1:9');
    expect(
      NetProxy.findProxy(Uri.parse('https://youtube.com/')),
      'PROXY 127.0.0.1:9; DIRECT',
    );
    expect(NetProxy.findProxy(Uri.parse('http://localhost:5/')), 'DIRECT');
    expect(NetProxy.ytdlpArgs, ['--proxy', 'http://127.0.0.1:9']);
    NetProxy.setManual('');
  });
}
