import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import 'map_camera_controls.dart';

/// The packaged Godot map and its Flutter fallback share a scene and touch targets.
class GodotCityView extends StatefulWidget {
  const GodotCityView({
    super.key,
    required this.scene,
    required this.progress,
    required this.fallback,
    this.onSelect,
    this.canRotate = true,
    this.preferFlat = false,
  });

  final String scene;
  final double? progress;
  final Widget fallback;
  final ValueChanged<String>? onSelect;
  final bool canRotate;
  final bool preferFlat;

  static bool get supported => !kIsWeb && Platform.isAndroid;

  @override
  State<GodotCityView> createState() => _GodotCityViewState();
}

class _GodotCityViewState extends State<GodotCityView> {
  static const _channelName = 'last_parcel/godot_map';

  MethodChannel? _channel;
  Timer? _startup;
  bool _ready = false;
  bool _failed = false;
  final _frameClock = Stopwatch()..start();
  int _lastFrame = -100;
  double? _lastProgress;

  @override
  void didUpdateWidget(GodotCityView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_ready || _failed || widget.preferFlat) return;
    final changedScene =
        oldWidget.preferFlat || oldWidget.scene != widget.scene;
    if (changedScene) unawaited(_send('scene', widget.scene));
    if (changedScene || oldWidget.progress != widget.progress) {
      _sendProgress(force: changedScene || widget.progress == null);
    }
  }

  Future<void> _send(String method, Object? value) async {
    try {
      await _channel?.invokeMethod<void>(method, value);
    } on PlatformException {
      _fallback();
    } on MissingPluginException {
      _fallback();
    }
  }

  void _sendProgress({bool force = false}) {
    final value = widget.progress;
    if (!_ready || _failed) return;
    final elapsed = _frameClock.elapsedMilliseconds;
    if (!force && (value == _lastProgress || elapsed - _lastFrame < 30)) return;
    _lastFrame = elapsed;
    _lastProgress = value;
    unawaited(_send('progress', value));
  }

  void _viewCreated(int id) {
    if (!mounted) return;
    _channel = MethodChannel('$_channelName/$id');
    _channel!.setMethodCallHandler((call) async {
      if (!mounted || _failed) return;
      switch (call.method) {
        case 'ready':
          _showScene();
        case 'failed':
          _fallback();
        case 'toggle':
          if (call.arguments case final String id) widget.onSelect?.call(id);
      }
    });
    _startup = Timer(const Duration(seconds: 18), _fallback);
    unawaited(_send('attach', null));
  }

  void _showScene() {
    if (_ready) return;
    _startup?.cancel();
    setState(() => _ready = true);
    if (!widget.preferFlat) {
      unawaited(_send('scene', widget.scene));
      _sendProgress(force: true);
    }
  }

  void _fallback() {
    if (!mounted || _failed) return;
    _startup?.cancel();
    setState(() => _failed = true);
  }

  @override
  void dispose() {
    _startup?.cancel();
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!GodotCityView.supported || _failed) return widget.fallback;
    final strings = context.localization;
    final show3d = _ready && !widget.preferFlat;
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          ignoring: !show3d,
          child: Semantics(
            label: strings.deliveryMap3d,
            child: AndroidView(
              viewType: _channelName,
              layoutDirection: Directionality.of(context),
              creationParams: widget.scene,
              creationParamsCodec: const StandardMessageCodec(),
              onPlatformViewCreated: _viewCreated,
              gestureRecognizers: {
                Factory<OneSequenceGestureRecognizer>(
                  EagerGestureRecognizer.new,
                ),
              },
            ),
          ),
        ),
        if (show3d)
          PositionedDirectional(
            end: 8.w,
            top: 8.h,
            child: MapCameraControls(
              canRotate: widget.canRotate,
              horizontal: !widget.canRotate,
              onCommand: (command) => unawaited(
                _send('camera', switch (command) {
                  MapCameraCommand.zoomIn => 'in',
                  MapCameraCommand.zoomOut => 'out',
                  MapCameraCommand.rotate => 'right',
                  MapCameraCommand.reset => 'reset',
                }),
              ),
            ),
          ),
        Offstage(offstage: show3d, child: widget.fallback),
      ],
    );
  }
}
