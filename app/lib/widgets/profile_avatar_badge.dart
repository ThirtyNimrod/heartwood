// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:heartwood/state/roots_models.dart';
import 'package:heartwood/theme/heartwood_theme.dart';

/// Maps a preset [ProfileAvatar] to its Material botanical/natural icon.
IconData profileAvatarIcon(ProfileAvatar avatar) => switch (avatar) {
      ProfileAvatar.sprout => Icons.spa_outlined,
      ProfileAvatar.leaf => Icons.eco_outlined,
      ProfileAvatar.tree => Icons.park_outlined,
      ProfileAvatar.flower => Icons.local_florist_outlined,
      ProfileAvatar.sun => Icons.wb_sunny_outlined,
      ProfileAvatar.moon => Icons.nightlight_round_outlined,
    };

/// Circular preset avatar badge used in Onboarding, Roots, and Settings.
class ProfileAvatarBadge extends StatelessWidget {
  const ProfileAvatarBadge({
    super.key,
    required this.avatar,
    this.size = 40,
    this.selected = false,
  });

  final ProfileAvatar avatar;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected
            ? HeartwoodColors.primary
            : HeartwoodColors.primary.withValues(alpha: 0.12),
        border: Border.all(
          color: selected
              ? HeartwoodColors.primary
              : HeartwoodColors.primary.withValues(alpha: 0.3),
          width: selected ? 2 : 1,
        ),
      ),
      child: Icon(
        profileAvatarIcon(avatar),
        size: size * 0.52,
        color: selected ? Colors.white : HeartwoodColors.primary,
      ),
    );
  }
}
