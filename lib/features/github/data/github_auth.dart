import 'dart:io';
import 'github.dart';

class DeviceLogin {
  final _client = HttpClient()..userAgent = 'Epoch-Planner';
  bool _closed = false;
  void close() {
    _closed = true;
    _client.close(force: true);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, String> fields,
  ) async {
    final request = await _client.postUrl(Uri.https('github.com', path));
    request.followRedirects = false;
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    request.headers.contentType = ContentType(
      'application',
      'x-www-form-urlencoded',
    );
    request.write(Uri(queryParameters: fields).query);
    final response = await request.close();
    return await jsonUtf8Decoder.bind(response).single as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> renew(String id, String refresh) async {
    final result = await _post('/login/oauth/access_token', {
      'client_id': id,
      'grant_type': 'refresh_token',
      'refresh_token': refresh,
    }).timeout(const Duration(seconds: 20));
    if (result['access_token'] == null) {
      throw const FormatException(
        'Reconnect your GitHub account to resume sync.',
      );
    }
    return credentials(result);
  }

  static Map<String, dynamic> credentials(Map<String, dynamic> result) => {
    'access': result['access_token'],
    'refresh': result['refresh_token'],
    if (result['expires_in'] case final int seconds)
      'expires': DateTime.now().millisecondsSinceEpoch + seconds * 1000,
  };

  Future<String> verify(String token) async {
    final request = await _client.getUrl(Uri.https('api.github.com', '/user'));
    request.followRedirects = false;
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final response = await request.close();
    final profile =
        await jsonUtf8Decoder.bind(response).single as Map<String, dynamic>;
    if (response.statusCode != 200 || profile['login'] == null) {
      throw const FormatException(
        'Could not verify the GitHub account. Check the token and its expiry.',
      );
    }
    return profile['login'] as String;
  }

  Future<({Map<String, dynamic> credentials, String login})> connect(
    String id,
    void Function(String) showCode,
  ) async {
    final data = await _post('/login/device/code', {
      'client_id': id,
    }).timeout(const Duration(seconds: 20));
    if (data['device_code'] == null) {
      throw const FormatException(
        'Check the OAuth client ID and enable device flow in GitHub.',
      );
    }
    showCode(data['user_code']);
    var interval = data['interval'] as int? ?? 5;
    final expires = DateTime.now().add(Duration(seconds: data['expires_in']));
    while (!_closed && DateTime.now().isBefore(expires)) {
      await Future<void>.delayed(Duration(seconds: interval));
      if (_closed) break;
      final result = await _post('/login/oauth/access_token', {
        'client_id': id,
        'device_code': data['device_code'],
        'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
      }).timeout(const Duration(seconds: 20));
      switch (result['error']) {
        case 'authorization_pending':
          continue;
        case 'slow_down':
          interval += 5;
          continue;
        case null:
          break;
        default:
          throw const FormatException(
            'Authorization declined or expired. Start again.',
          );
      }
      final String token = result['access_token'];
      return (
        credentials: credentials(result),
        login: await verify(token).timeout(const Duration(seconds: 20)),
      );
    }
    throw const FormatException('Code expired. Start again.');
  }
}
