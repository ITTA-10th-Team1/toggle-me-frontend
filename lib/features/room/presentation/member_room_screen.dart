import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/network/member_api.dart';
import '../../../core/widgets/app_notice.dart';
import '../../auth/data/consent_service.dart';
import '../../auth/presentation/terms_agreement_screen.dart';
import '../../guide/data/guide_progress_store.dart';
import '../../guide/presentation/tutorial_coach.dart';
import '../../guide/presentation/usage_guide_screen.dart';
import '../../mypage/data/models/my_profile.dart';
import '../../social/presentation/widgets/share_taste_dialog.dart';
import '../data/room_repository.dart';
import '../data/room_weather_service.dart';
import '../data/weather_region_store.dart';
import '../domain/room_data.dart';
import '../domain/room_weather.dart';
import 'room_edit_screen.dart';
import 'room_mood_hashtags.dart';
import 'room_screen.dart';

class MemberRoomScreen extends StatefulWidget {
  const MemberRoomScreen({super.key, this.repository, this.guideProgress});
  final RoomRepository? repository;
  final GuideProgressStore? guideProgress;
  @override
  State<MemberRoomScreen> createState() => _MemberRoomScreenState();
}

class _MemberRoomScreenState extends State<MemberRoomScreen>
    with WidgetsBindingObserver {
  late final repo = widget.repository ?? RoomRepository(memberApi);
  RoomData? room;
  String? error;
  bool loading = true;
  int generation = 0;
  late final guideProgress = widget.guideProgress ?? GuideProgressStore();
  bool guideChecked = false;
  bool guideOpen = false;
  final _recordKey = GlobalKey();
  bool _showRecordHint = false;
  bool _opening = false;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _endGuide() async {
    final id = memberId;
    if (id == null) return;
    await guideProgress.complete(id);
    if (mounted && memberId == id) {
      setState(() => _showRecordHint = false);
    }
  }

  Future<bool> _finish() async {
    try {
      await _endGuide();
      return true;
    } catch (_) {
      if (mounted) showAppNotice(context, '완료 정보를 저장하지 못했어요. 다시 시도해 주세요.');
      return false;
    }
  }

  Future<void> _openCollection(int typeId) async {
    if (_opening || _showRecordHint) return;
    _opening = true;
    try {
      await open(
        Uri(
          path: AppRoutes.items,
          queryParameters: {'furnitureTypeId': '$typeId'},
        ).toString(),
      );
    } finally {
      _opening = false;
    }
  }

  bool _openingEditor = false;
  int? memberId;
  int? sparklingFurnitureTypeId;
  RoomWeather? _weather;
  WeatherRegion? _weatherRegion;
  String nickname = 'OO';
  String? _profileImageUrl;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final account = memberId;
    if (state == AppLifecycleState.resumed &&
        account != null &&
        !loading &&
        !_showRecordHint &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(_loadWeather(account, generation));
    }
  }

  Future<void> load({int? recordedFurnitureTypeId, int? recordedBy}) async {
    final request = ++generation;
    bool isActive() => mounted && request == generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final hasSession = await repo.api.hasSession;
      if (!mounted || request != generation) return;
      if (!hasSession) {
        context.go(AppRoutes.login);
        return;
      }
      final session = await repo.api.captureSession(isActive: isActive);
      final me = await repo.me(session: session);
      if (!mounted || request != generation) return;
      final account = (me['memberId'] as num).toInt();
      if (memberId != account) {
        _weather = null;
        _weatherRegion = null;
        _showRecordHint = false;
        guideChecked = false;
      }
      memberId = account;
      nickname = me['nickname'] as String? ?? 'OO';
      _profileImageUrl = MyProfile.profileImageUrlOf(me);
      if (me['onboardingStep'] != 'DONE') {
        if (mounted) context.go(AppRoutes.memberSetup);
        return;
      }
      if (ConsentStatus.fromMe(me)?.hasMissing == true) {
        context.go(TermsNext.termsRoute(TermsNext.room));
        return;
      }
      final data = await repo.load(memberId: account, session: session);
      await session.ensureActive();
      if (!mounted || request != generation) return;
      if (data == null) {
        context.go(AppRoutes.memberSetup);
        return;
      }
      setState(() {
        room = data;
        sparklingFurnitureTypeId = recordedBy == memberId
            ? recordedFurnitureTypeId
            : null;
        loading = false;
      });
      if (!guideChecked) {
        guideChecked = true;
        final completed = await guideProgress.hasCompleted(memberId!);
        if (!mounted || request != generation) return;
        if (!completed) {
          await WidgetsBinding.instance.endOfFrame;
          if (mounted && ModalRoute.of(context)?.isCurrent == true) {
            await showGuide();
          }
        }
      }
      if (mounted &&
          !_showRecordHint &&
          request == generation &&
          ModalRoute.of(context)?.isCurrent == true) {
        unawaited(_loadWeather(account, request));
      }
    } catch (e) {
      if (!mounted || request != generation) return;
      if (e is MemberApiException &&
          ['UNAUTHORIZED', 'INVALID_REFRESH_TOKEN'].contains(e.code)) {
        context.go(AppRoutes.login);
      } else {
        setState(() {
          error = '$e';
          loading = false;
        });
      }
    }
  }

  Future<void> _loadWeather(int account, int request) async {
    bool isActive() =>
        mounted &&
        memberId == account &&
        request == generation &&
        ModalRoute.of(context)?.isCurrent == true;
    final region = await const WeatherRegionStore().read(memberId: account);
    if (!isActive()) return;
    if (_weatherRegion != region) {
      setState(() {
        _weatherRegion = region;
        _weather = null;
      });
    }
    final weather = await roomWeatherService.read(
      api: repo.api,
      memberId: account,
      region: region,
      isActive: isActive,
    );
    if (isActive() && _weatherRegion == region && weather != _weather) {
      setState(() => _weather = weather);
    }
  }

  Future<void> open(String path) async {
    await context.push(path);
    if (mounted && ModalRoute.of(context)?.isCurrent == true) await load();
  }

  Future<void> logout() async {
    generation++;
    setState(() => loading = true);
    try {
      await repo.api.logout();
    } catch (_) {
      if (mounted) {
        showAppNotice(context, '기기에서는 로그아웃했어요. 서버 연결은 확인하지 못했어요.');
      }
    }
    if (mounted) context.go(AppRoutes.login);
  }

  Future<void> openRecording() async {
    if (_opening) return;
    _opening = true;
    final recordingMemberId = memberId;
    try {
      if (_showRecordHint && !await _finish()) return;
      if (!mounted) return;
      final result = await context.push<Object?>(AppRoutes.itemCreate);
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        await load(
          recordedFurnitureTypeId: result is int ? result : null,
          recordedBy: recordingMemberId,
        );
      }
    } finally {
      _opening = false;
    }
  }

  Future<void> editRoom(RoomData data, {bool replayGuide = false}) async {
    if (_openingEditor || _showRecordHint) return;
    _openingEditor = true;
    final request = generation;
    try {
      final session = await repo.api.captureSession(
        isActive: () => mounted && generation == request,
      );
      final member = await repo.me(session: session);
      if (!mounted || generation != request) return;
      if ((member['memberId'] as num).toInt() != memberId) {
        await load();
        return;
      }
      final account = memberId!;
      assert(() {
        final items = data.furniture.map(
          (item) =>
              "${item.code}:${item.scene['objectNodeName']}:${item.hidden ? 'hidden' : 'visible'}",
        );
        debugPrint('Room furniture: ${items.join(', ')}');
        return true;
      }());
      final showGuide =
          replayGuide || !await guideProgress.hasCompletedRoomEdit(account);
      if (!mounted || generation != request) return;
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => RoomEditScreen(
            furniture: data.furniture,
            showGuide: showGuide,
            onGuideComplete: () => guideProgress.completeRoomEdit(account),
            onSave: (draft) =>
                repo.saveEdits(account, data, draft, session: session),
          ),
        ),
      );
      if (saved == true && mounted && generation == request) {
        await load();
      }
    } on MemberApiException catch (error) {
      if (mounted) showAppNotice(context, error.message);
    } finally {
      _openingEditor = false;
    }
  }

  Future<void> showGuide() async {
    if (guideOpen || memberId == null) return;
    guideOpen = true;
    final account = memberId!;
    try {
      await showUsageGuide(
        context,
        nickname: nickname,
        onComplete: () => _endGuide(),
        onRoomEdit: () {
          final data = room;
          if (mounted && memberId == account && data != null) {
            unawaited(editRoom(data, replayGuide: true));
          }
        },
        onStart: () {
          if (!mounted || account != memberId) return;
          setState(() => _showRecordHint = true);
        },
      );
    } finally {
      guideOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (error != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error!, textAlign: TextAlign.center),
              TextButton(onPressed: load, child: const Text('다시 시도')),
              TextButton(
                onPressed: () => context.go(AppRoutes.login),
                child: const Text('로그인하기'),
              ),
            ],
          ),
        ),
      );
    }
    final data = room!;
    final step = _showRecordHint
        ? CoachStep(
            1,
            _recordKey,
            '첫 취향을 기록해볼게요!\n‘기록하기’를 눌러주세요.',
            emphasis: '‘기록하기’',
            onNext: openRecording,
            above: true,
          )
        : null;
    return PopScope(
      canPop: !_showRecordHint,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop &&
            _showRecordHint &&
            await confirmTutorialExit(context) &&
            mounted) {
          await _finish();
        }
      },
      child: TutorialCoach(
        step: step,
        onExit: () => _finish(),
        child: RoomScreen(
          recordKey: _recordKey,
          showHint: !_showRecordHint,

          key: ValueKey('${data.id}-$generation'),
          furniture: data.furniture,
          sparklingFurnitureTypeId: sparklingFurnitureTypeId,
          weather: _weather,
          moodHashtags: data.tags
              .map(
                (tag) => RoomMoodHashtag(
                  categoryId:
                      data.furniture
                          .where((e) => e.typeId == tag['furnitureTypeId'])
                          .firstOrNull
                          ?.code ??
                      '',
                  text: tag['name'] as String,
                ),
              )
              .toList(),
          onFurnitureTap: (code) {
            final furniture = data.furniture.firstWhere(
              (e) => e.code == code && !e.hidden,
            );

            _openCollection(furniture.feedTypeId);
          },
          onProfile: () => open(AppRoutes.mypage),
          profileImageUrl: _profileImageUrl,
          onLogout: logout,
          onGuide: showGuide,
          onEdit: () => editRoom(data),
          onRecord: openRecording,
          onShare: () => showShareTasteDialog(
            context,
            tags: data.tags.map((tag) => tag['name'] as String).toList(),
            nickname: nickname,
          ),
        ),
      ),
    );
  }
}
