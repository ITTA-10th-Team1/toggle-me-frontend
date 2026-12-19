import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/auth/data/consent_store.dart';

/// 웹은 가입 후 다시 로그인해서, 가입 때 받은 동의를 그 로그인까지 기억해요.
void main() {
  setUp(SignupConsent.clear);

  test('가입을 마치면 이번 가입 흐름은 끝나고, 동의는 다음 로그인 한 번만 꺼낼 수 있다', () {
    SignupConsent.agree(aiPhoto: true);
    SignupConsent.finishSignup();

    expect(SignupConsent.isAgreed, isFalse); // /signup으로 바로 들어오면 약관부터
    expect(SignupConsent.takeAfterSignup(), isTrue);
    expect(SignupConsent.takeAfterSignup(), isNull); // 두 번째 로그인에는 없어요
  });

  test('AI 사진 분석을 빼고 가입하면 false를 남긴다', () {
    SignupConsent.agree();
    SignupConsent.finishSignup();

    expect(SignupConsent.takeAfterSignup(), isFalse);
  });

  test('가입하지 않고 그만두면 남는 동의가 없다', () {
    SignupConsent.agree(aiPhoto: true);
    SignupConsent.clear();

    expect(SignupConsent.takeAfterSignup(), isNull);
  });
}
