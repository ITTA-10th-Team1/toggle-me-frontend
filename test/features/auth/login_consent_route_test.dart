import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toggle_me/app/router/app_router.dart';
import 'package:toggle_me/app/router/app_routes.dart';
import 'package:toggle_me/core/network/member_api.dart';
import 'package:toggle_me/features/auth/data/consent_store.dart';
import 'package:toggle_me/features/auth/data/models/login_response.dart';
import 'package:toggle_me/features/auth/presentation/login_screen.dart';
import 'package:toggle_me/features/auth/presentation/terms_agreement_screen.dart';

/// 로그인한 계정의 동의 상태([missing])를 돌려주는 가짜 서버. 받은 요청을 기록해요.
class _Server implements HttpClientAdapter {
  _Server(this.missing);

  final List<String> missing;
  final requests = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add('${options.method} ${options.path}');
    final body = options.path == '/api/v1/members/me' && options.method == 'GET'
        ? {
            'memberId': 2,
            'nickname': '다른 계정',
            'onboardingStep': 'DONE',
            'missingConsents': missing,
            'aiPhotoConsented': false,
          }
        : <String, dynamic>{};
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// 로그인 화면에서 로그인을 마친 것처럼 해요. (가입을 마친 계정)
Future<void> _finishLogin(WidgetTester tester) async {
  final login = tester.widget<LoginScreen>(find.byType(LoginScreen));
  login.onAuthenticated!(
    LoginResponse.fromJson({
      'accessToken': 'other',
      'refreshToken': 'other',
      'tokenType': 'Bearer',
      'expiresIn': 1800,
      'onboardingRequired': false,
      'onboardingStep': 'DONE',
    }),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

/// 로그인한 계정에 빠진 동의가 [missing]일 때, 로그인을 마치고 난 뒤의 화면까지 가요.
Future<_Server> _loginWith(WidgetTester tester, List<String> missing) async {
  FlutterSecureStorage.setMockInitialValues({
    'accessToken': 'other',
    'refreshToken': 'other',
  });
  SharedPreferences.setMockInitialValues({});
  final server = _Server(missing);
  final oldAdapter = memberApi.dio.httpClientAdapter;
  final oldBaseUrl = memberApi.dio.options.baseUrl;
  memberApi.dio.httpClientAdapter = server;
  memberApi.dio.options.baseUrl = 'https://test.invalid';
  addTearDown(() {
    memberApi.dio.httpClientAdapter = oldAdapter;
    memberApi.dio.options.baseUrl = oldBaseUrl;
    SignupConsent.clear();
  });

  // 이 탭에서 다른 사람이 가입하려고 AI 사진 분석까지 동의해 둔 상태예요.
  SignupConsent.agree(aiPhoto: true);

  appRouter.go(AppRoutes.login);
  await tester.pumpWidget(
    ProviderScope(child: MaterialApp.router(routerConfig: appRouter)),
  );
  await tester.pumpAndSettle();
  await _finishLogin(tester);
  return server;
}

void main() {
  testWidgets('같은 탭에서 고른 가입 동의를 로그인한 계정에 저장하지 않고, 약관 화면을 보여준다', (tester) async {
    final server = await _loginWith(tester, ['TERMS', 'PRIVACY', 'AGE_18']);

    expect(
      server.requests,
      isNot(contains('POST /api/v1/members/me/consents')),
    );
    expect(find.byType(TermsAgreementScreen), findsOneWidget);
  });

  testWidgets('로그인한 계정이 이미 동의했으면 약관 화면 없이 넘어간다', (tester) async {
    final server = await _loginWith(tester, []);

    expect(
      server.requests,
      isNot(contains('POST /api/v1/members/me/consents')),
    );
    expect(find.byType(TermsAgreementScreen), findsNothing);
    expect(find.byType(LoginScreen), findsNothing);
  });
}
