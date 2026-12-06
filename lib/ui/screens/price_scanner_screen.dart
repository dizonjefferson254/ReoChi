import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../data/database.dart';
import '../../domain/camera_lifecycle_guard.dart';
import '../../domain/money.dart';
import '../../domain/price_candidate.dart';
import '../../domain/price_parser.dart';
import '../../domain/price_scan_region.dart';
import '../../domain/product_name_extractor.dart';
import '../../providers.dart';
import '../widgets/scanned_item_sheet.dart';

class PriceScannerScreen extends ConsumerStatefulWidget {
  const PriceScannerScreen({required this.trip, super.key});

  final Trip trip;

  @override
  ConsumerState<PriceScannerScreen> createState() => _PriceScannerScreenState();
}

class _PriceScannerScreenState extends ConsumerState<PriceScannerScreen>
    with WidgetsBindingObserver {
  final TextRecognizer _recognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );

  CameraController? _cameraController;
  final CameraLifecycleGuard _lifecycleGuard = CameraLifecycleGuard();
  Future<void>? _cameraReleaseInProgress;
  Timer? _hintTimer;
  DateTime _lastFrameAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastCandidateAt = DateTime.now();
  bool _initializing = false;
  bool _processingFrame = false;
  Completer<void>? _cameraInitializationCompletion;
  Completer<void>? _activeFrameCompletion;
  bool _cameraReady = false;
  bool _flashOn = false;
  bool _showMoveHint = false;
  String? _cameraError;
  Offset? _focusPoint;
  List<PriceCandidate> _candidates = const [];
  final Map<String, _CandidateObservation> _candidateObservations = {};
  DateTime? _candidateCollectionStartedAt;
  bool _candidateSetLocked = false;
  String? _suggestedName;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final initialLifecycleState = WidgetsBinding.instance.lifecycleState;
    if (initialLifecycleState != null) {
      _lifecycleGuard.setResumed(
        initialLifecycleState == AppLifecycleState.resumed,
      );
    }
    _hintTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_cameraReady || _candidates.isNotEmpty) return;
      final shouldShow =
          DateTime.now().difference(_lastCandidateAt).inSeconds >= 5;
      if (shouldShow != _showMoveHint) {
        setState(() => _showMoveHint = shouldShow);
      }
    });
    if (_lifecycleGuard.isResumed) unawaited(_initializeCamera());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final isResumed = state == AppLifecycleState.resumed;
    _lifecycleGuard.setResumed(isResumed);
    if (isResumed) {
      unawaited(_initializeCamera());
    } else {
      unawaited(_releaseCamera());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lifecycleGuard.dispose();
    _hintTimer?.cancel();
    unawaited(_disposeCameraAndRecognizer());
    super.dispose();
  }

  Future<void> _initializeCamera() async {
    if (!_lifecycleGuard.isResumed ||
        _initializing ||
        _cameraController != null) {
      return;
    }
    _initializing = true;
    final initializationCompletion = Completer<void>();
    _cameraInitializationCompletion = initializationCompletion;
    final attemptGeneration = _lifecycleGuard.generation;
    CameraController? controller;
    var controllerPublished = false;

    try {
      // Do not reopen the native camera while a previous release is still
      // stopping its image stream and disposing its controller.
      final pendingRelease = _cameraReleaseInProgress;
      if (pendingRelease != null) await pendingRelease;
      if (!mounted || !_lifecycleGuard.isCurrent(attemptGeneration)) return;

      final cameras = await availableCameras();
      if (!mounted || !_lifecycleGuard.isCurrent(attemptGeneration)) return;
      if (cameras.isEmpty) {
        throw CameraException(
          'noCamera',
          'No camera is available on this device.',
        );
      }
      final rearCamera = cameras.where(
        (camera) => camera.lensDirection == CameraLensDirection.back,
      );
      final description = rearCamera.isNotEmpty
          ? rearCamera.first
          : cameras.first;

      controller = CameraController(
        description,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isIOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.nv21,
      );
      await controller.initialize();
      if (!mounted || !_lifecycleGuard.isCurrent(attemptGeneration)) {
        await controller.dispose();
        controller = null;
        return;
      }

      // Publish before awaiting startImageStream so a pause/dispose event can
      // find and release this controller while stream startup is in progress.
      _cameraController = controller;
      controllerPublished = true;
      _lastCandidateAt = DateTime.now();
      await controller.startImageStream((image) {
        unawaited(_processFrame(controller!, image));
      });
      if (!mounted ||
          !_lifecycleGuard.isCurrent(attemptGeneration) ||
          !identical(_cameraController, controller)) {
        if (identical(_cameraController, controller)) {
          await _releaseCamera();
        }
        return;
      }

      setState(() {
        _cameraReady = true;
        _cameraError = null;
        _flashOn = false;
      });
    } on CameraException catch (error) {
      await _disposeFailedInitialization(controller, controllerPublished);
      if (!mounted || !_lifecycleGuard.isCurrent(attemptGeneration)) return;
      final denied =
          error.code.toLowerCase().contains('accessdenied') ||
          error.code.toLowerCase().contains('permission') ||
          error.code.toLowerCase().contains('restricted');
      setState(() {
        _cameraReady = false;
        _cameraError = denied
            ? 'Camera permission was denied. You can still add an item by typing its price.'
            : 'The camera could not start: ${error.description ?? error.code}. You can still enter a price manually.';
      });
    } catch (error) {
      await _disposeFailedInitialization(controller, controllerPublished);
      if (!mounted || !_lifecycleGuard.isCurrent(attemptGeneration)) return;
      setState(() {
        _cameraReady = false;
        _cameraError =
            'The camera is unavailable. You can still enter a price manually.\n$error';
      });
    } finally {
      _initializing = false;
      if (identical(
        _cameraInitializationCompletion,
        initializationCompletion,
      )) {
        _cameraInitializationCompletion = null;
      }
      if (!initializationCompletion.isCompleted) {
        initializationCompletion.complete();
      }
      // A pause followed quickly by resume invalidates this attempt. The
      // resumed callback may have arrived while _initializing was still true,
      // so retry once the stale attempt has completely unwound.
      if (mounted &&
          _lifecycleGuard.isResumed &&
          !_lifecycleGuard.isCurrent(attemptGeneration) &&
          _cameraController == null) {
        unawaited(_initializeCamera());
      }
    }
  }

  Future<void> _disposeFailedInitialization(
    CameraController? controller,
    bool controllerPublished,
  ) async {
    if (controller == null) return;
    if (controllerPublished) {
      // If it is no longer published, a lifecycle release already owns its
      // disposal. Avoid disposing the same native controller twice.
      if (identical(_cameraController, controller)) await _releaseCamera();
      return;
    }
    try {
      await controller.dispose();
    } catch (_) {
      // A partially initialized native controller may already be released.
    }
  }

  Future<void> _releaseCamera() {
    final pendingRelease = _cameraReleaseInProgress;
    if (pendingRelease != null) return pendingRelease;

    late final Future<void> release;
    release = _releaseCameraInternal().whenComplete(() {
      if (identical(_cameraReleaseInProgress, release)) {
        _cameraReleaseInProgress = null;
      }
    });
    _cameraReleaseInProgress = release;
    return release;
  }

  Future<void> _releaseCameraInternal() async {
    final controller = _cameraController;
    _cameraController = null;
    // State.dispose runs while State.mounted is still true. Do not call
    // setState while the element is being unmounted; still release the native
    // camera controller below.
    if (mounted && !_lifecycleGuard.isDisposed && _cameraReady) {
      setState(() {
        _cameraReady = false;
        _flashOn = false;
      });
    }
    if (controller == null) return;
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (_) {
      // Disposing the controller below still releases native camera resources.
    }
    try {
      await controller.dispose();
    } catch (_) {
      // The controller may already have been torn down by the platform.
    }
  }

  Future<void> _disposeCameraAndRecognizer() async {
    // If the screen is removed while CameraController.initialize or
    // startImageStream is in flight, let that attempt observe the disposed
    // lifecycle guard and finish its own native cleanup first.
    final initialization = _cameraInitializationCompletion?.future;
    if (initialization != null) await initialization;

    try {
      await _releaseCamera();
    } catch (_) {
      // Continue closing the recognizer even if native camera teardown fails.
    }

    // CameraController.stopImageStream prevents new frames. Let a frame that
    // already entered ML Kit finish before closing the recognizer's platform
    // resource, avoiding a dispose/processImage race during screen teardown.
    final activeFrame = _activeFrameCompletion?.future;
    if (activeFrame != null) await activeFrame;

    try {
      await _recognizer.close();
    } catch (_) {
      // The platform recognizer may already have been finalized.
    }
  }

  Future<void> _processFrame(
    CameraController controller,
    CameraImage image,
  ) async {
    final now = DateTime.now();
    if (_processingFrame || now.difference(_lastFrameAt).inMilliseconds < 500)
      return;
    if (!controller.value.isInitialized || !mounted) return;

    _lastFrameAt = now;
    _processingFrame = true;
    final frameCompletion = Completer<void>();
    _activeFrameCompletion = frameCompletion;
    try {
      final inputImage = _inputImageFromCameraImage(controller, image);
      if (inputImage == null) return;

      final recognizedText = await _recognizer.processImage(inputImage);
      if (!mounted || !identical(_cameraController, controller)) return;

      final rotationDegrees = _rotationDegreesForController(controller);
      final imageSize = Size(image.width.toDouble(), image.height.toDouble());
      final found = <PriceCandidate>[];
      final productLines = <ProductNameLine>[];
      for (final block in recognizedText.blocks) {
        final blockContext = block.text;
        for (final line in block.lines) {
          if (!PriceScanRegion.contains(
            boundingBox: line.boundingBox,
            imageSize: imageSize,
            rotationDegrees: rotationDegrees,
            isAndroid: Platform.isAndroid,
          )) {
            continue;
          }
          found.addAll(
            PriceParser.parse(
              line.text,
              boundingBoxHeight: line.boundingBox.height,
              surroundingText: blockContext,
            ),
          );
          productLines.add(
            ProductNameLine(text: line.text, height: line.boundingBox.height),
          );
        }
      }

      // Keep a suggested product name from the same OCR pass as the prices.
      // It is only prefilled for the user to review; it is never saved silently.
      if (!_candidateSetLocked) {
        final extractedName = ProductNameExtractor.extract(productLines);
        if (extractedName != null) _suggestedName = extractedName;
      }

      final unique = <String, PriceCandidate>{};
      for (final candidate in found) {
        final key = _candidateKey(candidate);
        final existing = unique[key];
        if (existing == null || candidate.rankScore > existing.rankScore) {
          unique[key] = candidate;
        }
      }

      if (!_candidateSetLocked) {
        if (unique.isNotEmpty) _lastCandidateAt = now;

        for (final entry in unique.entries) {
          final previous = _candidateObservations[entry.key];
          final seenCount =
              previous != null &&
                  now.difference(previous.lastSeenAt).inMilliseconds <= 1800
              ? previous.seenCount + 1
              : 1;
          _candidateObservations[entry.key] = _CandidateObservation(
            candidate: entry.value,
            seenCount: seenCount,
            lastSeenAt: now,
          );
        }

        // Discard one-off OCR noise before presenting candidates.
        _candidateObservations.removeWhere(
          (_, observation) =>
              now.difference(observation.lastSeenAt).inMilliseconds > 1800,
        );

        final stable =
            _candidateObservations.values
                .where((observation) => observation.seenCount >= 2)
                .toList()
              ..sort(
                (a, b) =>
                    b.candidate.rankScore.compareTo(a.candidate.rankScore),
              );

        if (stable.isNotEmpty) {
          _candidateCollectionStartedAt ??= now;
          // Gather a short batch so prices detected on the same tag appear
          // together. Once shown, positions are locked until the user taps
          // Refresh; per-frame OCR can no longer reshuffle the chips.
          if (now.difference(_candidateCollectionStartedAt!).inMilliseconds >=
              1000) {
            final locked = stable
                .take(4)
                .map((entry) => entry.candidate)
                .toList(growable: false);
            if (mounted) {
              setState(() {
                _candidates = locked;
                _candidateSetLocked = true;
                _showMoveHint = false;
              });
            }
          }
        } else if (_candidateObservations.isEmpty) {
          _candidateCollectionStartedAt = null;
        }
      }
    } catch (_) {
      // Transient OCR failures should not stop the live preview or manual entry.
    } finally {
      _processingFrame = false;
      if (identical(_activeFrameCompletion, frameCompletion)) {
        _activeFrameCompletion = null;
      }
      if (!frameCompletion.isCompleted) frameCompletion.complete();
    }
  }

  String _candidateKey(PriceCandidate candidate) =>
      '${candidate.priceMinor}|${candidate.warningLabel}';

  void _refreshCandidateBatch() {
    setState(() {
      _candidates = const [];
      _candidateObservations.clear();
      _candidateCollectionStartedAt = null;
      _candidateSetLocked = false;
      _suggestedName = null;
      _lastCandidateAt = DateTime.now();
      _showMoveHint = false;
    });
  }

  int _rotationDegreesForController(CameraController controller) {
    final sensorOrientation = controller.description.sensorOrientation;
    final compensation = switch (controller.value.deviceOrientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    return controller.description.lensDirection == CameraLensDirection.front
        ? (sensorOrientation + compensation) % 360
        : (sensorOrientation - compensation + 360) % 360;
  }

  InputImage? _inputImageFromCameraImage(
    CameraController controller,
    CameraImage image,
  ) {
    if (image.planes.isEmpty) return null;

    final rotationDegrees = _rotationDegreesForController(controller);
    final rotation = InputImageRotationValue.fromRawValue(rotationDegrees);
    if (rotation == null) return null;

    // camera_android_camerax reports YUV_420_888 as the group while the bytes
    // are NV21 when ImageFormatGroup.nv21 was requested. ML Kit expects NV21.
    final format = Platform.isIOS
        ? InputImageFormat.bgra8888
        : InputImageFormat.nv21;
    final firstPlane = image.planes.first;
    final bytes = _joinPlanes(image);
    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: firstPlane.bytesPerRow,
      ),
    );
  }

  Uint8List _joinPlanes(CameraImage image) {
    final planes = image.planes;
    if (planes.length == 1) return planes.first.bytes;
    final totalLength = planes.fold<int>(
      0,
      (sum, plane) => sum + plane.bytes.length,
    );
    final result = Uint8List(totalLength);
    var offset = 0;
    for (final plane in planes) {
      result.setRange(offset, offset + plane.bytes.length, plane.bytes);
      offset += plane.bytes.length;
    }
    return result;
  }

  Future<void> _focusAt(TapDownDetails details, Size size) async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    final x = (details.localPosition.dx / size.width)
        .clamp(0.0, 1.0)
        .toDouble();
    final y = (details.localPosition.dy / size.height)
        .clamp(0.0, 1.0)
        .toDouble();
    final point = Offset(x, y);
    setState(() => _focusPoint = point);
    try {
      await controller.setFocusMode(FocusMode.auto);
      await controller.setFocusPoint(point);
      await controller.setExposurePoint(point);
    } on CameraException {
      // Focus controls are optional on fixed-focus cameras.
    }
  }

  Future<void> _toggleFlash() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    final next = _flashOn ? FlashMode.off : FlashMode.torch;
    try {
      await controller.setFlashMode(next);
      if (mounted) setState(() => _flashOn = !_flashOn);
    } on CameraException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Flash is not available on this camera.')),
      );
    }
  }

  Future<void> _openConfirmation({int? priceMinor}) async {
    final controller = _cameraController;
    if (controller != null && controller.value.isStreamingImages) {
      try {
        await controller.stopImageStream();
      } catch (_) {
        // Continue to the confirmation sheet; manual entry remains available.
      }
    }

    try {
      final categories = await ref.read(categoriesProvider.future);
      final repository = ref.read(repositoryProvider);
      if (!mounted || categories.isEmpty) return;
      final draft = await showScannedItemSheet(
        context,
        categories: categories,
        currencySymbol: ref.read(currencySymbolProvider),
        initialPriceMinor: priceMinor,
        initialName: _suggestedName,
        searchPriceMemories: repository.searchPriceMemories,
      );
      if (draft == null || !mounted) return;

      await repository.addScannedItemToCart(
        tripId: widget.trip.id,
        name: draft.name,
        categoryId: draft.categoryId,
        quantity: draft.quantity,
        actualPriceMinor: draft.actualPriceMinor,
      );
      if (!mounted) return;
      setState(() {
        _candidates = const [];
        _candidateObservations.clear();
        _candidateCollectionStartedAt = null;
        _candidateSetLocked = false;
        _suggestedName = null;
        _lastCandidateAt = DateTime.now();
        _showMoveHint = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${draft.name} added to your cart')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add scanned item: $error')),
        );
      }
    } finally {
      final current = _cameraController;
      if (mounted &&
          current != null &&
          current.value.isInitialized &&
          !current.value.isStreamingImages) {
        try {
          await current.startImageStream((image) {
            unawaited(_processFrame(current, image));
          });
          _lastCandidateAt = DateTime.now();
        } on CameraException {
          // Keep the type-price-manually control usable if streaming cannot resume.
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cameraError != null) return _buildUnavailable(context);
    if (!_cameraReady || _cameraController == null) {
      return _buildStarting(context);
    }

    final controller = _cameraController!;
    final currencySymbol = ref.watch(currencySymbolProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        final previewSize = Size(constraints.maxWidth, constraints.maxHeight);
        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: Colors.black, child: CameraPreview(controller)),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) => _focusAt(details, previewSize),
              child: const SizedBox.expand(),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: FractionallySizedBox(
                    widthFactor: PriceScanRegion.normalizedBounds.width,
                    heightFactor: PriceScanRegion.normalizedBounds.height,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.92),
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 12,
              right: 76,
              child: _statusCard(context),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: SafeArea(
                child: IconButton.filledTonal(
                  tooltip: _flashOn ? 'Turn flash off' : 'Turn flash on',
                  onPressed: _toggleFlash,
                  icon: Icon(_flashOn ? Icons.flash_on : Icons.flash_off),
                ),
              ),
            ),
            if (_focusPoint != null)
              Positioned(
                left: (_focusPoint!.dx * previewSize.width - 22)
                    .clamp(0.0, math.max(0.0, previewSize.width - 44))
                    .toDouble(),
                top: (_focusPoint!.dy * previewSize.height - 22)
                    .clamp(0.0, math.max(0.0, previewSize.height - 44))
                    .toDouble(),
                child: IgnorePointer(
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white, width: 2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            if (_candidates.isNotEmpty)
              Positioned(
                left: 12,
                right: 12,
                bottom: 94,
                child: _candidatePanel(context, currencySymbol),
              ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: 54,
                  child: FilledButton.icon(
                    onPressed: () => _openConfirmation(),
                    icon: const Icon(Icons.keyboard_alt_outlined),
                    label: const Text('Type price manually'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStarting(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: Colors.black,
          child: Center(
            child: Text(
              'Starting camera…',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(color: Colors.white),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 14,
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 54,
              child: FilledButton.icon(
                onPressed: () => _openConfirmation(),
                icon: const Icon(Icons.keyboard_alt_outlined),
                label: const Text('Type price manually'),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUnavailable(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.no_photography_outlined,
                size: 64,
                color: colors.primary,
              ),
              const SizedBox(height: 16),
              Text(
                'Scanner unavailable',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text(
                _cameraError ?? 'The camera is unavailable.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton.icon(
                  onPressed: () => _openConfirmation(),
                  icon: const Icon(Icons.keyboard_alt_outlined),
                  label: const Text('Type price manually'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    _cameraError = null;
                    _cameraReady = false;
                  });
                  unawaited(_initializeCamera());
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Try camera again'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusCard(BuildContext context) {
    final message = _showMoveHint
        ? 'Move closer, avoid glare'
        : _candidates.isNotEmpty
        ? 'Choose a price below. Tap refresh to scan another tag.'
        : _candidateCollectionStartedAt != null
        ? 'Hold steady… keeping price choices in place'
        : 'Align one price tag inside the center frame. Tap a detected price to review it.';
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.68),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _candidatePanel(BuildContext context, String currencySymbol) {
    return Material(
      color: Colors.black.withValues(alpha: 0.78),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Detected prices — tap to review',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Scan again',
                  visualDensity: VisualDensity.compact,
                  onPressed: _refreshCandidateBatch,
                  icon: const Icon(Icons.refresh, color: Colors.white),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final candidate in _candidates)
                  Tooltip(
                    message: candidate.isFlagged
                        ? candidate.warningLabel
                        : 'Tap to review this detected price',
                    child: ActionChip(
                      avatar: Icon(
                        candidate.isFlagged
                            ? Icons.warning_amber_rounded
                            : Icons.price_check,
                        size: 18,
                      ),
                      label: Text(
                        '${Money.formatMinorUnits(candidate.priceMinor, symbol: currencySymbol)}'
                        '${candidate.isFlagged ? ' · Check' : ''}',
                      ),
                      onPressed: () =>
                          _openConfirmation(priceMinor: candidate.priceMinor),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CandidateObservation {
  const _CandidateObservation({
    required this.candidate,
    required this.seenCount,
    required this.lastSeenAt,
  });

  final PriceCandidate candidate;
  final int seenCount;
  final DateTime lastSeenAt;
}
