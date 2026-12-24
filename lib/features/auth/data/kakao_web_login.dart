import 'kakao_web_login_stub.dart'
    if (dart.library.js_interop) 'kakao_web_login_web.dart'
    as platform;

/// 웹 카카오 로그인에서 카카오 페이지에 다녀오는 담당.
///
/// 웹에서는 카카오 SDK가 토큰을 주지 않아서, 카카오 로그인 페이지에 다녀와
/// '인가 코드'를 받아요. 이 코드를 서버에 보내면 서버가 우리 토큰을 줘요.
/// 페이지를 떠났다 돌아오므로 필요한 값은 이 탭에만 잠깐 남겨요.
/// (sessionStorage: 탭을 닫으면 사라져요)
/// 앱·테스트에서는 아무것도 하지 않는 버전이 쓰여요.
abstract class KakaoWebLogin {
  factory KakaoWebLogin() = platform.PlatformKakaoWebLogin;

  /// 이 방식으로 로그인할 수 있는지 (웹 + 카카오 REST API 키 설정됨)
  bool get isAvailable;

  /// 카카오가 인가 코드를 붙여 돌려보내는 주소 (카카오 콘솔에 등록한 값과 같아야 해요)
  String get redirectUri;

  /// 카카오 로그인 페이지로 이동해요. (지금 페이지를 떠나요)
  void authorize();

  /// 카카오에서 돌아왔으면 결과를 꺼내고 지워요. 아니면 null
  /// 한 번 꺼내면 지워져서, 새로고침해도 같은 코드를 다시 쓰지 않아요.
  KakaoWebLoginResult? takeResult();
}

/// 카카오 로그인 페이지에 다녀온 결과
sealed class KakaoWebLoginResult {
  const KakaoWebLoginResult();

  /// 돌아온 주소의 ? 뒤 글자([search])를 결과로 바꿔요.
  factory KakaoWebLoginResult.fromSearch(
    String search, {
    required String? savedState,
  }) {
    final Map<String, String> query;
    try {
      query = Uri.splitQueryString(
        search.startsWith('?') ? search.substring(1) : search,
      );
    } catch (_) {
      // 읽을 수 없는 깨진 주소예요. (예: ?code=%zz) 카카오가 보낸 값이 아니라서 무시해요.
      return const KakaoWebLoginCanceled();
    }
    return KakaoWebLoginResult.parse(query, savedState: savedState);
  }

  /// 돌아온 주소의 값([query])을 결과로 바꿔요.
  /// [savedState]는 카카오로 떠날 때 이 탭에 남겨 둔 값이에요.
  factory KakaoWebLoginResult.parse(
    Map<String, String> query, {
    required String? savedState,
  }) {
    final state = query['state'];
    // 내가 보낸 요청이 아니에요. (다른 사이트가 만든 주소, 이미 쓴 주소)
    // 다른 사람 계정으로 로그인될 수 있어서 코드를 쓰지 않고, 조용히 무시해요.
    if (savedState == null || state != savedState) {
      return const KakaoWebLoginCanceled();
    }
    // 카카오 화면에서 [취소]를 눌렀을 때 (설계서 상태 5: 오류 메시지 없음)
    if (query['error'] == 'access_denied') return const KakaoWebLoginCanceled();

    final code = query['code'];
    if (code == null || code.isEmpty) return const KakaoWebLoginFailed();
    return KakaoWebLoginCode(code);
  }
}

/// 인가 코드를 받았어요.
class KakaoWebLoginCode extends KakaoWebLoginResult {
  const KakaoWebLoginCode(this.code);

  final String code;
}

/// 사용자가 취소했거나 내가 보낸 요청이 아니에요. (안내 없음)
class KakaoWebLoginCanceled extends KakaoWebLoginResult {
  const KakaoWebLoginCanceled();
}

/// 카카오에서 오류가 났어요.
class KakaoWebLoginFailed extends KakaoWebLoginResult {
  const KakaoWebLoginFailed();
}
