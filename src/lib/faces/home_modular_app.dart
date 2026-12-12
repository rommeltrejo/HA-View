import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/home_modular_controller.dart';
import '../widgets/app_back_gestures.dart';
import 'home_modular_shared.dart';

class HomeModularView extends StatefulWidget {
  const HomeModularView({
    super.key,
    required this.controller,
    required this.onCameraTileTap,
    this.onBack,
  });

  final HomeModularController controller;
  final void Function() onCameraTileTap;

  /// Back to the Apps Drawer. Null hides the back button.
  final VoidCallback? onBack;

  @override
  State<HomeModularView> createState() => _HomeModularViewState();
}

class _HomeModularViewState extends State<HomeModularView> {
  late Timer _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    _clockTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    _clockTimer.cancel();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.controller.snapshot;
    final size = MediaQuery.sizeOf(context);
    // Desktop follows the app theme: dark green gradient in dark
    // mode, pale gradient in light mode (home-modular.css).
    // Roadmap 6: the green ground is this face's accent ground
    // (like Weather's sky) — dark green in dark mode, pale green
    // in light mode, so it is never a mixed state; everything on
    // it (tiles, text, icons) follows the shared palette.
    final palette = AppPalette.ofContext(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final vmin = math.min(size.width, size.height);
    final pad = vmin * 0.04;
    final gap = vmin * 0.025;
    // Desktop grid: climate spans clock + camera on the left
    // (1.15fr vs 1fr), accessories as a full-width row below.
    // Narrow screens keep a stacked layout so tiles never clip.
    final wide = size.width > 560;
    final accessories = snapshot.accessories.isEmpty
        ? [
            GlassTile(
              enabled: false,
              child: Center(
                child: Text(
                  'No lights, fans or locks found',
                  style: TextStyle(color: palette.secondary, fontSize: 16),
                ),
              ),
            ),
          ]
        : snapshot.accessories
            .map(
                (accessory) => AccessoryTile(
                  accessory: accessory,
                  onTap: () => widget.controller.toggleAccessory(accessory),
                ),
              )
            .toList();
    final accessoriesRow = wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < accessories.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                Expanded(child: accessories[i]),
              ],
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < accessories.length; i++) ...[
                if (i > 0) SizedBox(height: gap),
                accessories[i],
              ],
            ],
          );
    final clockTile = GlassTile(
      child: Center(
        child: CustomPaint(
          painter: MiniDialPainter(now: _now, dark: dark),
          size: Size.infinite,
        ),
      ),
    );
    final top = wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 115,
                child: ThermostatTile(
                  climate: snapshot.climate,
                  controller: widget.controller,
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                flex: 100,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: clockTile),
                    SizedBox(height: gap),
                    Expanded(
                      child: CameraTile(
                        camera: snapshot.camera,
                        onTap: widget.onCameraTileTap,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ThermostatTile(
                climate: snapshot.climate,
                controller: widget.controller,
              ),
              SizedBox(height: gap),
              SizedBox(height: 180, child: clockTile),
              SizedBox(height: gap),
              CameraTile(
                camera: snapshot.camera,
                onTap: widget.onCameraTileTap,
              ),
            ],
          );
    final body = Container(
      // Fill the screen: without this the container shrinks to
      // the scroll view's content height and the HA dashboard
      // behind the shell shows through below the tiles
      // (reported on Windows, 2026-12-05).
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF123F38), Color(0xFF0B2925), Color(0xFF071A17)]
              : const [Color(0xFFEEF2F0), Color(0xFFDDE7E4), Color(0xFFD2DEDB)],
        ),
      ),
      child: SafeArea(
        child: widget.controller.everLoaded
            ? SingleChildScrollView(
                padding: EdgeInsets.all(pad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: wide ? size.height * 0.62 : null,
                      child: top,
                    ),
                    SizedBox(height: gap),
                    accessoriesRow,
                    if (snapshot.scenes.isNotEmpty) ...[
                      SizedBox(height: gap),
                      SceneRow(
                        scenes: snapshot.scenes,
                        controller: widget.controller,
                        wide: wide,
                        gap: gap,
                      ),
                    ],
                    if (snapshot.covers.isNotEmpty) ...[
                      SizedBox(height: gap),
                      CoverRow(
                        covers: snapshot.covers,
                        controller: widget.controller,
                        wide: wide,
                        gap: gap,
                      ),
                    ],
                  ],
                ),
              )
            : Center(
                child: Text(
                  'Loading…',
                  style: TextStyle(color: palette.secondary, fontSize: 18),
                ),
              ),
      ),
    );
    if (widget.onBack == null) return body;
    // Over the gradient tiles: the scrim form, top left.
    return Stack(
      children: [
        body,
        Positioned(
          top: 16,
          left: 16,
          child: AppBackButton(scrim: true, onBack: widget.onBack!),
        ),
      ],
    );
  }
}
