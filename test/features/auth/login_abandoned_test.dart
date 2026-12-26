import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/auth/data/auth_api_client.dart';
import 'package:toggle_me/features/auth/data/auth_service.dart';
import 'package:toggle_me/features/auth/data/kakao_web_login.dart';
import 'package:toggle_me/features/auth/data/models/login_response.dart';
import 'package:toggle_me/features/auth/data/token_storage.dart';
import 'package:toggle_me/features/auth/presentation/login_screen.dart';

/// 로그인 응답을 기다리다 화면을 나간 뒤, 늦게 온 응답이 토큰을 바꾸지 않는지 확인해요. (PR #80 리뷰)

/// 응답을 원하는 때에 보낼 수 있는 가짜 서버
class _SlowApiClient extends AuthApiClient {
  final reply = Completer<Map<String, dynamic>>();
  int requestCount = 0;

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) {
    requestCount++;
    return reply.future;
  }
}

/// 기기 저장소 대신 메모리에 저장하는 가짜 (두 로그인 화면이 같이 써요)
class _MemoryTokenStorage extends TokenStorage {
  String? accessToken;
  String? refreshToken;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
  }
}

/// 카카오 페이지에서 인가 코드를 받아 돌아온 상태
class _ReturnedFromKakao implements KakaoWebLogin {
  KakaoWebLoginResult? _result = const KakaoWebLoginCode('abc');

  @override
  bool get isAvailable => true;

  @override
  String get redirectUri => 'https://example.com/oauth/kakao';

  @override
  void authorize() {}

  @override
  KakaoWebLoginResult? takeResult() {
    final taken = _result;
    _result = null;
    return taken;
  }
}

Map<String, dynamic> _tokensOf(String account) => {
  'accessToken': '$account-access',
  'refreshToken': '$account-refresh',
  'tokenType': 'Bearer',
  'expiresIn': 1800,
  'onboardingRequired': false,
  'onboardingStep': 'DONE',
};

void main() {
  late _MemoryTokenStorage storage;
  late List<LoginResponse> authenticated;

  setUp(() {
    storage = _MemoryTokenStorage();
    authenticated = [];
  });

  /// 로그인 화면을 새로 열어요. [name]이 다르면 앞 화면은 닫혀요.
  Future<void> openLogin(
    WidgetTester tester,
    String name,
    _SlowApiClient api, {
    KakaoWebLogin? kakao,
  }) async {
    tester.view.physicalSize = const Size(412, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          key: ValueKey(name),
          authService: AuthService(apiClient: api, tokenStorage: storage),
          kakaoWebLogin: kakao,
          onAuthenticated: authenticated.add,
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> pressLogin(WidgetTester tester, String id) async {
    await tester.enterText(find.byType(TextField).at(0), id);
    await tester.enterText(find.byType(TextField).at(1), 'abcd123!');
    await tester.pump();
    await tester.tap(find.text('로그인'));
    await tester.pump();
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Text('다른 화면')));
    await tester.pump();
  }

  testWidgets('카카오 응답을 기다리다 나가면, 늦게 온 응답으로 토큰을 저장하지 않는다', (tester) async {
    final api = _SlowApiClient();
    await openLogin(tester, 'kakao', api, kakao: _ReturnedFromKakao());
    expect(api.requestCount, 1);

    await leave(tester);
    api.reply.complete(_tokensOf('kakao'));
    await tester.pumpAndSettle();

    expect(storage.accessToken, isNull);
    expect(storage.refreshToken, isNull);
    expect(authenticated, isEmpty);
  });

  testWidgets('나간 뒤 다른 계정으로 로그인하면, 늦게 온 카카오 응답이 토큰을 덮어쓰지 않는다', (tester) async {
    final kakaoApi = _SlowApiClient();
    await openLogin(tester, 'kakao', kakaoApi, kakao: _ReturnedFromKakao());

    final otherApi = _SlowApiClient();
    await openLogin(tester, 'other', otherApi);
    await pressLogin(tester, 'other1');
    otherApi.reply.complete(_tokensOf('other'));
    await tester.pumpAndSettle();
    expect(storage.accessToken, 'other-access');

    kakaoApi.reply.complete(_tokensOf('kakao'));
    await tester.pumpAndSettle();

    expect(storage.accessToken, 'other-access');
    expect(storage.refreshToken, 'other-refresh');
    expect(authenticated, hasLength(1));
  });

  testWidgets('아이디 로그인도 응답을 기다리다 나가면 토큰을 저장하지 않는다', (tester) async {
    final api = _SlowApiClient();
    await openLogin(tester, 'id', api);
    await pressLogin(tester, 'toggle01');
    expect(api.requestCount, 1);

    await leave(tester);
    api.reply.complete(_tokensOf('id'));
    await tester.pumpAndSettle();

    expect(storage.accessToken, isNull);
    expect(authenticated, isEmpty);
  });

  testWidgets('화면에 그대로 있으면 늦게 온 응답도 저장하고 다음으로 넘긴다', (tester) async {
    final api = _SlowApiClient();
    await openLogin(tester, 'kakao', api, kakao: _ReturnedFromKakao());

    await tester.pump(const Duration(seconds: 8));
    api.reply.complete(_tokensOf('kakao'));
    await tester.pumpAndSettle();

    expect(storage.accessToken, 'kakao-access');
    expect(authenticated, hasLength(1));
  });
}
