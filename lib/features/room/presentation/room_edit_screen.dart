import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/network/member_api.dart';
import '../domain/room_data.dart';
import 'room_edit_catalog.dart';
import 'room_model_view.dart';

class RoomEditScreen extends StatefulWidget {
  const RoomEditScreen({
    super.key,
    required this.furniture,
    required this.onSave,
  });

  final List<RoomFurniture> furniture;
  final Future<void> Function(List<RoomFurniture>) onSave;

  @override
  State<RoomEditScreen> createState() => _RoomEditScreenState();
}

class _RoomEditScreenState extends State<RoomEditScreen> {
  static const _maximumHidden = 1;
  late List<RoomFurniture> _draft = List.of(widget.furniture);
  RoomEditCatalog? _designs;
  int _previewVersion = 0;
  bool _saving = false;
  bool _confirming = false;
  String? _notice;
  Timer? _noticeTimer;

  bool get _changed => _draft.indexed.any(
    (entry) => entry.$2.hidden != widget.furniture[entry.$1].hidden,
  );

  @override
  void dispose() {
    _noticeTimer?.cancel();
    super.dispose();
  }

  void _showNotice(String message) {
    _noticeTimer?.cancel();
    setState(() => _notice = message);
    _noticeTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _notice = null);
    });
  }

  String? _placementError(List<RoomFurniture> furniture) {
    final hidden = furniture.where((item) => item.hidden).length;
    if (hidden > _maximumHidden) return '가구는 최대 1개까지 뺄 수 있어요';
    return null;
  }

  void _toggle(RoomFurniture item) {
    if (_saving) return;
    final next = _draft
        .map(
          (furniture) => furniture.typeId == item.typeId
              ? RoomFurniture.fromJson({
                  ...furniture.scene,
                  'hidden': !item.hidden,
                })
              : furniture,
        )
        .toList();
    // Older rooms can restore furniture before sending a valid selection.
    if (_placementError(next) case final String error when !item.hidden) {
      _showNotice(error);
      return;
    }
    setState(() {
      _draft = next;
      _notice = null;
      _previewVersion++;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_changed) {
      Navigator.of(context).pop(false);
      return;
    }
    if (_placementError(_draft) case final String error) {
      _showNotice(error);
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.onSave(List.unmodifiable(_draft));
      if (mounted) Navigator.of(context).pop(true);
    } on MemberApiException catch (error) {
      if (mounted) _showNotice(error.message);
    } catch (_) {
      if (mounted) _showNotice('방 편집을 저장하지 못했어요. 다시 시도해 주세요.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _close({bool fromBack = false}) async {
    if (_saving || _confirming) return;
    if (fromBack && _designs != null) {
      setState(() => _designs = null);
      return;
    }
    if (!_changed) {
      Navigator.of(context).pop(false);
      return;
    }
    _confirming = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (_) => const _DiscardRoomEditDialog(),
    );
    _confirming = false;
    if (mounted && discard == true) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final designs = _designs;
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close(fromBack: true));
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                    child: SizedBox(
                      height: 48,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Text(
                            '방 편집',
                            style: AppTextStyles.head2.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: IconButton(
                              tooltip: '방 편집 닫기',
                              onPressed: _saving ? null : _close,
                              style: IconButton.styleFrom(
                                backgroundColor: AppColors.surfaceMuted,
                              ),
                              icon: const Icon(Icons.close, size: 20),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _saving ? null : _save,
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.roomAccent,
                              ),
                              child: _saving
                                  ? const SizedBox.square(
                                      dimension: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text(
                                      '저장',
                                      style: AppTextStyles.body1,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final preferredPanel = designs == null ? 405.0 : 510.0;
                        final panelHeight = math.min(
                          preferredPanel,
                          constraints.maxHeight * (designs == null ? .54 : .65),
                        );
                        return Column(
                          children: [
                            Expanded(
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  RoomModelView(
                                    key: ValueKey(_previewVersion),
                                    furniture: _draft,
                                  ),
                                  if (_notice case final String notice)
                                    Positioned(
                                      left: 12,
                                      right: 12,
                                      bottom: 14,
                                      child: Center(
                                        child: _RoomEditNotice(notice),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(
                              height: panelHeight,
                              child: DecoratedBox(
                                decoration: const BoxDecoration(
                                  color: AppColors.white,
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(18),
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    const Padding(
                                      padding: EdgeInsets.only(
                                        top: 9,
                                        bottom: 10,
                                      ),
                                      child: _SheetHandle(),
                                    ),
                                    Expanded(
                                      child: designs == null
                                          ? _FurniturePanel(
                                              key: const PageStorageKey(
                                                'room-edit-furniture',
                                              ),
                                              furniture: _draft,
                                              onToggle: _saving
                                                  ? null
                                                  : _toggle,
                                              onDesigns: _saving
                                                  ? null
                                                  : (catalog) => setState(
                                                      () => _designs = catalog,
                                                    ),
                                            )
                                          : _DesignPanel(
                                              catalog: designs,
                                              onBack: () => setState(
                                                () => _designs = null,
                                              ),
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) => Container(
    height: 5,
    width: 42,
    decoration: BoxDecoration(
      color: AppColors.border,
      borderRadius: BorderRadius.circular(8),
    ),
  );
}

class _FurniturePanel extends StatelessWidget {
  const _FurniturePanel({
    super.key,
    required this.furniture,
    required this.onToggle,
    required this.onDesigns,
  });

  final List<RoomFurniture> furniture;
  final ValueChanged<RoomFurniture>? onToggle;
  final ValueChanged<RoomEditCatalog>? onDesigns;

  @override
  Widget build(BuildContext context) {
    final supported = [
      for (final item in furniture)
        if (RoomEditCatalog.forFurniture(item)
            case final RoomEditCatalog catalog)
          (item, catalog),
    ];
    return SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.only(top: 16, bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final hidden in [false, true]) ...[
            if (hidden) const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                hidden ? '추가할 수 있는 가구' : '배치된 가구',
                style: AppTextStyles.head3.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 8),
            _TileRow(
              children: [
                for (final (item, catalog) in supported)
                  if (item.hidden == hidden)
                    _FurnitureTile(
                      catalog: catalog,
                      hidden: hidden,
                      onOpen: onDesigns == null
                          ? null
                          : () => onDesigns!(catalog),
                      onToggle: onToggle == null ? null : () => onToggle!(item),
                    ),
                if (hidden) const _ComingSoonTile(),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TileRow extends StatelessWidget {
  const _TileRow({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: {
          ...ScrollConfiguration.of(context).dragDevices,
          PointerDeviceKind.mouse,
        },
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(10, 5, 10, 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: children,
        ),
      ),
    );
  }
}

class _FurnitureTile extends StatelessWidget {
  const _FurnitureTile({
    required this.catalog,
    required this.hidden,
    this.onOpen,
    this.onToggle,
  });
  final RoomEditCatalog catalog;
  final bool hidden;
  final VoidCallback? onOpen;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 90,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              SizedBox.square(
                dimension: 90,
                child: OutlinedButton(
                  onPressed: onOpen,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(8),
                    side: const BorderSide(color: AppColors.surfaceMuted),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  child: Semantics(
                    label: '${catalog.label} 디자인 보기',
                    child: SizedBox.square(
                      dimension: 72,
                      child: _FurnitureImage(catalog.asset),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: -10,
                right: -10,
                child: IconButton(
                  tooltip: hidden
                      ? '${catalog.label} 추가'
                      : '${catalog.label} 빼기',
                  onPressed: onToggle,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(37, 37),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: hidden ? AppColors.roomAccent : AppColors.black,
                    ),
                    child: Icon(
                      hidden ? Icons.add : Icons.remove,
                      color: AppColors.white,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            catalog.label,
            textAlign: TextAlign.center,
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }
}

class _FurnitureImage extends StatelessWidget {
  const _FurnitureImage(this.asset);
  final String asset;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/room/raster/$asset',
    fit: BoxFit.contain,
    excludeFromSemantics: true,
  );
}

class _ComingSoonTile extends StatelessWidget {
  const _ComingSoonTile();

  @override
  Widget build(BuildContext context) => Container(
    width: 90,
    height: 90,
    decoration: BoxDecoration(
      color: AppColors.buttonSecondary,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(15),
    ),
    child: const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.add, color: AppColors.textHint, size: 18),
        Text('준비 중', style: TextStyle(color: AppColors.textHint)),
      ],
    ),
  );
}

class _DesignPanel extends StatelessWidget {
  const _DesignPanel({required this.catalog, required this.onBack});
  final RoomEditCatalog catalog;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final designs = catalog.node == 'stand'
        ? LockedRoomDesign.mirrors
        : const <LockedRoomDesign>[];
    return SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Row(
              children: [
                IconButton(
                  tooltip: '가구 목록으로',
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back_ios_new, size: 17),
                ),
                Text(catalog.label, style: AppTextStyles.head2),
                const Spacer(),
                const _CoinLabel('보유 코인 0', color: AppColors.textPrimary),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _TileRow(
            children: [
              _DesignTile(label: '기본 ${catalog.label}', asset: catalog.asset),
              for (final design in designs.where(
                (design) => design.coins != null,
              ))
                _DesignTile(
                  label: design.label,
                  asset: design.asset,
                  locked: true,
                  coins: design.coins,
                ),
            ],
          ),
          if (designs.isNotEmpty) ...[
            const SizedBox(height: 12),
            _TileRow(
              children: [
                for (final design in designs.where(
                  (design) => design.coins == null,
                ))
                  _DesignTile(
                    label: design.label,
                    asset: design.asset,
                    locked: true,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.buttonSecondary,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                child: Text(
                  '새 디자인은 코인 구매·이벤트로 얻을 수 있어요 (오픈 예정)',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DesignTile extends StatelessWidget {
  const _DesignTile({
    required this.label,
    required this.asset,
    this.locked = false,
    this.coins,
  });
  final String label;
  final String asset;
  final bool locked;
  final int? coins;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: !locked,
      label: locked ? '잠긴 디자인' : null,
      child: SizedBox(
        width: 90,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                SizedBox.square(
                  dimension: 90,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: locked
                            ? AppColors.white
                            : AppColors.uploadBackground,
                        border: Border.all(
                          color: locked
                              ? AppColors.border
                              : AppColors.roomAccent,
                        ),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: _FurnitureImage(asset),
                      ),
                    ),
                  ),
                ),
                if (locked) ...[
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: .20),
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),
                  const Positioned.fill(
                    child: Center(
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: AppColors.black,
                        child: Icon(
                          Icons.lock_outline,
                          color: AppColors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                ] else
                  const Positioned(
                    top: -3,
                    right: -3,
                    child: CircleAvatar(
                      radius: 9,
                      backgroundColor: AppColors.roomAccent,
                      child: Icon(
                        Icons.check,
                        color: AppColors.white,
                        size: 13,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              label,
              style: AppTextStyles.body1.copyWith(
                color: locked ? AppColors.textMuted : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 3),
            if (coins case final int price)
              _CoinLabel('$price코인')
            else
              Text(
                locked ? '이벤트 한정' : '적용 중',
                style: AppTextStyles.caption.copyWith(
                  color: locked ? AppColors.textMuted : AppColors.roomAccent,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CoinLabel extends StatelessWidget {
  const _CoinLabel(this.label, {this.color = AppColors.textMuted});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const CircleAvatar(
        radius: 7,
        backgroundColor: AppColors.disabled,
        child: Text(
          'C',
          style: TextStyle(fontSize: 9, color: AppColors.textMuted),
        ),
      ),
      const SizedBox(width: 4),
      Text(label, style: AppTextStyles.caption.copyWith(color: color)),
    ],
  );
}

class _RoomEditNotice extends StatelessWidget {
  const _RoomEditNotice(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.roomOffOverlay,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.info_outline, size: 16, color: AppColors.white),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                message,
                style: AppTextStyles.caption.copyWith(color: AppColors.white),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DiscardRoomEditDialog extends StatelessWidget {
  const _DiscardRoomEditDialog();

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: AppColors.white,
    insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 312),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 34, 24, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '방 편집을 그만둘까요?',
              textAlign: TextAlign.center,
              style: AppTextStyles.head2.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              '저장되지 않은 변경사항은 사라져요',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 24),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      backgroundColor: AppColors.buttonSecondary,
                      side: const BorderSide(color: AppColors.border),
                      minimumSize: const Size(0, 52),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    child: const Text('계속 편집'),
                  ),
                ),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    style: FilledButton.styleFrom(
                      foregroundColor: AppColors.black,
                      backgroundColor: AppColors.roomAccent,
                      minimumSize: const Size(0, 52),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    child: const Text('그만두기'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
