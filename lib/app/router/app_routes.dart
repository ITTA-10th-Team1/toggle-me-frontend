class AppRoutes {
  AppRoutes._();

  static const onboarding = '/onboarding';
  static const guestIntro = '/guest-intro';
  static const memberSetup = '/member-setup';

  static const login = '/login';
  static const signup = '/signup';

  /// 약관 동의. 자체 가입은 가입 전에, 카카오·구글·기존 회원은 로그인 후에 와요.
  static const termsAgreement = '/terms-agreement';

  /// 로그인 후 약관 동의 (동의하면 회원 설정으로)
  static const loginTermsAgreement = '/terms-agreement?after=login';

  static const room = '/room';
  static const items = '/items';
  static const itemCreate = '/items/create';
  static const itemDetail = '/items/:itemId';

  static const pinboard = '/pinboard';
  static const guestbook = '/guestbook';
  static const shop = '/shop';
  static const calendar = '/calendar';
  static const social = '/social';

  static const mypage = '/mypage';
  static const mypageHashtags = '/mypage/hashtags';

  /// 프로필 편집 (마이페이지 [편집])
  static const mypageProfile = '/mypage/profile';
  static const notifications = '/notifications';

  /// 웹 회원 탈퇴 (앱 없이 탈퇴, 스토어 정책). 주소: www.toggleme.site/#/delete-account
  static const accountDelete = '/delete-account';
}
