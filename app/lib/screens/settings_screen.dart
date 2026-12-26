import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:heartwood/screens/engine_lab_screen.dart';
import 'package:heartwood/screens/onboarding_screen.dart';
import 'package:heartwood/services/backup_service.dart';
import 'package:heartwood/services/city_catalog.dart';
import 'package:heartwood/state/roots_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/theme/heartwood_theme.dart';
import 'package:heartwood/widgets/profile_avatar_badge.dart';
import 'package:share_plus/share_plus.dart';

/// Settings screen (`design/canvas/Settings.dc.html`,
/// `docs/heartwood-ui-spec.md` §3.6).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
  });

  final HomeController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _versionTaps = 0;
  bool _hintsRestored = false;

  Future<void> _editProfile() async {
    final s = widget.controller.settings;
    final nameController = TextEditingController(text: s.displayName);
    var selectedAvatar = s.avatar;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HeartwoodColors.sheetWarmBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                22,
                16,
                22,
                24 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Your profile',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: HeartwoodColors.rootsHeading,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameController,
                    maxLength: 28,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Nickname (optional)',
                      hintText: 'What should we call you?',
                      counterText: '',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final avatar in ProfileAvatar.values)
                        GestureDetector(
                          onTap: () =>
                              setSheetState(() => selectedAvatar = avatar),
                          child: ProfileAvatarBadge(
                            avatar: avatar,
                            size: 44,
                            selected: selectedAvatar == avatar,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () {
                      widget.controller.setProfileIdentity(
                        displayName: nameController.text,
                        avatar: selectedAvatar,
                      );
                      Navigator.of(ctx).pop();
                    },
                    child: const Text('Save'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    nameController.dispose();
  }

  Future<void> _exportBackupFlow() async {
    final passCtrl = TextEditingController();
    final passphrase = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Export encrypted backup'),
        content: TextField(
          controller: passCtrl,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Backup passphrase',
            hintText: 'Choose a passphrase to lock this file',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(passCtrl.text),
            child: const Text('Encrypt & save'),
          ),
        ],
      ),
    );
    passCtrl.dispose();
    if (passphrase == null || passphrase.isEmpty || !mounted) return;

    final bytes = await widget.controller.exportEncryptedBackup(passphrase);
    final file = await saveBackupFile(bytes);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Encrypted backup saved'),
        content: Text(
          'Saved ${bytes.length} bytes (AES-256-GCM) to:\n${file.path}',
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Share.shareXFiles(
                [XFile(file.path)],
                subject: 'Heartwood encrypted backup',
              );
            },
            child: const Text('Share / Save to Files'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _restoreBackupFlow() async {
    final files = await listBackupFiles();
    if (!mounted) return;
    if (files.isEmpty) {
      _showInfoDialog(
        'No backups found',
        'Export an encrypted backup first. Saved .heartwood files appear here.',
      );
      return;
    }

    File selected = files.first;
    final passCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Restore from a backup'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<File>(
                initialValue: selected,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Backup file'),
                items: [
                  for (final f in files)
                    DropdownMenuItem(
                      value: f,
                      child: Text(
                        f.uri.pathSegments.last,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setDlgState(() => selected = v);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Backup passphrase',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Restore'),
            ),
          ],
        ),
      ),
    );
    final passphrase = passCtrl.text;
    passCtrl.dispose();
    if (confirmed != true || passphrase.isEmpty || !mounted) return;

    try {
      final bytes = await selected.readAsBytes();
      await widget.controller.restoreEncryptedBackup(bytes, passphrase);
      if (!mounted) return;
      _showInfoDialog(
        'Backup restored',
        'Your tree and recovery log were replayed from ${selected.uri.pathSegments.last}.',
      );
    } on BackupDecryptionException catch (e) {
      if (!mounted) return;
      _showInfoDialog('Could not restore', e.message);
    }
  }

  Future<void> _pickSpecies() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: HeartwoodColors.sheetWarmBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final current = widget.controller.snapshot.species;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Choose your tree',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: HeartwoodColors.breathingText,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  "You can change species any time. Nothing you've grown is lost.",
                  style: TextStyle(
                    fontSize: 14,
                    color: HeartwoodColors.hintSubDay,
                  ),
                ),
                const SizedBox(height: 14),
                for (final sp in TreeSpecies.values)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      speciesDisplayName(sp),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E2A22),
                      ),
                    ),
                    trailing: current == sp
                        ? const Icon(
                            Icons.check,
                            color: HeartwoodColors.primary,
                          )
                        : null,
                    onTap: () {
                      widget.controller.setSpecies(sp);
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

  Future<void> _pickCity() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: HeartwoodColors.sheetWarmBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final current = widget.controller.settings.cityName;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'City',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: HeartwoodColors.breathingText,
                  ),
                ),
                const SizedBox(height: 10),
                for (final c in kBuiltInCities)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      c.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E2A22),
                      ),
                    ),
                    trailing: current == c.name
                        ? const Icon(
                            Icons.check,
                            color: HeartwoodColors.primary,
                          )
                        : null,
                    onTap: () {
                      widget.controller.setCity(c.name, pm25: c.seasonalPm25);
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

  Future<void> _editAirReading() async {
    final textController = TextEditingController(
      text: '${widget.controller.settings.cityPm25}',
    );
    const presets = [
      (label: 'Good (10)', pm25: 10),
      (label: 'Light (40)', pm25: 40),
      (label: 'Moderate (90)', pm25: 90),
      (label: 'Heavy (180)', pm25: 180),
      (label: 'Severe (300)', pm25: 300),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HeartwoodColors.sheetWarmBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final inset = MediaQuery.viewInsetsOf(ctx).bottom;
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(22, 18, 22, 24 + inset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'City air reading',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: HeartwoodColors.breathingText,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Pick a preset, type an outdoor PM2.5 value (µg/m³), or fetch a live estimate from Open-Meteo.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: HeartwoodColors.hintSubDay,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in presets)
                      ActionChip(
                        label: Text(p.label),
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: HeartwoodColors.chipBorder),
                        onPressed: () {
                          widget.controller.setManualPm25(p.pm25.toDouble());
                          Navigator.of(ctx).pop();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: textController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'PM2.5 (µg/m³)',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: () {
                          final v = double.tryParse(textController.text.trim());
                          if (v != null) {
                            widget.controller.setManualPm25(v);
                          }
                          Navigator.of(ctx).pop();
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: HeartwoodColors.primary,
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('Save'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () async {
                      if (!widget.controller.settings.fetchAirOnline) {
                        widget.controller.toggleFetchAirOnline();
                      }
                      Navigator.of(ctx).pop();
                      final ok =
                          await widget.controller.refreshCityAir(force: true);
                      if (!ok && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              "Couldn't reach Open-Meteo, kept your last reading",
                            ),
                          ),
                        );
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: HeartwoodColors.primary,
                      side: const BorderSide(color: HeartwoodColors.primary),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('Fetch live estimate'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    textController.dispose();
  }

  Future<void> _pickReminderTime() async {
    final s = widget.controller.settings;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute),
    );
    if (picked != null) {
      widget.controller.setReminderTime(picked.hour, picked.minute);
    }
  }

  void _showInfoDialog(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: HeartwoodColors.dialogWarmBg,
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingText,
          ),
        ),
        content: Text(
          body,
          style: const TextStyle(
            fontSize: 14,
            height: 1.5,
            color: HeartwoodColors.breathingBody,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _handleVersionTap() {
    setState(() {
      _versionTaps += 1;
    });
    if (_versionTaps >= 7) {
      widget.controller.unlockEngineLab();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final snap = widget.controller.snapshot;
        final s = widget.controller.settings;
        final lab = s.engineLabUnlocked || _versionTaps >= 7;
        final remaining = 7 - _versionTaps;
        final labNote = lab
            ? 'Engine lab is on. It never changes your saved history.'
            : (_versionTaps >= 3 ? '$remaining more taps' : '');

        return Scaffold(
          backgroundColor: HeartwoodColors.settingsBg,
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Semantics(
                        button: true,
                        label: 'Back to your roots',
                        child: IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: HeartwoodColors.primary,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'Settings',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: HeartwoodColors.breathingText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Your tree
                  const _SectionLabel('YOUR TREE'),
                  _SettingsCard(
                    children: [
                      _NavRow(
                        title: 'Profile',
                        subtitle: 'Optional local nickname and avatar',
                        trailingText: s.displayName.trim().isEmpty
                            ? s.avatar.label
                            : s.displayName.trim(),
                        onTap: _editProfile,
                      ),
                      _NavRow(
                        title: 'Species',
                        subtitle:
                            "Change any time. Nothing you've grown is lost.",
                        trailingText: speciesDisplayName(snap.species),
                        onTap: _pickSpecies,
                      ),
                      _NavRow(
                        title: 'Your quit details',
                        subtitle: 'Quit date, smoking history and age',
                        showDivider: false,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (ctx) => OnboardingScreen(
                              controller: widget.controller,
                              onComplete: () => Navigator.of(ctx).pop(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // Evening reminder
                  const _SectionLabel('EVENING REMINDER'),
                  _SettingsCard(
                    children: [
                      _SwitchRow(
                        title: 'Remind me to check in',
                        value: s.reminderEnabled,
                        onChanged: (_) => widget.controller.toggleReminder(),
                      ),
                      InkWell(
                        onTap: _pickReminderTime,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 60),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Time',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1E2A22),
                                  ),
                                ),
                              ),
                              Container(
                                constraints: const BoxConstraints(minHeight: 44),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: HeartwoodColors.chipBorder,
                                    width: 1.5,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  s.reminderTimeLabel,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1E2A22),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const _SectionCaption(
                    'One quiet notification a day. You can log a smoke-free day straight from it.',
                  ),
                  const SizedBox(height: 22),

                  // City air
                  const _SectionLabel('CITY AIR'),
                  _SettingsCard(
                    children: [
                      _SwitchRow(
                        title: 'Show city air as haze',
                        value: s.cityAirEnabled,
                        onChanged: (_) => widget.controller.toggleCityAir(),
                      ),
                      _NavRow(
                        title: 'City',
                        trailingText: s.cityName,
                        onTap: _pickCity,
                      ),
                      _SwitchRow(
                        title: 'Fetch estimates when online',
                        subtitle: 'Off: you enter readings yourself',
                        value: s.fetchAirOnline,
                        showDivider: s.cityAirEnabled,
                        onChanged: (_) =>
                            widget.controller.toggleFetchAirOnline(),
                      ),
                      if (s.cityAirEnabled) ...[
                        _NavRow(
                          title: 'Current reading',
                          subtitle: s.isFetchingAir
                              ? 'Fetching Open-Meteo CAMS…'
                              : 'Source: ${s.airSource} · tap to edit or refresh',
                          trailingText: '${s.cityPm25} µg/m³',
                          onTap: _editAirReading,
                        ),
                        _SwitchRow(
                          title: 'Air purifier indoors',
                          subtitle: 'Reduces effective exposure by 50%',
                          value: s.airPurifier,
                          onChanged: (_) =>
                              widget.controller.toggleAirPurifier(),
                        ),
                        _SwitchRow(
                          title: 'N95 mask outdoors',
                          subtitle: 'Reduces effective exposure by 20%',
                          value: s.n95Mask,
                          showDivider: false,
                          onChanged: (_) => widget.controller.toggleN95Mask(),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  const _SectionCaption(
                    "Only the city's map position is sent to Open-Meteo, never your own location. This is the only thing Heartwood ever sends.",
                  ),
                  const SizedBox(height: 22),

                  // Hints
                  const _SectionLabel('HINTS'),
                  _SettingsCard(
                    children: [
                      _NavRow(
                        title: 'Show gesture hints again',
                        subtitle: _hintsRestored
                            ? 'Done. They will show on your tree until each gesture is used.'
                            : 'Brings back the tips on the home screen',
                        showChevron: false,
                        showDivider: false,
                        onTap: () {
                          widget.controller.resetHints();
                          setState(() => _hintsRestored = true);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // Your data
                  const _SectionLabel('YOUR DATA'),
                  _SettingsCard(
                    children: [
                      _NavRow(
                        leading: const Icon(
                          Icons.download_outlined,
                          color: HeartwoodColors.primary,
                          size: 20,
                        ),
                        title: 'Export encrypted backup',
                        showChevron: false,
                        onTap: _exportBackupFlow,
                      ),
                      _NavRow(
                        leading: const Icon(
                          Icons.upload_outlined,
                          color: HeartwoodColors.primary,
                          size: 20,
                        ),
                        title: 'Restore from a backup',
                        showChevron: false,
                        showDivider: false,
                        onTap: _restoreBackupFlow,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const _SectionCaption(
                    'Everything lives on this phone, encrypted. A backup is one file, locked with a passphrase you choose, that you can keep anywhere.',
                  ),
                  const SizedBox(height: 22),

                  // About
                  const _SectionLabel('ABOUT'),
                  _SettingsCard(
                    children: [
                      _NavRow(
                        title: 'How Heartwood works',
                        subtitle: 'The recovery model and every study behind it',
                        onTap: () => _showInfoDialog(
                          'How Heartwood works',
                          'Heartwood uses a deterministic recovery model anchored to published smoking-cessation studies. Unlogged days count as smoke-free, and slips never erase what you grew.',
                        ),
                      ),
                      _NavRow(
                        title: 'Disclaimer',
                        onTap: () => _showInfoDialog(
                          'Disclaimer',
                          "Heartwood shows research-based estimates for most people. It isn't a medical test or a substitute for a doctor.",
                        ),
                      ),
                      _NavRow(
                        title: 'Version',
                        trailingText: '0.1.0',
                        showChevron: false,
                        showDivider: lab,
                        onTap: _handleVersionTap,
                      ),
                      if (lab)
                        Container(
                          color: HeartwoodColors.settingsLabRowBg,
                          child: _NavRow(
                            leading: const Icon(
                              Icons.science_outlined,
                              color: HeartwoodColors.slipScar,
                              size: 20,
                            ),
                            title: 'Engine lab',
                            subtitle:
                                'Tune modelled values and replay your history',
                            showDivider: false,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => EngineLabScreen(
                                  controller: widget.controller,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (labNote.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _SectionCaption(labNote),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
          color: HeartwoodColors.settingsSection,
        ),
      ),
    );
  }
}

class _SectionCaption extends StatelessWidget {
  const _SectionCaption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          height: 1.5,
          color: HeartwoodColors.hintSubDay,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.title,
    this.subtitle,
    this.trailingText,
    this.leading,
    this.showChevron = true,
    this.showDivider = true,
    required this.onTap,
  });

  final String title;
  final String? subtitle;
  final String? trailingText;
  final Widget? leading;
  final bool showChevron;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          border: showDivider
              ? const Border(
                  bottom: BorderSide(color: HeartwoodColors.settingsDivider),
                )
              : null,
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1E2A22),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: HeartwoodColors.hintSubDay,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailingText != null) ...[
              const SizedBox(width: 8),
              Text(
                trailingText!,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: HeartwoodColors.primary,
                ),
              ),
            ],
            if (showChevron) ...[
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: HeartwoodColors.settingsChevron,
                size: 20,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    this.subtitle,
    required this.value,
    this.showDivider = true,
    required this.onChanged,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final bool showDivider;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          border: showDivider
              ? const Border(
                  bottom: BorderSide(color: HeartwoodColors.settingsDivider),
                )
              : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1E2A22),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: HeartwoodColors.hintSubDay,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: Colors.white,
              activeTrackColor: HeartwoodColors.primary,
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: HeartwoodColors.settingsSwitchOff,
              trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
            ),
          ],
        ),
      ),
    );
  }
}
