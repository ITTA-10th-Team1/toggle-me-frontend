import 'package:flutter/widgets.dart';

class RoomWebView extends StatelessWidget {
  const RoomWebView({
    super.key,
    required this.bridge,
    required this.onStatus,
    required this.onFurniture,
    this.onEdit,
    this.onEditReady,
    this.precipitation,
    this.interactive = true,
  });
  final String bridge;
  final ValueChanged<String> onStatus;
  final ValueChanged<String> onFurniture;
  final ValueChanged<String>? onEdit;
  final ValueChanged<ValueChanged<String>>? onEditReady;
  final String? precipitation;
  final bool interactive;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
