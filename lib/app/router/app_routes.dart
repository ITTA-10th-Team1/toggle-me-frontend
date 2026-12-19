class AppRoutes {
  AppRoutes._();

  static const onboarding = '/onboarding';
  static const guestIntro = '/guest-intro';
  static const memberSetup = '/member-setup';

  static const login = '/login';
  static const signup = '/signup';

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
  static const notifications = '/notifications';

  /// 웹 회원 탈퇴 (앱 없이 탈퇴, 스토어 정책). 주소: www.toggleme.site/#/delete-account
  static const accountDelete = '/delete-account';
}
