import 'auth_api_client.dart';
import 'consent_service.dart';
import 'models/auth_error_code.dart';
import 'models/signup_request.dart';

/// 아이디 중복확인 결과
enum LoginIdCheck {
  /// 쓸 수 있는 아이디
  available,

  /// 이미 있는 아이디
  taken,
}

/// 회원가입 담당: 아이디 중복확인, 이메일 인증, 가입
/// 화면은 이 틀만 알아요. 실패하면 [AuthException]을 던져요.
abstract class SignupService {
  Future<LoginIdCheck> checkLoginId(String loginId);

  /// 이메일로 인증번호 6자리를 보내요.
  Future<void> requestEmailCode(String email);

  /// 인증번호가 맞으면 가입용 토큰(verificationToken)을 돌려줘요.
  Future<String> verifyEmailCode({required String email, required String code});

  /// 회원가입. 약관 화면에서 받은 동의도 방금 만든 계정에 저장해요.
  /// [aiPhoto]는 AI 사진 분석(선택)에도 동의했는지예요.
  Future<void> signup(SignupRequest request, {required bool aiPhoto});
}

/// 실제 서버에 요청하는 회원가입 서비스
/// 흐름: 인증 코드 발송 → 인증 코드 확인(토큰 받기) → 회원가입(토큰 함께 보내기)
/// 이메일 인증 API는 백엔드 PR #81 기준이라, 서버에 배포되기 전에는 실패할 수 있어요.
class ApiSignupService implements SignupService {
  ApiSignupService({AuthApiClient? client})
    : _client = client ?? AuthApiClient();

  final AuthApiClient _client;

  /// 아이디 중복확인 (GET /api/v1/auth/login-id-availability?loginId=...)
  /// 확인한 뒤 다른 사람이 먼저 가입하면, 가입할 때 409로 다시 알려줘요.
  @override
  Future<LoginIdCheck> checkLoginId(String loginId) async {
    final json = await _client.get('/api/v1/auth/login-id-availability', {
      'loginId': loginId,
    });
    return switch (json['available']) {
      true => LoginIdCheck.available,
      false => LoginIdCheck.taken,
      _ => throw const AuthException(AuthErrorCode.unknown, '중복확인 중 문제가 생겼어요.'),
    };
  }

  @override
  Future<void> requestEmailCode(String email) => _client.postWithoutResponse(
    '/api/v1/auth/email-verifications',
    {'email': email},
  );

  @override
  Future<String> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    final json = await _client.post(
      '/api/v1/auth/email-verifications/confirm',
      {
        'email': email,
        'code': code, // 앞자리 0이 사라지지 않게 문자열로 보내요.
      },
    );
    final token = json['verificationToken'];
    if (token is! String || token.isEmpty) {
      throw const AuthException(AuthErrorCode.unknown, '인증 중 문제가 생겼어요.');
    }
    return token;
  }

  /// 가입에 성공하면 서버가 로그인 토큰도 주지만, 기기에 저장하지 않고
  /// 로그인 화면에서 직접 로그인해요. (팀 결정)
  ///
  /// 그 토큰은 동의를 저장할 때만 한 번 써요. 방금 만든 계정의 토큰이라서,
  /// 가입 직후 다른 계정으로 로그인해도 동의가 그 계정에 저장되지 않아요. (PR #78 리뷰)
  @override
  Future<void> signup(SignupRequest request, {required bool aiPhoto}) async {
    final json = await _client.post('/api/v1/auth/signup', request.toJson());
    final accessToken = json['accessToken'];
    if (accessToken is! String || accessToken.isEmpty) return;
    try {
      await _client.postWithToken(
        ConsentService.consentsPath,
        ConsentService.agreeBody(aiPhoto: aiPhoto),
        accessToken: accessToken,
      );
    } on AuthException {
      // 가입은 이미 끝났어요. 동의를 저장하지 못했으면 서버에 빠진 동의로 남아서,
      // 이 계정으로 로그인할 때 약관 화면에서 다시 받아요.
    }
  }
}

/// 가짜 회원가입 서비스 (테스트·서버 없이 화면 확인용)
class FakeSignupService implements SignupService {
  const FakeSignupService({this.delay = const Duration(milliseconds: 500)});

  /// 서버 응답을 기다리는 것처럼 잠깐 멈추는 시간
  final Duration delay;

  /// 이미 가입된 것으로 칠 아이디
  static const takenLoginIds = {'test1', 'admin', 'toggleme'};

  /// 맞는 것으로 칠 인증번호
  static const validCode = '123456';

  @override
  Future<LoginIdCheck> checkLoginId(String loginId) async {
    await Future<void>.delayed(delay);
    return takenLoginIds.contains(loginId)
        ? LoginIdCheck.taken
        : LoginIdCheck.available;
  }

  @override
  Future<void> requestEmailCode(String email) => Future<void>.delayed(delay);

  @override
  Future<String> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    await Future<void>.delayed(delay);
    if (code != validCode) {
      throw const AuthException(
        AuthErrorCode.emailVerificationCodeInvalid,
        '인증번호가 올바르지 않아요.',
      );
    }
    return 'fake-verification-token';
  }

  @override
  Future<void> signup(SignupRequest request, {required bool aiPhoto}) async {
    await Future<void>.delayed(delay);
    if (takenLoginIds.contains(request.account.loginId)) {
      throw const AuthException(
        AuthErrorCode.loginIdAlreadyExists,
        '이미 사용 중인 아이디예요.',
      );
    }
  }
}
