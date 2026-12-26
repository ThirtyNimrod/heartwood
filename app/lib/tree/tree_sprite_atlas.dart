import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// All 34 Blender 5.3 botanical sprite keys bundled in `assets/sprites/`.
const List<String> kHeartwoodSpriteKeys = <String>[
  'neem_pad_0', 'neem_pad_1', 'neem_pad_2', 'neem_pad_3', 'neem_pad_4',
  'banyan_pad_0', 'banyan_pad_1', 'banyan_pad_2', 'banyan_pad_3', 'banyan_pad_4',
  'bonsai_pad_0', 'bonsai_pad_1', 'bonsai_pad_2', 'bonsai_pad_3', 'bonsai_pad_4',
  'bamboo_fan_L', 'bamboo_fan_R', 'bamboo_fan_L_lush', 'bamboo_fan_R_lush',
  'bamboo_plume_top', 'bamboo_shoot',
  'seedling_sprout', 'moss_tuft_0', 'moss_tuft_1',
  'leaf_neem', 'leaf_banyan', 'leaf_bonsai', 'leaf_bamboo',
  'bloom_neem', 'bloom_banyan', 'bloom_bonsai', 'bloom_bamboo',
  'scar_callus', 'scar_callus_old',
];

/// Holds decoded GPU [ui.Image] textures for all 34 Blender 2.5D sprites plus
/// the compiled `shaders/botanical_lut.frag` [ui.FragmentProgram].
class HeartwoodSpriteAtlas {
  HeartwoodSpriteAtlas._(this.images, this.lutProgram);

  final Map<String, ui.Image> images;
  final ui.FragmentProgram? lutProgram;

  static Future<HeartwoodSpriteAtlas>? _cached;

  /// Loads and caches the sprite atlas and GLSL shader once per app process.
  static Future<HeartwoodSpriteAtlas> load({AssetBundle? bundle}) {
    if (bundle != null) {
      return _loadInternal(bundle);
    }
    return _cached ??= _loadInternal(rootBundle);
  }

  static Future<HeartwoodSpriteAtlas> _loadInternal(AssetBundle bundle) async {
    ui.FragmentProgram? program;
    try {
      program = await ui.FragmentProgram.fromAsset('shaders/botanical_lut.frag');
    } catch (_) {
      // Headless software test environments without shader compilation fall back cleanly.
      program = null;
    }

    final map = <String, ui.Image>{};
    await Future.wait(kHeartwoodSpriteKeys.map((key) async {
      try {
        final data = await bundle.load('assets/sprites/$key.webp');
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        final frame = await codec.getNextFrame();
        map[key] = frame.image;
      } catch (_) {
        // Skip individual missing assets rather than crashing the UI shell.
      }
    }));

    return HeartwoodSpriteAtlas._(map, program);
  }

  ui.Image? operator [](String key) => images[key];

  void dispose() {
    for (final img in images.values) {
      img.dispose();
    }
  }
}
