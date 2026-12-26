import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../../../app/theme/app_colors.dart';
import '../domain/room_data.dart';
import 'room_camera_config.dart';
import 'room_lighting_config.dart';
import 'room_scene_bridge.dart';
import 'room_web_view_stub.dart'
    if (dart.library.js_interop) 'room_web_view.dart';

/// The same fixed 3D scene is used for the member room and the editing preview.
class RoomModelView extends StatefulWidget {
  const RoomModelView({super.key, this.furniture, this.onFurniture});

  final List<RoomFurniture>? furniture;
  final ValueChanged<String>? onFurniture;

  @override
  State<RoomModelView> createState() => _RoomModelViewState();
}

class _RoomModelViewState extends State<RoomModelView> {
  bool _loaded = false;
  bool _failed = false;
  int _attempt = 0;
  Timer? _timeout;

  @override
  void initState() {
    super.initState();
    _startTimeout();
  }

  @override
  void dispose() {
    _timeout?.cancel();
    super.dispose();
  }

  void _startTimeout() {
    _timeout?.cancel();
    _timeout = Timer(const Duration(seconds: 30), () {
      if (mounted && !_loaded) setState(() => _failed = true);
    });
  }

  void _onStatus(String status) {
    if (!mounted) return;
    _timeout?.cancel();
    setState(() {
      _loaded = status == 'loaded';
      _failed = !_loaded;
    });
  }

  void _onFurniture(String code) {
    if (mounted && _loaded) widget.onFurniture?.call(code);
  }

  void _retry() {
    setState(() {
      _attempt++;
      _failed = false;
      _loaded = false;
    });
    _startTimeout();
  }

  @override
  Widget build(BuildContext context) {
    final furniture = widget.furniture;
    final bridge = furniture == null
        ? roomSceneBridge
        : roomSceneBridgeFor(furniture);
    return Stack(
      alignment: Alignment.center,
      children: [
        if (kIsWeb)
          RoomWebView(
            key: ValueKey(_attempt),
            bridge: bridge,
            interactive: _loaded && widget.onFurniture != null,
            onFurniture: _onFurniture,
            onStatus: _onStatus,
          )
        else
          ModelViewer(
            key: ValueKey(_attempt),
            src: 'assets/models/toggleme_room.glb',
            alt: '나의 3D 방',
            backgroundColor: AppColors.roomBackground,
            environmentImage: RoomLightingConfig.environment,
            exposure: RoomLightingConfig.exposure,
            shadowIntensity: RoomLightingConfig.shadowIntensity,
            shadowSoftness: RoomLightingConfig.shadowSoftness,
            loading: Loading.eager,
            cameraControls: false,
            disablePan: true,
            disableTap: true,
            autoRotate: false,
            disableZoom: true,
            cameraOrbit: RoomCameraConfig.orbit,
            fieldOfView: RoomCameraConfig.fieldOfView,
            minFieldOfView: RoomCameraConfig.fieldOfView,
            maxFieldOfView: RoomCameraConfig.fieldOfView,
            minCameraOrbit: RoomCameraConfig.orbit,
            maxCameraOrbit: RoomCameraConfig.orbit,
            interactionPrompt: InteractionPrompt.none,
            relatedCss: 'model-viewer { touch-action: none; }',
            javascriptChannels: {
              JavascriptChannel(
                'RoomFurniture',
                onMessageReceived: (message) => _onFurniture(message.message),
              ),
              JavascriptChannel(
                'RoomStatus',
                onMessageReceived: (message) => _onStatus(message.message),
              ),
            },
            relatedJs: bridge,
          ),
        if (!_loaded)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.roomBackground,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!_failed) const CircularProgressIndicator(),
                const SizedBox(height: 12),
                Text(_failed ? '3D 방을 불러오지 못했어요.' : '3D 방을 불러오는 중이에요.'),
                if (_failed)
                  TextButton(onPressed: _retry, child: const Text('다시 시도')),
              ],
            ),
          ),
      ],
    );
  }
}
