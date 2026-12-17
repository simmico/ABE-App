import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../domain/models/appointment_lock_models.dart';
import '../../domain/services/appointment_start_lock_service.dart';

/// Appointment Start Security Lock screen for Nail Technicians.
///
/// Enforces the two-factor start invariant:
/// 1. Device Biometric / Selfie verification (`local_auth` adapter), AND
/// 2. Client's randomised 4-digit booking PIN (rate-limited to 5 failed attempts,
///    then locked for 15 minutes with Support/Admin alert).
class TechStartAppointmentScreen extends StatefulWidget {
  const TechStartAppointmentScreen({
    super.key,
    required this.bookingId,
    required this.techId,
    required this.clientName,
    required this.lookTitle,
    required this.venueName,
    required this.priceZar,
    required this.durationMinutes,
    required this.lockService,
    this.requireBiometric = true,
    this.onSelfieFallback,
    this.onAppointmentStarted,
    this.onBack,
  });

  final String bookingId;
  final String techId;
  final String clientName;
  final String lookTitle;
  final String venueName;
  final int priceZar;
  final int durationMinutes;
  final AppointmentStartLockService lockService;
  final bool requireBiometric;
  final Future<bool> Function({
    required String techId,
    required String reason,
  })? onSelfieFallback;
  final void Function(AppointmentStartOutcome outcome)? onAppointmentStarted;
  final VoidCallback? onBack;

  @override
  State<TechStartAppointmentScreen> createState() =>
      _TechStartAppointmentScreenState();
}

class _TechStartAppointmentScreenState
    extends State<TechStartAppointmentScreen> {
  String _enteredPin = '';
  bool _isVerifyingBiometric = false;
  bool _isSubmittingPin = false;
  late TechBookingLockStatus _status;
  AppointmentStartOutcome? _lastOutcome;
  String? _biometricError;
  Timer? _lockoutTimer;
  Duration _lockoutRemaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
    _syncLockoutTimer();
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    super.dispose();
  }

  void _refreshStatus() {
    _status = widget.lockService.getTechLockStatus(
      bookingId: widget.bookingId,
      techId: widget.techId,
    );
  }

  void _syncLockoutTimer() {
    final lockedUntil = _status.lockedUntilUtc ?? _lastOutcome?.lockedUntilUtc;
    if (!_status.isLocked || lockedUntil == null) {
      _lockoutTimer?.cancel();
      _lockoutTimer = null;
      _lockoutRemaining = Duration.zero;
      return;
    }
    final remaining = lockedUntil.difference(DateTime.now().toUtc());
    if (remaining <= Duration.zero) {
      _lockoutTimer?.cancel();
      _lockoutTimer = null;
      _lockoutRemaining = Duration.zero;
      _refreshStatus();
      return;
    }
    _lockoutRemaining = remaining;
    _lockoutTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final nextRemaining = lockedUntil.difference(DateTime.now().toUtc());
      if (nextRemaining <= Duration.zero) {
        _lockoutTimer?.cancel();
        _lockoutTimer = null;
        setState(() {
          _lockoutRemaining = Duration.zero;
          _refreshStatus();
          if (!_status.isLocked && _lastOutcome?.isLocked == true) {
            _lastOutcome = null;
          }
        });
      } else {
        setState(() {
          _lockoutRemaining = nextRemaining;
        });
      }
    });
  }

  static String _formatCountdown(Duration duration) {
    final totalSeconds = duration.inSeconds.clamp(0, 3600);
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  static String _friendlyStartLockError(
    Object error, {
    required String fallback,
  }) {
    final raw = error.toString().toLowerCase();
    if (raw.contains('access denied') || raw.contains('assigned technician')) {
      return 'Only the assigned nail artist for this booking can verify and start it.';
    }
    if (raw.contains('no pin record')) {
      return 'Booking verification details are still syncing. Please refresh and try again.';
    }
    if (raw.contains('permission') || raw.contains('unauthenticated')) {
      return 'Please sign in again before verifying this appointment.';
    }
    if (raw.contains('network') ||
        raw.contains('unavailable') ||
        raw.contains('socket')) {
      return 'Connection issue while checking verification. Please check your signal and try again.';
    }
    return fallback;
  }

  Future<void> _handleBiometricCheck() async {
    setState(() {
      _isVerifyingBiometric = true;
      _biometricError = null;
    });

    try {
      final passed = await widget.lockService.verifyTechBiometric(
        bookingId: widget.bookingId,
        techId: widget.techId,
      );

      if (!mounted) return;
      setState(() {
        _refreshStatus();
        if (!passed) {
          _biometricError =
              'Biometric check did not pass. Please verify FaceID, fingerprint, or selfie again.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _biometricError = _friendlyStartLockError(
          e,
          fallback:
              'Biometric check could not be completed. Please try again or use Live Selfie (Gloves Mode).',
        );
      });
    } finally {
      if (mounted) {
        setState(() {
          _isVerifyingBiometric = false;
        });
      }
    }
  }

  Future<void> _handleSelfieFallback() async {
    setState(() {
      _isVerifyingBiometric = true;
      _biometricError = null;
    });

    try {
      final passed = await widget.lockService.verifyTechSelfieFallback(
        bookingId: widget.bookingId,
        techId: widget.techId,
        selfieRunner: widget.onSelfieFallback,
      );

      if (!mounted) return;
      setState(() {
        _refreshStatus();
        if (!passed) {
          _biometricError =
              'Live selfie verification was cancelled or did not complete. Please try again.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _biometricError = _friendlyStartLockError(
          e,
          fallback:
              'Live selfie verification could not be completed. Please try again.',
        );
      });
    } finally {
      if (mounted) {
        setState(() {
          _isVerifyingBiometric = false;
        });
      }
    }
  }

  void _appendDigit(String digit) {
    final bool biometricReady = !widget.requireBiometric || _status.biometricVerified;
    if (_status.isLocked ||
        !biometricReady ||
        _status.pinVerified ||
        _isSubmittingPin) {
      return;
    }
    if (_enteredPin.length >= 4) return;
    setState(() {
      _enteredPin += digit;
    });
  }

  void _backspaceDigit() {
    if (_enteredPin.isEmpty ||
        _status.isLocked ||
        _status.pinVerified ||
        _isSubmittingPin) {
      return;
    }
    setState(() {
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
    });
  }

  void _clearPin() {
    if (_status.isLocked || _status.pinVerified || _isSubmittingPin) return;
    setState(() {
      _enteredPin = '';
    });
  }

  Future<void> _submitPin() async {
    if (_isSubmittingPin) return;
    setState(() {
      _isSubmittingPin = true;
    });

    try {
      final outcome =
          await widget.lockService.submitPinAndStartAppointmentAsync(
        bookingId: widget.bookingId,
        techId: widget.techId,
        enteredPin: _enteredPin,
        requireBiometric: widget.requireBiometric,
      );

      if (!mounted) return;
      setState(() {
        _lastOutcome = outcome;
        _refreshStatus();
        _syncLockoutTimer();
        if (!outcome.success) {
          _enteredPin = '';
        }
      });

      if (outcome.success) {
        widget.onAppointmentStarted?.call(outcome);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _lastOutcome = AppointmentStartOutcome(
          success: false,
          bookingStatus: widget.lockService.statusForBooking(widget.bookingId),
          message: _friendlyStartLockError(
            e,
            fallback: 'Could not verify the client PIN right now. Please try again.',
          ),
          remainingAttempts: _status.remainingAttempts,
          isLocked: _status.isLocked,
        );
        _enteredPin = '';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmittingPin = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bool biometricReady =
        !widget.requireBiometric || _status.biometricVerified;
    final canTypePin =
        biometricReady && !_status.isLocked && !_status.pinVerified;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        leading: widget.onBack != null
            ? IconButton(
                key: const Key('start_appointment_back_button'),
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.onBack,
              )
            : null,
        title: const Text('Start Appointment'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: <Widget>[
            _buildBookingSummaryCard(textTheme),
            const SizedBox(height: 16),
            if (widget.requireBiometric) ...<Widget>[
              _buildBiometricStepCard(textTheme),
              const SizedBox(height: 16),
            ],
            _buildPinLockCard(textTheme, canTypePin),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingSummaryCard(TextTheme textTheme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: BrandConfig.blushSoft,
                  borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
                ),
                child: Text(
                  'Booked Look',
                  style: textTheme.labelMedium?.copyWith(
                    color: BrandConfig.roseDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                'R${widget.priceZar} • ${BrandConfig.formatDuration(widget.durationMinutes)}',
                style: textTheme.labelLarge?.copyWith(
                  color: BrandConfig.espresso,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            widget.lookTitle,
            style: textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Client: ${widget.clientName} • ${widget.venueName}',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildBiometricStepCard(TextTheme textTheme) {
    final verified = _status.biometricVerified;

    return Container(
      key: const Key('biometric_step_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(
          color: verified ? BrandConfig.sageSuccess : BrandConfig.borderWarm,
          width: verified ? 1.4 : 1,
        ),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                verified
                    ? Icons.verified_user_rounded
                    : Icons.fingerprint_rounded,
                color: verified
                    ? BrandConfig.sageSuccess
                    : BrandConfig.rosePrimary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Step 1: Biometric Verification',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: verified
                      ? BrandConfig.sageSoft
                      : BrandConfig.blushSoft,
                  borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
                ),
                child: Text(
                  verified ? 'Verified' : 'Required',
                  style: textTheme.labelMedium?.copyWith(
                    color: BrandConfig.espresso,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            verified
                ? 'Technician identity confirmed for this venue booking.'
                : 'Confirm your identity with FaceID, fingerprint, or live selfie before entering the client PIN.',
            style: textTheme.bodyMedium,
          ),
          if (_biometricError != null) ...<Widget>[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                _biometricError!,
                style: textTheme.bodySmall?.copyWith(
                  color: BrandConfig.errorTerracotta,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (!verified) ...<Widget>[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: const Key('start_biometric_button'),
                onPressed: _isVerifyingBiometric ? null : _handleBiometricCheck,
                icon: const Icon(Icons.fingerprint_rounded),
                label: Text(
                  _isVerifyingBiometric
                      ? 'Verifying Identity...'
                      : 'Verify Biometric / Selfie',
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const Key('start_selfie_fallback_button'),
                onPressed:
                    _isVerifyingBiometric ? null : _handleSelfieFallback,
                icon: const Icon(Icons.face_retouching_natural_rounded),
                label: const Text('Use Live Selfie (Gloves Mode)'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPinLockCard(TextTheme textTheme, bool canTypePin) {
    final isLocked = _status.isLocked;
    final pinVerified = _status.pinVerified;

    return Container(
      key: const Key('pin_step_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(
          color: pinVerified
              ? BrandConfig.sageSuccess
              : isLocked
                  ? BrandConfig.errorTerracotta
                  : BrandConfig.borderWarm,
        ),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                pinVerified
                    ? Icons.lock_open_rounded
                    : Icons.pin_outlined,
                color: pinVerified
                    ? BrandConfig.sageSuccess
                    : isLocked
                        ? BrandConfig.errorTerracotta
                        : BrandConfig.espresso,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.requireBiometric
                      ? 'Step 2: Client Session PIN'
                      : 'Enter Client Session PIN',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Ask the client for the 4-digit Session PIN shown on their booking screen.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          Semantics(
            label: pinVerified
                ? '4-digit client PIN verified'
                : '${_enteredPin.length} of 4 PIN digits entered',
            child: ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List<Widget>.generate(4, (index) {
                  final hasDigit = index < _enteredPin.length;
                  final char = pinVerified
                      ? '✓'
                      : hasDigit
                          ? _enteredPin[index]
                          : '';
                  return Container(
                    key: Key('pin_box_$index'),
                    width: 56,
                    height: 62,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: pinVerified
                          ? BrandConfig.sageSoft
                          : hasDigit
                              ? BrandConfig.blushSoft
                              : BrandConfig.bgCream,
                      borderRadius:
                          BorderRadius.circular(BrandConfig.inputRadius),
                      border: Border.all(
                        color: pinVerified
                            ? BrandConfig.sageSuccess
                            : hasDigit
                                ? BrandConfig.rosePrimary
                                : BrandConfig.borderWarm,
                        width: 1.4,
                      ),
                    ),
                    child: Text(
                      char,
                      style: textTheme.displaySmall?.copyWith(
                        fontFamily: BrandConfig.bodyFontFamily,
                        fontWeight: FontWeight.w700,
                        color: BrandConfig.espresso,
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (isLocked)
            Semantics(
              liveRegion: true,
              child: Container(
                key: const Key('pin_lockout_banner'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: BrandConfig.errorSoft,
                  borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
                  border: Border.all(color: BrandConfig.errorTerracotta),
                ),
                child: Text(
                  _lockoutRemaining > Duration.zero
                      ? 'PIN entry is locked for ${_formatCountdown(_lockoutRemaining)} after 5 failed attempts. Support and Admin have been notified.'
                      : 'PIN entry is locked for 15 minutes after 5 failed attempts. Support and Admin have been notified.',
                  style: textTheme.bodySmall?.copyWith(
                    color: BrandConfig.espresso,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            )
          else if (_lastOutcome != null)
            Semantics(
              liveRegion: true,
              child: Container(
                key: const Key('pin_outcome_banner'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _lastOutcome!.success
                      ? BrandConfig.sageSoft
                      : BrandConfig.blushSoft,
                  borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
                  border: Border.all(
                    color: _lastOutcome!.success
                        ? BrandConfig.sageSuccess
                        : BrandConfig.rosePrimary,
                  ),
                ),
                child: Text(
                  _lastOutcome!.message,
                  style: textTheme.bodySmall?.copyWith(
                    color: BrandConfig.espresso,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            )
          else
            Text(
              'Attempts remaining before 15-minute lockout: ${_status.remainingAttempts} of ${_status.maxAttempts}',
              style: textTheme.bodySmall?.copyWith(
                color: BrandConfig.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          const SizedBox(height: 14),
          _buildNumericKeypad(canTypePin),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              key: const Key('start_appointment_submit_button'),
              onPressed: canTypePin && _enteredPin.length == 4 && !_isSubmittingPin
                  ? _submitPin
                  : null,
              child: Text(
                pinVerified
                    ? 'Appointment In Progress'
                    : _isSubmittingPin
                        ? 'Verifying PIN...'
                        : 'Verify PIN & Start Appointment',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNumericKeypad(bool enabled) {
    Widget digitButton(String digit) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: OutlinedButton(
            key: Key('pin_digit_$digit'),
            onPressed: enabled ? () => _appendDigit(digit) : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 52),
              backgroundColor: BrandConfig.bgCream,
            ),
            child: Text(
              digit,
              style: const TextStyle(
                fontFamily: BrandConfig.bodyFontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            digitButton('1'),
            digitButton('2'),
            digitButton('3'),
          ],
        ),
        Row(
          children: <Widget>[
            digitButton('4'),
            digitButton('5'),
            digitButton('6'),
          ],
        ),
        Row(
          children: <Widget>[
            digitButton('7'),
            digitButton('8'),
            digitButton('9'),
          ],
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: OutlinedButton(
                  key: const Key('pin_clear_button'),
                  onPressed: enabled ? _clearPin : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 52),
                    backgroundColor: BrandConfig.bgCream,
                  ),
                  child: const Text('Clear'),
                ),
              ),
            ),
            digitButton('0'),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Semantics(
                  label: 'Delete digit',
                  button: true,
                  excludeSemantics: true,
                  child: OutlinedButton(
                    key: const Key('pin_backspace_button'),
                    onPressed: enabled ? _backspaceDigit : null,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 52),
                      backgroundColor: BrandConfig.bgCream,
                    ),
                    child: const Icon(Icons.backspace_outlined, size: 18),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
