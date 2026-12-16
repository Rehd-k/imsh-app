import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:imsh/app_router.gr.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../../core/responsive.dart';
import '../../core/storage/token_storage.dart';
import '../../core/theme/app_design_tokens.dart';
import '../../core/theme/context_extensions.dart';
import '../../core/theme/imsh_accent_colors.dart';
import '../../helper/date_formatter.dart';
import '../../models/emergency_request_model.dart';
import '../../providers/emergency_provider.dart';
import '../../providers/service_providers.dart';
import '../../services/api_service.dart';
import '../../shared/widgets/imsh_app_bar.dart';
import '../../shared/widgets/imsh_ellipsis_chip.dart';
import '../../shared/widgets/imsh_empty_state.dart';
import '../../shared/widgets/imsh_error_panel.dart';
import '../../shared/widgets/imsh_page_header.dart';
import '../../shared/widgets/imsh_semantic_badge.dart';
import '../../shared/widgets/imsh_solid_icon.dart';
import '../../shared/widgets/imsh_surface_card.dart';

const _kSectionGap = 10.0;

@RoutePage()
class EmergencyRequestsScreen extends ConsumerWidget {
  const EmergencyRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(emergencyStatusFilterProvider);
    final listAsync = ref.watch(emergencyListProvider(status));

    return Scaffold(
      appBar: ImshAppBar(title: const Text('Emergency services')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: context.colorScheme.error,
        foregroundColor: context.colorScheme.onError,
        onPressed: () => context.router.push(CreateEmergencyRequestRoute()),
        icon: const Icon(Icons.emergency_outlined),
        label: const Text('Request help'),
      ),
      body: ResponsiveBody(
        expand: false,
        bottomPadding: 88,
        builder: (context, bp) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(emergencyListProvider(status));
            await ref.read(emergencyListProvider(status).future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              const ImshPageHeader(
                title: 'Emergency services',
                subtitle:
                    'Request ambulance or ED response with location and details',
                icon: Icons.emergency_outlined,
                iconColor: ImshAccentColors.amber,
              ),
              const Gap(_kSectionGap),
              _StatusFilters(status: status),
              const Gap(_kSectionGap),
              listAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(AppDesignTokens.spacingXl),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (error, _) => ImshErrorPanel(
                  message: emergencyErrorMessage(error),
                  onRetry: () => ref.invalidate(emergencyListProvider(status)),
                ),
                data: (response) {
                  if (response.data.isEmpty) {
                    return const ImshEmptyState(
                      title: 'No emergency requests yet',
                      message:
                          'Use Request help if you need ambulance or ED response.',
                      icon: Icons.emergency_outlined,
                      iconColor: ImshAccentColors.amber,
                    );
                  }
                  return Column(
                    children: [
                      for (final item in response.data) ...[
                        _RequestCard(item: item),
                        const Gap(_kSectionGap),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

@RoutePage()
class CreateEmergencyRequestScreen extends ConsumerStatefulWidget {
  const CreateEmergencyRequestScreen({super.key, this.guestMode = false});

  final bool guestMode;

  @override
  ConsumerState<CreateEmergencyRequestScreen> createState() =>
      _CreateEmergencyRequestScreenState();
}

class _CreateEmergencyRequestScreenState
    extends ConsumerState<CreateEmergencyRequestScreen> {
  final _descriptionController = TextEditingController();
  final _guestNameController = TextEditingController();
  final _guestPhoneController = TextEditingController();
  final _recorder = AudioRecorder();
  final _picker = ImagePicker();

  Position? _position;
  String? _locationError;
  bool _locating = false;
  bool _needsLocationSettings = false;
  bool _needsAppSettings = false;
  bool _recording = false;
  String? _voicePath;
  String? _videoPath;
  Duration _recordElapsed = Duration.zero;
  Timer? _recordTimer;
  bool _submitting = false;
  _EmergencyUploadPhase _uploadPhase = _EmergencyUploadPhase.idle;
  double? _uploadProgress;

  @override
  void initState() {
    super.initState();
    _captureLocation();
  }

  void _onUploadProgress(int sent, int total) {
    if (!mounted || !_submitting) return;
    final hasTotal = total > 0;
    final next = hasTotal ? (sent / total).clamp(0.0, 1.0) : null;
    final finishing = hasTotal && sent >= total;
    setState(() {
      _uploadProgress = next;
      _uploadPhase = finishing
          ? _EmergencyUploadPhase.finishing
          : _EmergencyUploadPhase.uploading;
    });
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _descriptionController.dispose();
    _guestNameController.dispose();
    _guestPhoneController.dispose();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _captureLocation() async {
    setState(() {
      _locating = true;
      _locationError = null;
      _needsLocationSettings = false;
      _needsAppSettings = false;
    });
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        setState(() {
          _locationError = 'Turn on location in Settings';
          _needsLocationSettings = true;
          _locating = false;
        });
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() {
          _locationError =
              'Turn on location in Settings so the hospital can find you.';
          _needsAppSettings = true;
          _locating = false;
        });
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted) return;
      setState(() {
        _position = position;
        _locating = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _locationError = 'Could not get location. Try again.';
        _locating = false;
      });
    }
  }

  Future<void> _toggleRecording() async {
    if (_recording) {
      final path = await _recorder.stop();
      _recordTimer?.cancel();
      setState(() {
        _recording = false;
        _voicePath = path;
      });
      return;
    }

    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Microphone permission is required.')),
      );
      return;
    }

    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/emergency_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: path,
    );
    _recordElapsed = Duration.zero;
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _recordElapsed += const Duration(seconds: 1));
      if (_recordElapsed.inSeconds >= 120) {
        _toggleRecording();
      }
    });
    setState(() {
      _recording = true;
      _voicePath = null;
    });
  }

  Future<void> _openLocationSettings() async {
    if (_needsLocationSettings) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }

  Future<void> _pickVideo() async {
    final file = await _picker.pickVideo(
      source: ImageSource.camera,
      maxDuration: const Duration(seconds: 30),
    );
    if (file == null) return;
    // Backend multer cap is 25 MB; reject early so submit doesn't fail mid-upload.
    const maxVideoBytes = 25 * 1024 * 1024;
    final bytes = await file.length();
    if (bytes > maxVideoBytes) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Video is too large (max 25 MB). Record a shorter clip.',
          ),
        ),
      );
      return;
    }
    setState(() => _videoPath = file.path);
  }

  Future<void> _submit() async {
    final description = _descriptionController.text.trim();
    final guestName = _guestNameController.text.trim();
    final guestPhone = _guestPhoneController.text.trim();
    final payload = CreateEmergencyRequestPayload(
      latitude: _position?.latitude ?? 0,
      longitude: _position?.longitude ?? 0,
      accuracyMeters: _position?.accuracy,
      description: description.isEmpty ? null : description,
      voicePath: _voicePath,
      videoPath: _videoPath,
      guestName: widget.guestMode && guestName.isNotEmpty ? guestName : null,
      guestPhone: widget.guestMode && guestPhone.isNotEmpty ? guestPhone : null,
    );

    if (_position == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wait for your location to be captured.')),
      );
      return;
    }
    if (!payload.hasAttachment) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add a text description, voice note, or video.'),
        ),
      );
      return;
    }

    setState(() {
      _submitting = true;
      _uploadPhase = _EmergencyUploadPhase.uploading;
      _uploadProgress = payload.videoPath != null || payload.voicePath != null
          ? 0
          : null;
    });
    try {
      // Call the service directly (same pattern as Helty long uploads).
      // An autoDispose AsyncNotifier can be disposed mid-upload on slow
      // networks when nothing is watching it, which surfaces as
      // "Cannot use the Ref … after it has been disposed".
      final service = ref.read(emergencyServiceProvider);
      if (widget.guestMode) {
        await service.createGuestRequest(
          payload,
          onSendProgress: _onUploadProgress,
        );
        if (!mounted) return;
        setState(() {
          _uploadPhase = _EmergencyUploadPhase.done;
          _uploadProgress = 1;
        });
        await Future<void>.delayed(const Duration(milliseconds: 700));
        if (!mounted) return;
        context.router.replaceAll([const GuestEmergencySubmittedRoute()]);
      } else {
        final saved = await service.createRequest(
          payload,
          onSendProgress: _onUploadProgress,
        );
        if (!mounted) return;
        invalidateEmergencyLists(ref);
        setState(() {
          _uploadPhase = _EmergencyUploadPhase.done;
          _uploadProgress = 1;
        });
        await Future<void>.delayed(const Duration(milliseconds: 700));
        if (!mounted) return;
        context.router.replace(EmergencyRequestDetailRoute(id: saved.id));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _uploadPhase = _EmergencyUploadPhase.idle;
        _uploadProgress = null;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(emergencyErrorMessage(error))));
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
          if (_uploadPhase != _EmergencyUploadPhase.done) {
            _uploadPhase = _EmergencyUploadPhase.idle;
            _uploadProgress = null;
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final needsSettings = _needsLocationSettings || _needsAppSettings;
    final accuracyLabel = _position != null && _position!.accuracy > 0
        ? ' (±${_position!.accuracy.toStringAsFixed(0)} m)'
        : '';

    return Scaffold(
      appBar: const ImshAppBar(title: Text('Request emergency help')),
      body: Column(
        children: [
          Expanded(
            child: ResponsiveBody(
              builder: (context, bp) => ListView(
                padding: EdgeInsets.zero,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  const ImshPageHeader(
                    title: 'Request emergency help',
                    subtitle: 'Share location and describe what is wrong',
                    icon: Icons.emergency_outlined,
                    iconColor: ImshAccentColors.amber,
                  ),
                  const Gap(_kSectionGap),
                  ImshSurfaceCard(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'If life or health is at immediate risk, call local '
                      'emergency services or go to the nearest emergency '
                      'department. This request does not guarantee an ambulance '
                      'or response time. IMSH emergency is open 24 hours.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const Gap(_kSectionGap),
                  if (widget.guestMode) ...[
                    ImshSurfaceCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              ImshSolidIcon(
                                icon: Icons.person_outline,
                                color: ImshAccentColors.indigo,
                                size: 32,
                                iconSize: 16,
                              ),
                              Gap(10),
                              Expanded(
                                child: Text(
                                  'Your contact (optional)',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          const Gap(AppDesignTokens.spacingSm),
                          Text(
                            'Help hospital staff reach you if they need more information.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                          const Gap(_kSectionGap),
                          TextField(
                            controller: _guestNameController,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.name],
                            decoration: const InputDecoration(
                              labelText: 'Your name',
                            ),
                          ),
                          const Gap(_kSectionGap),
                          TextField(
                            controller: _guestPhoneController,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [
                              AutofillHints.telephoneNumber,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Phone number',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Gap(_kSectionGap),
                  ],
                  ImshSurfaceCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            ImshSolidIcon(
                              icon: Icons.my_location,
                              color: ImshAccentColors.teal,
                              size: 32,
                              iconSize: 16,
                            ),
                            Gap(10),
                            Expanded(
                              child: Text(
                                'Your location',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                        const Gap(AppDesignTokens.spacingSm),
                        if (_locating)
                          const Row(
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              Gap(AppDesignTokens.spacingSm),
                              Expanded(
                                child: Text('Getting precise location…'),
                              ),
                            ],
                          )
                        else if (_position != null)
                          Text('Location ready$accuracyLabel')
                        else
                          Text(
                            _locationError ?? 'Location unavailable',
                            style: TextStyle(color: colorScheme.error),
                          ),
                        const Gap(AppDesignTokens.spacingSm),
                        Wrap(
                          spacing: AppDesignTokens.spacingSm,
                          children: [
                            TextButton.icon(
                              onPressed: _locating ? null : _captureLocation,
                              icon: const Icon(Icons.my_location),
                              label: const Text('Refresh location'),
                            ),
                            if (needsSettings)
                              TextButton.icon(
                                onPressed: _openLocationSettings,
                                icon: const Icon(Icons.settings_outlined),
                                label: const Text('Open settings'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Gap(12),
                  const ImshSectionHeader(
                    title: 'What is wrong? (provide at least one)',
                    icon: Icons.description_outlined,
                    iconColor: ImshAccentColors.purple,
                  ),
                  const Gap(AppDesignTokens.spacingSm),
                  TextField(
                    controller: _descriptionController,
                    maxLines: 4,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      hintText: 'Describe the emergency…',
                    ),
                  ),
                  const Gap(_kSectionGap),
                  ImshSurfaceCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            ImshSolidIcon(
                              icon: Icons.mic_none_outlined,
                              color: ImshAccentColors.pink,
                              size: 32,
                              iconSize: 16,
                            ),
                            Gap(10),
                            Expanded(
                              child: Text(
                                'Voice note or short video (optional)',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                        const Gap(_kSectionGap),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: _submitting
                                    ? null
                                    : _toggleRecording,
                                icon: Icon(_recording ? Icons.stop : Icons.mic),
                                label: Text(_recording ? 'Stop' : 'Record'),
                              ),
                            ),
                            const Gap(AppDesignTokens.spacingSm),
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: _submitting ? null : _pickVideo,
                                icon: const Icon(Icons.videocam_outlined),
                                label: Text(
                                  _videoPath == null
                                      ? 'Record video'
                                      : 'Retake',
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_recording) ...[
                          const Gap(AppDesignTokens.spacingSm),
                          Text(
                            '${_recordElapsed.inMinutes}:'
                            '${(_recordElapsed.inSeconds % 60).toString().padLeft(2, '0')}',
                          ),
                        ],
                        if (_voicePath != null && !_recording) ...[
                          const Gap(AppDesignTokens.spacingSm),
                          Row(
                            children: [
                              const Expanded(
                                child: Text('Voice note attached'),
                              ),
                              IconButton(
                                tooltip: 'Remove voice note',
                                onPressed: () =>
                                    setState(() => _voicePath = null),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ],
                        if (_videoPath != null) ...[
                          const Gap(AppDesignTokens.spacingXs),
                          Row(
                            children: [
                              const Expanded(child: Text('Video attached')),
                              IconButton(
                                tooltip: 'Remove video',
                                onPressed: () =>
                                    setState(() => _videoPath = null),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          ResponsiveBody(
            expand: false,
            bottomPadding: 0,
            builder: (context, bp) => SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSize(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: _uploadPhase == _EmergencyUploadPhase.idle
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _EmergencyUploadProgressCard(
                                phase: _uploadPhase,
                                progress: _uploadProgress,
                              ),
                            ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _uploadPhase ==
                                _EmergencyUploadPhase.done
                            ? ImshAccentColors.green
                            : colorScheme.error,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: _submitting ? null : _submit,
                      icon: _uploadPhase == _EmergencyUploadPhase.done
                          ? const Icon(Icons.check_circle_outline)
                          : _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_outlined),
                      label: Text(switch (_uploadPhase) {
                        _EmergencyUploadPhase.idle =>
                          'Send emergency request',
                        _EmergencyUploadPhase.uploading => 'Uploading…',
                        _EmergencyUploadPhase.finishing => 'Finishing…',
                        _EmergencyUploadPhase.done => 'Request sent',
                      }),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _EmergencyUploadPhase { idle, uploading, finishing, done }

class _EmergencyUploadProgressCard extends StatefulWidget {
  const _EmergencyUploadProgressCard({
    required this.phase,
    required this.progress,
  });

  final _EmergencyUploadPhase phase;
  final double? progress;

  @override
  State<_EmergencyUploadProgressCard> createState() =>
      _EmergencyUploadProgressCardState();
}

class _EmergencyUploadProgressCardState
    extends State<_EmergencyUploadProgressCard> {
  double _displayProgress = 0;

  @override
  void didUpdateWidget(covariant _EmergencyUploadProgressCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.phase == _EmergencyUploadPhase.done
        ? 1.0
        : widget.progress;
    if (next != null && next >= _displayProgress) {
      _displayProgress = next;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final phase = widget.phase;
    final done = phase == _EmergencyUploadPhase.done;
    final finishing = phase == _EmergencyUploadPhase.finishing;
    final known = widget.progress != null || done || finishing;
    final value = done
        ? 1.0
        : finishing
        ? (_displayProgress <= 0 ? 1.0 : _displayProgress)
        : widget.progress;
    final percent = !known || value == null
        ? null
        : (value * 100).round().clamp(0, 100);
    final title = switch (phase) {
      _EmergencyUploadPhase.uploading =>
        percent == null ? 'Uploading your request…' : 'Uploading… $percent%',
      _EmergencyUploadPhase.finishing =>
        'Almost done — confirming with hospital…',
      _EmergencyUploadPhase.done => 'Sent — help is on the way',
      _EmergencyUploadPhase.idle => '',
    };
    final accent = done ? ImshAccentColors.green : ImshAccentColors.amber;

    return ImshSurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: Icon(
                  done
                      ? Icons.check_circle_rounded
                      : Icons.cloud_upload_outlined,
                  key: ValueKey(done),
                  color: accent,
                  size: 22,
                ),
              ),
              const Gap(10),
              Expanded(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: done
                        ? ImshAccentColors.green
                        : colorScheme.onSurface,
                  ),
                  child: Text(title),
                ),
              ),
              if (percent != null && !done)
                Text(
                  '$percent%',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const Gap(12),
          if (!known)
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                minHeight: 10,
                backgroundColor: colorScheme.surfaceContainerHighest,
                color: accent,
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final width =
                    constraints.maxWidth * (value ?? _displayProgress);
                return ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: SizedBox(
                    height: 10,
                    width: constraints.maxWidth,
                    child: Stack(
                      children: [
                        ColoredBox(
                          color: colorScheme.surfaceContainerHighest,
                          child: const SizedBox.expand(),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          width: width.clamp(0.0, constraints.maxWidth),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          const Gap(8),
          Text(
            done
                ? 'Your emergency request was received.'
                : finishing
                ? 'Upload complete. Waiting for confirmation…'
                : 'Keep this screen open until upload finishes.',
            style: TextStyle(
              fontSize: 12,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

@RoutePage()
class EmergencyRequestDetailScreen extends ConsumerWidget {
  const EmergencyRequestDetailScreen({
    super.key,
    @PathParam('id') required this.id,
  });

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(emergencyDetailProvider(id));
    final isCancelling =
        ref.watch(cancelEmergencyProvider).value?.contains(id) ?? false;

    return Scaffold(
      appBar: ImshAppBar(title: const Text('Emergency request')),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ImshErrorPanel(
          message: emergencyErrorMessage(error),
          onRetry: () => ref.invalidate(emergencyDetailProvider(id)),
        ),
        data: (request) {
          final canCancel = request.status == EmergencyRequestStatus.submitted;
          return ResponsiveBody(
            expand: false,
            builder: (context, bp) => SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ImshPageHeader(
                    title: 'Emergency request',
                    subtitle: request.createdAt == null
                        ? '—'
                        : DateFormatter.dateTime(request.createdAt!),
                    icon: Icons.emergency_outlined,
                    iconColor: ImshAccentColors.amber,
                    trailing: _StatusBadge(status: request.status),
                  ),
                  const Gap(12),
                  _DetailBlock(
                    title: 'Location',
                    value:
                        '${request.latitude.toStringAsFixed(5)}, '
                        '${request.longitude.toStringAsFixed(5)}',
                    icon: Icons.place_outlined,
                    iconColor: ImshAccentColors.teal,
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        _openMaps(request.latitude, request.longitude),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Open in maps'),
                  ),
                  if (request.description?.isNotEmpty == true) ...[
                    const Gap(_kSectionGap),
                    _DetailBlock(
                      title: 'Description',
                      value: request.description!,
                      icon: Icons.description_outlined,
                      iconColor: ImshAccentColors.purple,
                    ),
                  ],
                  if (request.voiceUrl != null) ...[
                    const Gap(_kSectionGap),
                    _AuthenticatedAudioPlayer(requestId: id),
                  ],
                  if (request.videoUrl != null) ...[
                    const Gap(_kSectionGap),
                    _AuthenticatedVideoPlayer(requestId: id),
                  ],
                  if (request.staffNote?.isNotEmpty == true) ...[
                    const Gap(12),
                    ImshSurfaceCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              ImshSolidIcon(
                                icon: Icons.medical_services_outlined,
                                color: ImshAccentColors.blue,
                                size: 32,
                                iconSize: 16,
                              ),
                              Gap(10),
                              Expanded(
                                child: Text(
                                  'ED update',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          const Gap(AppDesignTokens.spacingSm),
                          Text(request.staffNote!),
                          if (request.respondedBy != null) ...[
                            const Gap(AppDesignTokens.spacingSm),
                            Text(
                              'By ${request.respondedBy!.displayName}',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: context.colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (canCancel) ...[
                    const Gap(24),
                    OutlinedButton.icon(
                      onPressed: isCancelling
                          ? null
                          : () async {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (dialogContext) {
                                  final scheme = Theme.of(
                                    dialogContext,
                                  ).colorScheme;
                                  return AlertDialog(
                                    title: const Text('Cancel request?'),
                                    content: const Text(
                                      'Only cancel if you no longer need emergency help.',
                                    ),
                                    actions: [
                                      TextButton(
                                        style: TextButton.styleFrom(
                                          foregroundColor: scheme.error,
                                        ),
                                        onPressed: () => Navigator.of(
                                          dialogContext,
                                        ).pop(true),
                                        child: const Text('Cancel request'),
                                      ),
                                      FilledButton(
                                        onPressed: () => Navigator.of(
                                          dialogContext,
                                        ).pop(false),
                                        child: const Text('Keep request'),
                                      ),
                                    ],
                                  );
                                },
                              );
                              if (confirmed != true) return;
                              await ref
                                  .read(cancelEmergencyProvider.notifier)
                                  .cancel(id);
                            },
                      icon: const Icon(Icons.cancel_outlined),
                      label: Text(
                        isCancelling ? 'Cancelling…' : 'Cancel request',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openMaps(double lat, double lng) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class _StatusFilters extends ConsumerWidget {
  const _StatusFilters({required this.status});

  final EmergencyRequestStatus? status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = <(EmergencyRequestStatus?, String)>[
      (null, 'All'),
      (EmergencyRequestStatus.submitted, 'Waiting'),
      (EmergencyRequestStatus.acknowledged, 'Acknowledged'),
      (EmergencyRequestStatus.dispatched, 'Dispatched'),
      (EmergencyRequestStatus.closed, 'Closed'),
      (EmergencyRequestStatus.cancelled, 'Cancelled'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final option in options) ...[
            FilterChip(
              label: Text(option.$2),
              selected: status == option.$1,
              onSelected: (_) {
                ref.read(emergencyStatusFilterProvider.notifier).state =
                    option.$1;
              },
            ),
            const Gap(AppDesignTokens.spacingSm),
          ],
        ],
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.item});

  final EmergencyRequest item;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppDesignTokens.radiusLg),
        onTap: () =>
            context.router.push(EmergencyRequestDetailRoute(id: item.id)),
        child: ImshSurfaceCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ImshSolidIcon(
                icon: Icons.emergency_outlined,
                color: ImshAccentColors.amber,
                size: 36,
                iconSize: 18,
                radius: 10,
              ),
              const Gap(10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: ImshEllipsisText(
                            text: item.description?.isNotEmpty == true
                                ? item.description!
                                : 'Emergency request',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        _StatusBadge(status: item.status),
                      ],
                    ),
                    const Gap(AppDesignTokens.spacingSm),
                    Text(
                      item.createdAt == null
                          ? 'Unknown time'
                          : DateFormatter.dateTime(item.createdAt!),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final EmergencyRequestStatus status;

  @override
  Widget build(BuildContext context) {
    final tone = switch (status) {
      EmergencyRequestStatus.submitted => ImshSemanticTone.warning,
      EmergencyRequestStatus.acknowledged => ImshSemanticTone.warning,
      EmergencyRequestStatus.dispatched => ImshSemanticTone.info,
      EmergencyRequestStatus.closed => ImshSemanticTone.success,
      EmergencyRequestStatus.cancelled => ImshSemanticTone.neutral,
    };
    return ImshSemanticBadge(label: status.label, tone: tone);
  }
}

class _DetailBlock extends StatelessWidget {
  const _DetailBlock({
    required this.title,
    required this.value,
    this.icon,
    this.iconColor,
  });

  final String title;
  final String value;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return ImshSurfaceCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Row(
              children: [
                ImshSolidIcon(
                  icon: icon!,
                  color: iconColor ?? ImshAccentColors.indigo,
                  size: 28,
                  iconSize: 14,
                  radius: 8,
                ),
                const Gap(8),
                Text(
                  title,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ] else
            Text(
              title,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
          const Gap(AppDesignTokens.spacingXs),
          Text(value, style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
    );
  }
}

class _AuthenticatedAudioPlayer extends ConsumerStatefulWidget {
  const _AuthenticatedAudioPlayer({required this.requestId});

  final String requestId;

  @override
  ConsumerState<_AuthenticatedAudioPlayer> createState() =>
      _AuthenticatedAudioPlayerState();
}

class _AuthenticatedAudioPlayerState
    extends ConsumerState<_AuthenticatedAudioPlayer> {
  final _player = AudioPlayer();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final path = ref
          .read(emergencyServiceProvider)
          .mediaPath(widget.requestId, 'voice');
      final base = ApiService().apiBaseUrl;
      final token = await TokenStorage.getAccessToken();
      await _player.setAudioSource(
        AudioSource.uri(
          Uri.parse('$base$path'),
          headers: {if (token != null) 'Authorization': 'Bearer $token'},
        ),
      );
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load voice note';
        });
      }
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return ImshSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Voice note',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const Gap(AppDesignTokens.spacingSm),
          if (_loading)
            const LinearProgressIndicator()
          else if (_error != null)
            Text(_error!)
          else
            StreamBuilder<PlayerState>(
              stream: _player.playerStateStream,
              builder: (context, snapshot) {
                final playing = snapshot.data?.playing ?? false;
                final duration = _player.duration;
                return Row(
                  children: [
                    IconButton.filledTonal(
                      tooltip: playing ? 'Pause' : 'Play voice note',
                      onPressed: () {
                        if (playing) {
                          _player.pause();
                        } else {
                          _player.play();
                        }
                      },
                      icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                    ),
                    if (duration != null && duration > Duration.zero) ...[
                      const Gap(AppDesignTokens.spacingSm),
                      Text(_formatDuration(duration)),
                    ],
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _AuthenticatedVideoPlayer extends ConsumerStatefulWidget {
  const _AuthenticatedVideoPlayer({required this.requestId});

  final String requestId;

  @override
  ConsumerState<_AuthenticatedVideoPlayer> createState() =>
      _AuthenticatedVideoPlayerState();
}

class _AuthenticatedVideoPlayerState
    extends ConsumerState<_AuthenticatedVideoPlayer> {
  VideoPlayerController? _controller;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final path = ref
          .read(emergencyServiceProvider)
          .mediaPath(widget.requestId, 'video');
      final base = ApiService().apiBaseUrl;
      final token = await TokenStorage.getAccessToken();
      final controller = VideoPlayerController.networkUrl(
        Uri.parse('$base$path'),
        httpHeaders: {if (token != null) 'Authorization': 'Bearer $token'},
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load video';
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return ImshSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Video',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const Gap(AppDesignTokens.spacingSm),
          if (_loading)
            const AspectRatio(
              aspectRatio: 16 / 9,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null || controller == null)
            Text(_error ?? 'Video unavailable')
          else ...[
            AspectRatio(
              aspectRatio: controller.value.aspectRatio == 0
                  ? 16 / 9
                  : controller.value.aspectRatio,
              child: VideoPlayer(controller),
            ),
            IconButton(
              tooltip: controller.value.isPlaying ? 'Pause' : 'Play video',
              onPressed: () {
                setState(() {
                  if (controller.value.isPlaying) {
                    controller.pause();
                  } else {
                    controller.play();
                  }
                });
              },
              icon: Icon(
                controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

@RoutePage()
class GuestCreateEmergencyRequestScreen extends StatelessWidget {
  const GuestCreateEmergencyRequestScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CreateEmergencyRequestScreen(guestMode: true);
  }
}

@RoutePage()
class GuestEmergencySubmittedScreen extends StatelessWidget {
  const GuestEmergencySubmittedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: ImshAppBar(title: const Text('Emergency request sent')),
      body: ResponsiveBody(
        expand: true,
        builder: (context, bp) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ImshSurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const ImshSolidIcon(
                    icon: Icons.check_circle_outline,
                    color: ImshAccentColors.green,
                    size: 56,
                    iconSize: 28,
                    radius: AppDesignTokens.radiusMd,
                  ),
                  const Gap(12),
                  Text(
                    'Request sent to the emergency department',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const Gap(_kSectionGap),
                  Text(
                    'Hospital staff have your location and will respond as soon as they can. '
                    'This does not guarantee an ambulance or response time. If life is at '
                    'immediate risk, call emergency services or go to the nearest ED.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const Gap(_kSectionGap),
                  Text(
                    'Sign in with your patient account to track updates on this request later.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const Spacer(),
            FilledButton(
              onPressed: () => context.router.replaceAll([const LoginRoute()]),
              child: const Text('Back to sign in'),
            ),
          ],
        ),
      ),
    );
  }
}
