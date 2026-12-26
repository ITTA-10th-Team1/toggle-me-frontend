import '../domain/room_data.dart';

class RoomEditCatalog {
  const RoomEditCatalog(this.label, this.asset, this.node);

  final String label;
  final String asset;
  final String node;

  static const byCode = {
    'mirror': RoomEditCatalog('거울', 'img_room_edit_mirror.webp', 'stand'),
    'fridge': RoomEditCatalog('냉장고', 'img_room_edit_fridge.webp', 'body'),
    'desk': RoomEditCatalog('책상', 'img_room_edit_desk.webp', 'desk'),
  };

  static RoomEditCatalog? forFurniture(RoomFurniture furniture) {
    final catalog = byCode[furniture.code];
    return catalog?.node == furniture.scene['objectNodeName'] ? catalog : null;
  }
}

class LockedRoomDesign {
  const LockedRoomDesign(this.label, this.asset, [this.coins]);

  final String label;
  final String asset;
  final int? coins;

  static const mirrors = [
    LockedRoomDesign('빈티지 거울', 'img_room_edit_mirror_vintage.webp', 120),
    LockedRoomDesign('할로윈 거울', 'img_room_edit_mirror_halloween.webp', 350),
    LockedRoomDesign('크리스마스\n거울', 'img_room_edit_mirror_christmas.webp'),
    LockedRoomDesign('여름 바닷가\n거울', 'img_room_edit_mirror_summer.webp'),
    LockedRoomDesign('발렌타인\n거울', 'img_room_edit_mirror_valentine.webp'),
  ];
}
