import 'dart:math';

import 'package:web/web.dart' as web;

import 'kakao_web_login.dart';

/// 웹용: 카카오 인가 코드 받기 (https://developers.kakao.com/docs/latest/ko/kakaologin/rest-api)
class PlatformKakaoWebLogin implements KakaoWebLogin {
  /// 카카오 REST API 키 (서버가 인가 코드를 바꿀 때 쓰는 키와 같아야 해요)
  /// 코드에 직접 쓰지 않고 dart_defines.json / Vercel 환경 변수로 넣어요.
  static const _restApiKey = String.fromEnvironment('KAKAO_REST_API_KEY');

  static const _stateKey = 'toggleme.login.kakaoState';

  /// web/oauth/kakao/index.html과 같은 이름이어야 해요.
  static const _returnKey = 'toggleme.login.kakaoReturn';

  /// 카카오에서 돌아오는 주소. web/oauth/kakao/index.html이 로그인 화면으로 넘겨줘요.
  static const callbackPath = '/oauth/kakao';

  web.Storage get _storage => web.window.sessionStorage;

  @override
  bool get isAvailable => _restApiKey.isNotEmpty;

  @override
  String get redirectUri => '${Uri.base.origin}$callbackPath';

  @override
  void authorize() {
    // state: 다른 사이트가 만든 주소로 들어온 게 아닌지 확인하는 무작위 값
    final state = _randomHex(16);
    _storage.setItem(_stateKey, state);
    final url = Uri.https('kauth.kakao.com', '/oauth/authorize', {
      'client_id': _restApiKey,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'state': state,
    });
    web.window.location.assign(url.toString());
  }

  @override
  KakaoWebLoginResult? takeResult() {
    final String? search;
    final String? savedState;
    try {
      search = _storage.getItem(_returnKey);
      if (search == null) return null;
      savedState = _storage.getItem(_stateKey);
      _storage.removeItem(_returnKey);
      _storage.removeItem(_stateKey);
    } catch (_) {
      // 브라우저가 저장소를 막아 뒀으면 돌아온 값도 없어요. 로그인 화면은 그대로 보여줘요.
      return null;
    }

    return KakaoWebLoginResult.fromSearch(search, savedState: savedState);
  }

  static String _randomHex(int bytes) {
    final random = Random.secure();
    return List.generate(
      bytes,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }
}
