// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:heartwood/services/city_catalog.dart';
import 'package:heartwood/state/onboarding_state.dart';
import 'package:heartwood/state/roots_models.dart';
import 'package:heartwood/state/slip_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/theme/heartwood_theme.dart';
import 'package:heartwood/tree/heartwood_tree.dart';
import 'package:heartwood/widgets/profile_avatar_badge.dart';

/// Five-step onboarding flow (`Welcome`, `Your smoking`, `Your quit`,
/// `Choose your tree`, `City air`) matching `design/canvas/*.dc.html` and
/// `docs/heartwood-ui-spec.md` §3.5.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.controller,
    required this.onComplete,
    this.clock,
  });

  final HomeController controller;
  final VoidCallback onComplete;
  final DateTime Function()? clock;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0; // 0..4
  late OnboardingDraft _draft;
  late final TextEditingController _costController;
  late final TextEditingController _nameController;

  static const Map<TreeSpecies, String> _speciesDescriptions = {
    TreeSpecies.neem: 'A hardy, rounded canopy that thrives in city air.',
    TreeSpecies.bamboo: 'Fast and upright. Each stage adds a new stem.',
    TreeSpecies.banyan:
        'Wide limbs that drop roots to the ground. Built for the long haul.',
    TreeSpecies.bonsai: 'An olive in miniature. Every change is easy to see.',
  };

  @override
  void initState() {
    super.initState();
    final snap = widget.controller.snapshot;
    final settings = widget.controller.settings;
    _draft = OnboardingDraft(
      mainProduct: snap.defaultSlipKind,
      quitDate: snap.quitAt ?? DateTime(2026, 10, 24),
      age: snap.ageAtQuit,
      species: snap.species,
      displayName: settings.displayName,
      avatar: settings.avatar,
      cityAirEnabled: false, // UI spec §3.5: off by default in onboarding
      cityName: settings.cityName,
      fetchAirOnline: settings.fetchAirOnline,
    );
    _costController = TextEditingController(text: _draft.dailyCostText);
    _nameController = TextEditingController(text: _draft.displayName);
  }

  @override
  void dispose() {
    _costController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _back() {
    if (_step > 0) {
      setState(() => _step -= 1);
    }
  }

  void _next() {
    if (_step < 4) {
      setState(() => _step += 1);
    } else {
      final now = (widget.clock ?? DateTime.now)();
      widget.controller.applyOnboarding(_draft, now: now);
      widget.onComplete();
    }
  }

  Future<void> _pickQuitDate() async {
    final now = (widget.clock ?? DateTime.now)();
    final picked = await showDatePicker(
      context: context,
      initialDate: _draft.quitDate.isAfter(now) ? now : _draft.quitDate,
      firstDate: DateTime(1970, 1, 1),
      lastDate: now,
    );
    if (picked != null) {
      setState(() => _draft = _draft.copyWith(quitDate: picked));
    }
  }

  Future<void> _pickQuitTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _draft.quitHour, minute: _draft.quitMinute),
    );
    if (picked != null) {
      setState(() {
        _draft = _draft.copyWith(
          quitHour: picked.hour,
          quitMinute: picked.minute,
        );
      });
    }
  }

  Future<void> _pickCity() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: HeartwoodColors.sheetWarmBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Your city',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: HeartwoodColors.breathingText,
                  ),
                ),
                const SizedBox(height: 10),
                for (final city in kBuiltInCities)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      city.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E2A22),
                      ),
                    ),
                    trailing: _draft.cityName == city.name
                        ? const Icon(
                            Icons.check,
                            color: HeartwoodColors.primary,
                          )
                        : null,
                    onTap: () {
                      setState(() {
                        _draft = _draft.copyWith(cityName: city.name);
                      });
                      Navigator.of(ctx).pop();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctaLabel = switch (_step) {
      0 => "Let's begin",
      3 =>
        'Continue with ${speciesDisplayName(_draft.species).toLowerCase()}',
      4 => 'Plant my tree',
      _ => 'Continue',
    };

    return Scaffold(
      backgroundColor: HeartwoodColors.skyDay,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                22,
                _step == 0 ? 22 : 12,
                22,
                8,
              ),
              child: _ProgressHeader(
                stepIndex: _step,
                onBack: _step > 0 ? _back : null,
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                child: switch (_step) {
                  0 => _buildWelcomeStep(),
                  1 => _buildHistoryStep(),
                  2 => _buildQuitStep(),
                  3 => _buildSpeciesStep(),
                  _ => _buildAirStep(),
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _next,
                  style: FilledButton.styleFrom(
                    backgroundColor: HeartwoodColors.primary,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(ctaLabel),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomeStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: const SizedBox(
            height: 170,
            child: HeartwoodTreePreview(
              state: TreeRenderState(
                days: 40,
                species: TreeSpecies.neem,
                seed: 7,
              ),
              cropToTreeBounds: true,
              showSky: true,
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Heartwood',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingText,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'A tree that grows with every smoke-free day.',
          style: TextStyle(
            fontSize: 16,
            height: 1.5,
            color: HeartwoodColors.breathingBody,
          ),
        ),
        const SizedBox(height: 18),
        const _BulletRow(
          icon: Icons.check_circle_outline_rounded,
          text: 'Tap your tree each smoke-free day. It glows and grows.',
        ),
        const SizedBox(height: 12),
        const _BulletRow(
          icon: Icons.air_rounded,
          text:
              'When a craving hits, press and hold to breathe through it. Every craving you beat becomes a blossom.',
        ),
        const SizedBox(height: 12),
        const _BulletRow(
          icon: Icons.water_drop_outlined,
          text:
              'If you slip, log it honestly. Your tree keeps everything it has grown.',
        ),
        const SizedBox(height: 16),
        const Text(
          'Everything stays on this phone. No account, no ads, no tracking.',
          style: TextStyle(
            fontSize: 13,
            height: 1.5,
            color: HeartwoodColors.hintSubDay,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F7F1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Text(
            'Heartwood is a self-help tool, not medical advice. Recovery figures are research-based estimates for most people, not a test of your body. For help quitting, talk to a doctor or a quitline.',
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: HeartwoodColors.hintSubDay,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Your smoking',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingText,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'This shapes how your recovery is estimated. It stays on this phone, and you can change it later.',
          style: TextStyle(
            fontSize: 15,
            height: 1.5,
            color: HeartwoodColors.hintSubDay,
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'What did you mostly smoke?',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingBody,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final kind in SlipKind.values)
              _ChoicePill(
                label: OnboardingDraft.productChipLabel(kind),
                selected: _draft.mainProduct == kind,
                onTap: () => setState(
                  () => _draft = _draft.copyWith(mainProduct: kind),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        const Text(
          'How much, usually?',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingBody,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _StepperPill(
              value: _draft.amount,
              decreaseLabel: 'Less',
              increaseLabel: 'More',
              onDecrease: () => setState(
                () => _draft = _draft.copyWith(amount: _draft.amount - 1),
              ),
              onIncrease: () => setState(
                () => _draft = _draft.copyWith(amount: _draft.amount + 1),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _draft.unitNoun,
                style: const TextStyle(
                  fontSize: 14,
                  color: HeartwoodColors.breathingBody,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _ChoicePill(
                label: 'A day',
                selected: _draft.period == SmokingPeriod.day,
                expanded: true,
                onTap: () => setState(
                  () => _draft = _draft.copyWith(period: SmokingPeriod.day),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ChoicePill(
                label: 'A week',
                selected: _draft.period == SmokingPeriod.week,
                expanded: true,
                onTap: () => setState(
                  () => _draft = _draft.copyWith(period: SmokingPeriod.week),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const Text(
          'For how many years?',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingBody,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _StepperPill(
              value: _draft.yearsSmoked,
              decreaseLabel: 'Fewer years',
              increaseLabel: 'More years',
              onDecrease: () => setState(
                () => _draft = _draft.copyWith(
                  yearsSmoked: _draft.yearsSmoked - 1,
                ),
              ),
              onIncrease: () => setState(
                () => _draft = _draft.copyWith(
                  yearsSmoked: _draft.yearsSmoked + 1,
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'years',
              style: TextStyle(
                fontSize: 14,
                color: HeartwoodColors.breathingBody,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const Text(
          'What it cost you a day (optional)',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingBody,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _costController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (v) => _draft = _draft.copyWith(dailyCostText: v),
          decoration: InputDecoration(
            hintText: 'Amount in your currency',
            hintStyle: const TextStyle(color: Color(0xFF7B857D)),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: HeartwoodColors.chipBorder,
                width: 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: HeartwoodColors.primary,
                width: 1.8,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Only used for the "money kept" counter in your roots.',
          style: TextStyle(
            fontSize: 12,
            color: HeartwoodColors.hintSubDay,
          ),
        ),
      ],
    );
  }

  Widget _buildQuitStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Your quit',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingText,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'When did you smoke your last one? If you quit a while ago, put the real date. Your tree will grow into it.',
          style: TextStyle(
            fontSize: 15,
            height: 1.5,
            color: HeartwoodColors.hintSubDay,
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _PickerTile(
                label: 'Date',
                value: _draft.quitDateLabel,
                onTap: _pickQuitDate,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _PickerTile(
                label: 'Time (rough is fine)',
                value: _draft.quitTimeLabel,
                onTap: _pickQuitTime,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F7F1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Text(
            "Days you don't log count as smoke-free. If there's a long gap, Heartwood will gently check with you.",
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: Color(0xFF3D4A40),
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Your age',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingBody,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _StepperPill(
              value: _draft.age,
              decreaseLabel: 'Younger',
              increaseLabel: 'Older',
              onDecrease: () => setState(
                () => _draft = _draft.copyWith(age: _draft.age - 1),
              ),
              onIncrease: () => setState(
                () => _draft = _draft.copyWith(age: _draft.age + 1),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'years old',
              style: TextStyle(
                fontSize: 14,
                color: HeartwoodColors.breathingBody,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Used for the "quitting at your age" estimate.',
          style: TextStyle(
            fontSize: 12,
            color: HeartwoodColors.hintSubDay,
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Nickname (optional)',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingBody,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _nameController,
          maxLength: 28,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            hintText: 'What should we call you?',
            counterText: '',
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
          onChanged: (value) =>
              setState(() => _draft = _draft.copyWith(displayName: value)),
        ),
        const SizedBox(height: 14),
        const Text(
          'Choose an avatar (optional)',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingBody,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final avatar in ProfileAvatar.values)
              Semantics(
                button: true,
                selected: _draft.avatar == avatar,
                label: '${avatar.label} avatar',
                child: GestureDetector(
                  onTap: () => setState(
                    () => _draft = _draft.copyWith(avatar: avatar),
                  ),
                  child: ProfileAvatarBadge(
                    avatar: avatar,
                    size: 44,
                    selected: _draft.avatar == avatar,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.medication_outlined,
                color: HeartwoodColors.primary,
                size: 22,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: Color(0xFF3D4A40),
                    ),
                    children: [
                      TextSpan(
                        text: 'Using nicotine gum or patches? ',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: HeartwoodColors.breathingText,
                        ),
                      ),
                      TextSpan(
                        text:
                            "That's not a slip. When gum gets you through a craving, log it from the breathing screen and your tree blossoms.",
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSpeciesStep() {
    const order = [
      TreeSpecies.neem,
      TreeSpecies.bamboo,
      TreeSpecies.banyan,
      TreeSpecies.bonsai,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Choose your tree',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingText,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'It grows with every smoke-free day. Each one is shaped by your own history, so no two look the same. You can change species later without losing anything.',
          style: TextStyle(
            fontSize: 15,
            height: 1.5,
            color: HeartwoodColors.hintSubDay,
          ),
        ),
        const SizedBox(height: 18),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: order.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 232,
          ),
          itemBuilder: (context, index) {
            final sp = order[index];
            final selected = _draft.species == sp;

            return Semantics(
              button: true,
              selected: selected,
              child: InkWell(
                onTap: () => setState(
                  () => _draft = _draft.copyWith(species: sp),
                ),
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : const Color(0xFFF5F7F1),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: selected
                          ? HeartwoodColors.primary
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 108,
                        width: double.infinity,
                        child: HeartwoodTreePreview(
                          state: TreeRenderState(
                            days: 365,
                            species: sp,
                            seed: 7,
                            blossoms: 3,
                          ),
                          cropToTreeBounds: true,
                          showSky: false,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        speciesDisplayName(sp),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: HeartwoodColors.breathingText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _speciesDescriptions[sp]!,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: HeartwoodColors.hintSubDay,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildAirStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'City air ',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: HeartwoodColors.breathingText,
                ),
              ),
              TextSpan(
                text: '(optional)',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: HeartwoodColors.hintSubDay,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Polluted air can tighten your chest or bring on a cough while your lungs heal. Heartwood can show it as haze over your tree, so a bad-air day never feels like a setback.',
          style: TextStyle(
            fontSize: 15,
            height: 1.5,
            color: HeartwoodColors.hintSubDay,
          ),
        ),
        const SizedBox(height: 18),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(
              () => _draft = _draft.copyWith(
                cityAirEnabled: !_draft.cityAirEnabled,
              ),
            ),
            child: Container(
              constraints: const BoxConstraints(minHeight: 60),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Show city air',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: HeartwoodColors.breathingText,
                      ),
                    ),
                  ),
                  Switch(
                    value: _draft.cityAirEnabled,
                    onChanged: (v) => setState(
                      () => _draft = _draft.copyWith(cityAirEnabled: v),
                    ),
                    activeThumbColor: Colors.white,
                    activeTrackColor: HeartwoodColors.primary,
                    inactiveThumbColor: Colors.white,
                    inactiveTrackColor: HeartwoodColors.settingsSwitchOff,
                    trackOutlineColor:
                        WidgetStateProperty.all(Colors.transparent),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (!_draft.cityAirEnabled)
          const Text(
            'Off for now. Your tree works exactly the same without it, and you can turn it on later in Settings.',
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: HeartwoodColors.hintSubDay,
            ),
          )
        else ...[
          _PickerTile(
            label: 'Your city',
            value: _draft.cityName,
            onTap: _pickCity,
          ),
          const SizedBox(height: 6),
          const Text(
            'Pick from the built-in list. No location permission is needed.',
            style: TextStyle(
              fontSize: 12,
              color: HeartwoodColors.hintSubDay,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'How should it get the air quality?',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: HeartwoodColors.breathingBody,
            ),
          ),
          const SizedBox(height: 8),
          _AirSourceCard(
            title: 'Fetch estimates when online',
            description:
                'Updates by itself whenever Wi-Fi or mobile data is on.',
            selected: _draft.fetchAirOnline,
            onTap: () => setState(
              () => _draft = _draft.copyWith(fetchAirOnline: true),
            ),
          ),
          const SizedBox(height: 8),
          _AirSourceCard(
            title: "I'll enter it myself",
            description:
                'Type in a reading from any air-quality app or website.',
            selected: !_draft.fetchAirOnline,
            onTap: () => setState(
              () => _draft = _draft.copyWith(fetchAirOnline: false),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            "When fetching, only your city's map position is sent to Open-Meteo, never your own location. Values are model estimates from Copernicus CAMS.",
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: HeartwoodColors.hintSubDay,
            ),
          ),
        ],
      ],
    );
  }
}

class _ProgressHeader extends StatelessWidget {
  const _ProgressHeader({
    required this.stepIndex,
    this.onBack,
  });

  final int stepIndex;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (onBack != null)
          Semantics(
            button: true,
            label: 'Back',
            child: IconButton(
              onPressed: onBack,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              padding: EdgeInsets.zero,
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: HeartwoodColors.primary,
                size: 20,
              ),
            ),
          ),
        Expanded(
          child: Semantics(
            label: 'Step ${stepIndex + 1} of 5',
            child: Row(
              children: [
                for (var i = 0; i < 5; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: i <= stepIndex
                            ? HeartwoodColors.primary
                            : const Color(0xFFC8D3C2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BulletRow extends StatelessWidget {
  const _BulletRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: HeartwoodColors.primary, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: HeartwoodColors.breathingBody,
            ),
          ),
        ),
      ],
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.expanded = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? HeartwoodColors.primary : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(
            color:
                selected ? HeartwoodColors.primary : HeartwoodColors.chipBorder,
            width: 1.5,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                widthFactor: expanded ? null : 1.0,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : HeartwoodColors.primary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepperPill extends StatelessWidget {
  const _StepperPill({
    required this.value,
    required this.decreaseLabel,
    required this.increaseLabel,
    required this.onDecrease,
    required this.onIncrease,
  });

  final int value;
  final String decreaseLabel;
  final String increaseLabel;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            label: decreaseLabel,
            child: InkWell(
              onTap: onDecrease,
              customBorder: const CircleBorder(),
              child: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: HeartwoodColors.settingsBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Text(
                  '−',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: HeartwoodColors.primary,
                  ),
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48),
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: HeartwoodColors.breathingText,
              ),
            ),
          ),
          Semantics(
            button: true,
            label: increaseLabel,
            child: InkWell(
              onTap: onIncrease,
              customBorder: const CircleBorder(),
              child: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: HeartwoodColors.settingsBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Text(
                  '+',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: HeartwoodColors.primary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingBody,
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(
              color: HeartwoodColors.chipBorder,
              width: 1.5,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF1E2A22),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AirSourceCard extends StatelessWidget {
  const _AirSourceCard({
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? Colors.white : const Color(0xFFF5F7F1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? HeartwoodColors.primary : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: HeartwoodColors.breathingText,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: HeartwoodColors.hintSubDay,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
