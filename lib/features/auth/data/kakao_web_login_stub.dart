import 'kakao_web_login.dart';

/// 앱(Android·iOS)과 테스트용: 앱은 카카오 SDK로 로그인해서 이 방식을 쓰지 않아요.
class PlatformKakaoWebLogin implements KakaoWebLogin {
  @override
  bool get isAvailable => false;

  @override
  String get redirectUri => '';

  @override
  void authorize() {}

  @override
  KakaoWebLoginResult? takeResult() => null;
}
