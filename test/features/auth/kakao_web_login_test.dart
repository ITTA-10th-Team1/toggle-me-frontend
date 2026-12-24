import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/auth/data/auth_service.dart';
import 'package:toggle_me/features/auth/data/kakao_web_login.dart';
import 'package:toggle_me/features/auth/data/models/auth_error_code.dart';
import 'package:toggle_me/features/auth/data/models/login_response.dart';
import 'package:toggle_me/features/auth/data/models/onboarding_step.dart';
import 'package:toggle_me/features/auth/presentation/login_screen.dart';
import 'package:toggle_me/features/auth/presentation/widgets/primary_button.dart';

const _redirectUri = 'https://example.com/oauth/kakao';

/// 카카오 페이지에 실제로 가지 않는 가짜. [result]는 카카오에서 돌아온 결과예요.
class _FakeKakaoWebLogin implements KakaoWebLogin {
  _FakeKakaoWebLogin({this.result});

  KakaoWebLoginResult? result;
  int authorizeCount = 0;

  @override
  bool get isAvailable => true;

  @override
  String get redirectUri => _redirectUri;

  @override
  void authorize() => authorizeCount++;

  @override
  KakaoWebLoginResult? takeResult() {
    final taken = result;
    result = null;
    return taken;
  }
}

/// 서버 대신 [reply]를 돌려주는 가짜 로그인 담당
class _FakeAuthService extends AuthService {
  final reply = Completer<LoginResponse>();
  final codes = <(String, String)>[];

  @override
  Future<LoginResponse> loginWithKakaoCode({
    required String code,
    required String redirectUri,
  }) {
    codes.add((code, redirectUri));
    return reply.future;
  }
}

LoginResponse _response() => LoginResponse.fromJson({
  'accessToken': 'access',
  'refreshToken': 'refresh',
  'tokenType': 'Bearer',
  'expiresIn': 1800,
  'onboardingRequired': true,
  'onboardingStep': 'PROFILE',
});

void main() {
  group('카카오에서 돌아온 값 읽기', () {
    KakaoWebLoginResult parse(Map<String, String> query, {String? saved}) =>
        KakaoWebLoginResult.parse(query, savedState: saved);

    test('state가 내가 보낸 값이면 인가 코드를 쓴다', () {
      final result = parse({'code': 'abc', 'state': 's1'}, saved: 's1');
      expect(result, isA<KakaoWebLoginCode>());
      expect((result as KakaoWebLoginCode).code, 'abc');
    });

    test('state가 다르거나 없으면 인가 코드를 쓰지 않는다', () {
      for (final result in [
        parse({'code': 'abc', 'state': 'other'}, saved: 's1'),
        parse({'code': 'abc'}, saved: 's1'),
        parse({'code': 'abc', 'state': 's1'}),
        parse({'code': 'abc'}),
        parse({}),
      ]) {
        expect(result, isA<KakaoWebLoginCanceled>());
      }
    });

    test('카카오에서 취소하면 취소, 다른 오류는 실패', () {
      expect(
        parse({'error': 'access_denied', 'state': 's1'}, saved: 's1'),
        isA<KakaoWebLoginCanceled>(),
      );
      expect(
        parse({'error': 'server_error', 'state': 's1'}, saved: 's1'),
        isA<KakaoWebLoginFailed>(),
      );
      expect(
        parse({'code': '', 'state': 's1'}, saved: 's1'),
        isA<KakaoWebLoginFailed>(),
      );
    });
  });

  group('돌아온 주소 글자 읽기', () {
    test('?가 있어도 없어도 인가 코드를 읽는다', () {
      for (final search in ['?code=a%2Bb&state=s1', 'code=a%2Bb&state=s1']) {
        final result = KakaoWebLoginResult.fromSearch(search, savedState: 's1');
        expect((result as KakaoWebLoginCode).code, 'a+b');
      }
    });

    test('깨진 주소는 오류 없이 무시한다', () {
      for (final search in [
        '?code=%zz&state=s1',
        '?code=%E0%A4&state=s1',
        '?',
        '',
      ]) {
        expect(
          KakaoWebLoginResult.fromSearch(search, savedState: 's1'),
          isA<KakaoWebLoginCanceled>(),
          reason: search,
        );
      }
    });
  });

  group('로그인 화면', () {
    late _FakeAuthService auth;
    late List<LoginResponse> authenticated;

    Future<void> pump(WidgetTester tester, _FakeKakaoWebLogin kakao) async {
      auth = _FakeAuthService();
      authenticated = [];
      tester.view.physicalSize = const Size(412, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(
            authService: auth,
            kakaoWebLogin: kakao,
            onAuthenticated: authenticated.add,
          ),
        ),
      );
      await tester.pump();
    }

    bool isLoading(WidgetTester tester) =>
        tester.widget<PrimaryButton>(find.byType(PrimaryButton)).isLoading;

    final kakaoButton = find.byWidgetPredicate(
      (widget) => widget is Image && widget.semanticLabel == '카카오 로그인',
    );

    testWidgets('카카오 버튼을 누르면 카카오 페이지로 가고 로딩은 켜지 않는다', (tester) async {
      final kakao = _FakeKakaoWebLogin();
      await pump(tester, kakao);

      await tester.tap(kakaoButton);
      await tester.pump();

      expect(kakao.authorizeCount, 1);
      expect(isLoading(tester), isFalse);
      expect(auth.codes, isEmpty);
    });

    testWidgets('인가 코드로 돌아오면 로딩을 보여주고, 로그인되면 다음으로 넘긴다', (tester) async {
      await pump(
        tester,
        _FakeKakaoWebLogin(result: const KakaoWebLoginCode('abc')),
      );

      expect(auth.codes, [('abc', _redirectUri)]);
      expect(isLoading(tester), isTrue);

      auth.reply.complete(_response());
      await tester.pump();
      await tester.pump();

      expect(authenticated.single.onboardingStep, OnboardingStep.profile);
      expect(isLoading(tester), isFalse);
    });

    testWidgets('서버가 거절하면 안내를 보여주고 다시 시도할 수 있다', (tester) async {
      final kakao = _FakeKakaoWebLogin(result: const KakaoWebLoginCode('abc'));
      await pump(tester, kakao);

      auth.reply.completeError(
        const AuthException('KAKAO_API_ERROR', '카카오 서버와 통신 중 오류가 발생했습니다.'),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('카카오 서버와 통신 중 오류가 발생했습니다.'), findsOneWidget);
      expect(authenticated, isEmpty);
      expect(isLoading(tester), isFalse);

      await tester.tap(kakaoButton);
      expect(kakao.authorizeCount, 1);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('인가 코드가 만료되면 쉬운 말로 다시 시도하라고 알려준다', (tester) async {
      await pump(
        tester,
        _FakeKakaoWebLogin(result: const KakaoWebLoginCode('old')),
      );

      auth.reply.completeError(
        const AuthException('INVALID_KAKAO_TOKEN', '유효하지 않은 카카오 토큰입니다.'),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('카카오 로그인 시간이 지났어요. 다시 시도해 주세요.'), findsOneWidget);
      expect(find.text('유효하지 않은 카카오 토큰입니다.'), findsNothing);
      expect(isLoading(tester), isFalse);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('취소하고 돌아오면 안내 없이 로그인 화면에 그대로 있다', (tester) async {
      await pump(
        tester,
        _FakeKakaoWebLogin(result: const KakaoWebLoginCanceled()),
      );

      expect(auth.codes, isEmpty);
      expect(isLoading(tester), isFalse);
      expect(find.textContaining('카카오 로그인을 하지 못했어요'), findsNothing);
    });

    testWidgets('카카오 오류로 돌아오면 안내를 보여준다', (tester) async {
      await pump(
        tester,
        _FakeKakaoWebLogin(result: const KakaoWebLoginFailed()),
      );
      await tester.pump();

      expect(find.text('카카오 로그인을 하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
      expect(auth.codes, isEmpty);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });
  });

  test('돌아오는 페이지와 Dart 코드가 같은 저장 이름을 쓴다', () {
    const key = "'toggleme.login.kakaoReturn'";
    expect(
      File('web/oauth/kakao/index.html').readAsStringSync(),
      contains(key),
    );
    expect(
      File('lib/features/auth/data/kakao_web_login_web.dart')
          .readAsStringSync(),
      contains(key),
    );
  });
}
