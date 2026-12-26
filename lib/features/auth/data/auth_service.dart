import 'auth_api_client.dart';
import 'kakao_auth_client.dart';
import 'models/login_response.dart';
import 'token_storage.dart';

/// 로그인 담당. 서버에 로그인 요청을 보내고, 성공하면 토큰을 저장해요.
/// 실패하면 AuthException을 던져요. (메시지는 화면에 그대로 보여주면 돼요)
class AuthService {
  AuthService({
    KakaoAuthClient? kakaoAuthClient,
    AuthApiClient? apiClient,
    TokenStorage? tokenStorage,
  }) : _kakaoAuthClient = kakaoAuthClient ?? KakaoAuthClient(),
       _apiClient = apiClient ?? AuthApiClient(),
       _tokenStorage = tokenStorage ?? TokenStorage();

  static const loginPath = '/api/v1/auth/login';
  static const kakaoLoginPath = '/api/v1/auth/oauth/kakao';
  static const kakaoCodeLoginPath = '/api/v1/auth/oauth/kakao/code';
  static const googleLoginPath = '/api/v1/auth/oauth/google';

  final KakaoAuthClient _kakaoAuthClient;
  final AuthApiClient _apiClient;
  final TokenStorage _tokenStorage;

  /// 지금 유효한 로그인 시도 번호. 새로 로그인하거나 화면을 나가면 바뀌어요.
  int _attempt = 0;

  /// 기다리는 로그인을 그만둬요. 로그인 화면을 나갈 때 불러요.
  /// 이미 보낸 요청의 응답이 늦게 와도 토큰을 저장하지 않아요.
  /// (그 사이 다른 계정으로 로그인했으면 그 토큰을 덮어쓰게 돼요. PR #80 리뷰)
  void cancelPending() => _attempt++;

  /// 자체 로그인 (POST /api/v1/auth/login)
  Future<LoginResponse> login({
    required String id,
    required String password,
  }) async {
    final attempt = ++_attempt;
    // 요청 본문 필드 이름은 백엔드 API 명세 그대로
    final json = await _post(attempt, loginPath, {
      'loginId': id,
      'password': password,
    });
    return _saveAndReturn(json, attempt);
  }

  /// 카카오 로그인 (POST /api/v1/auth/oauth/kakao)
  /// 사용자가 카카오 로그인을 취소하면 서버 요청 없이 null을 돌려줘요. (설계서 상태 5)
  Future<LoginResponse?> loginWithKakao() async {
    final attempt = ++_attempt;
    final kakaoAccessToken = await _kakaoAuthClient.login();
    if (kakaoAccessToken == null) return null; // 취소
    _ensureCurrent(attempt); // 카카오에 다녀오는 사이 화면을 나갔으면 서버에 보내지 않아요.

    // 카카오 SDK로 받은 카카오 Access Token을 보내면 서버가 우리 토큰을 줘요.
    final json = await _post(attempt, kakaoLoginPath, {
      'accessToken': kakaoAccessToken,
    });
    return _saveAndReturn(json, attempt);
  }

  /// 웹 카카오 로그인 (POST /api/v1/auth/oauth/kakao/code)
  /// 카카오 로그인 페이지에서 받은 인가 코드를 보내면 서버가 우리 토큰을 줘요.
  /// [redirectUri]는 인가 코드를 받을 때 쓴 주소와 같아야 해요.
  Future<LoginResponse> loginWithKakaoCode({
    required String code,
    required String redirectUri,
  }) async {
    final attempt = ++_attempt;
    final json = await _post(attempt, kakaoCodeLoginPath, {
      'code': code,
      'redirectUri': redirectUri,
    });
    return _saveAndReturn(json, attempt);
  }

  Future<void> loginWithNaver() async {
    // TODO: 네이버 로그인 연결 (MVP 이후)
    throw UnimplementedError('네이버 로그인은 아직 준비 중이에요.');
  }

  Future<void> loginWithGoogle() async {
    // TODO: 구글 로그인 연결 (MVP 이후)
    throw UnimplementedError('구글 로그인은 아직 준비 중이에요.');
  }

  /// 서버에 로그인 요청을 보내요.
  /// 이미 그만둔 로그인이면 실패해도 오류 대신 [LoginAbandonedException]을 던져요.
  /// (다음 화면에 앞 화면의 로그인 오류가 뜨지 않게 해요)
  Future<Map<String, dynamic>> _post(
    int attempt,
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      return await _apiClient.post(path, body);
    } catch (_) {
      _ensureCurrent(attempt);
      rethrow;
    }
  }

  /// 응답을 읽고, 받은 토큰을 기기에 저장해요.
  /// 기다리는 사이 그만둔 로그인([attempt])이면 저장하지 않고 [LoginAbandonedException]을 던져요.
  Future<LoginResponse> _saveAndReturn(
    Map<String, dynamic> json,
    int attempt,
  ) async {
    _ensureCurrent(attempt);
    final response = LoginResponse.fromJson(json);
    await _tokenStorage.saveTokens(
      accessToken: response.accessToken,
      refreshToken: response.refreshToken,
    );
    return response;
  }

  void _ensureCurrent(int attempt) {
    if (attempt != _attempt) throw const LoginAbandonedException();
  }
}

/// 응답을 기다리는 사이 화면을 나갔거나 새로 로그인을 시작했어요. (토큰을 저장하지 않아요)
/// 로그인 화면은 이미 닫혔거나 닫히는 중이라 안내를 보여주지 않아요.
class LoginAbandonedException implements Exception {
  const LoginAbandonedException();

  @override
  String toString() => '로그인을 그만뒀어요.';
}
