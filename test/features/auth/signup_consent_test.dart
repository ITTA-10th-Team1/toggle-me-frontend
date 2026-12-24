import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/auth/data/consent_store.dart';

/// 자체 가입의 동의는 그 가입 흐름에서만 써요.
void main() {
  setUp(SignupConsent.clear);
  tearDown(SignupConsent.clear);

  test('동의하면 가입 화면에 들어갈 수 있고, AI 사진 분석 선택도 기억한다', () {
    expect(SignupConsent.redirectUnlessAgreed('/terms'), '/terms');

    SignupConsent.agree(aiPhoto: true);

    expect(SignupConsent.redirectUnlessAgreed('/terms'), isNull);
    expect(SignupConsent.aiPhoto, isTrue);
  });

  test('가입을 마치거나 그만두면 남는 동의가 없다', () {
    SignupConsent.agree(aiPhoto: true);
    SignupConsent.clear();

    expect(SignupConsent.isAgreed, isFalse); // /signup으로 바로 들어오면 약관부터
    expect(SignupConsent.aiPhoto, isFalse);
  });
}
