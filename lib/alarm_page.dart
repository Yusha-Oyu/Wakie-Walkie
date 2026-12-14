import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';

import 'ringing_screen.dart';

class AlarmPage extends StatefulWidget {
  final int? triggeredAlarmId;
  const AlarmPage({super.key, this.triggeredAlarmId});

  @override
  State<AlarmPage> createState() => _AlarmPageState();
}

class AlarmItem {
  TimeOfDay time;
  bool enabled;

  AlarmItem({required this.time, this.enabled = false});
}

class _AlarmPageState extends State<AlarmPage> {
  // ─────────────────────────────────────────────
  // Audio / Pedometer
  // ─────────────────────────────────────────────
  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription<StepCount>? _stepSub;

  // Multiple alarms = multiple timers
  final Map<int, Timer> _alarmTimers = {};

  // Steps / Alarm state
  int _initialSteps = -1;
  int stepsRequired = 5;
  int _stepsSinceAlarm = 0;
  int _rawSteps = 0;
  bool _isRinging = false;

  // Feeds live step counts to the full-screen RingingScreen
  final ValueNotifier<int> _stepsNotifier = ValueNotifier<int>(0);

  // Which alarm is currently ringing (for display/debug)
  int? _ringingAlarmIndex;

  // ─────────────────────────────────────────────
  // Alarm list UI state
  // ─────────────────────────────────────────────
  final List<AlarmItem> _alarms = [
    AlarmItem(time: const TimeOfDay(hour: 5, minute: 0), enabled: true),
    AlarmItem(time: const TimeOfDay(hour: 4, minute: 30), enabled: false),
    AlarmItem(time: const TimeOfDay(hour: 6, minute: 30), enabled: false),
  ];

  // Same palette as HomePage and RingingScreen
  static const Color _bgTop = Color(0xFF1B2433);
  static const Color _bgBottom = Color(0xFF0D1117);
  static const Color _panel = Color(0xFF1A222E);
  static const Color _line = Color(0xFF2A3544);
  static const Color _ink = Color(0xFFE8EDF3);
  static const Color _mute = Color(0xFF93A1B3);
  static const Color _hot = Color(0xFFFF6B4A);

  @override
  void initState() {
    super.initState();
    _initPedometer();

    // Schedule any alarms that start as enabled
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (int i = 0; i < _alarms.length; i++) {
        if (_alarms[i].enabled) {
          _scheduleAlarmForIndex(i, silent: true);
        }
      }
    });
  }

  @override
  void dispose() {
    for (final t in _alarmTimers.values) {
      t.cancel();
    }
    _alarmTimers.clear();

    _stepSub?.cancel();
    _stepsNotifier.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────
  // PEDOMETER + PERMISSION
  // ─────────────────────────────────────────────
  Future<void> _initPedometer() async {
    if (kIsWeb) {
      debugPrint('Pedometer not supported on web');
      return;
    }

    var status = await Permission.activityRecognition.status;
    if (status.isDenied || status.isRestricted || status.isLimited) {
      status = await Permission.activityRecognition.request();
    }

    if (!status.isGranted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Activity recognition permission is required for steps.'),
        ),
      );
      return;
    }

    _stepSub = Pedometer.stepCountStream.listen(
      _onStepCount,
      onError: _onStepError,
      onDone: _onStepDone,
      cancelOnError: false,
    );
  }

  void _onStepCount(StepCount event) {
    final totalSteps = event.steps;

    if (_initialSteps < 0) {
      _initialSteps = totalSteps;
    }

    final diff = totalSteps - _initialSteps;

    setState(() {
      _rawSteps = totalSteps;
      _stepsSinceAlarm = diff < 0 ? 0 : diff;
    });
    if (_isRinging) _stepsNotifier.value = _stepsSinceAlarm;

    if (_isRinging && _stepsSinceAlarm >= stepsRequired) {
      _stopAlarm();
    }
  }

    void _onStepError(Object error)  {
    debugPrint('Step Count Error: $error');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Step sensor error: $error')),
    );
  }

  void _onStepDone() {
    debugPrint('Pedometer stream closed');
  }

  // ─────────────────────────────────────────────
  // Alarm scheduling (MULTIPLE)
  // ─────────────────────────────────────────────
  void _scheduleAlarmForIndex(int index, {bool silent = false}) {
    // Cancel existing timer for this alarm
    _alarmTimers[index]?.cancel();

    final alarmTime = _alarms[index].time;
    final now = DateTime.now();

    var alarmDateTime = DateTime(
      now.year,
      now.month,
      now.day,
      alarmTime.hour,
      alarmTime.minute,
    );

    if (alarmDateTime.isBefore(now)) {
      alarmDateTime = alarmDateTime.add(const Duration(days: 1));
    }

    final duration = alarmDateTime.difference(now);

    _alarmTimers[index] = Timer(duration, () => _onAlarmTriggered(index));

    if (!silent && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Alarm set for ${_formatTime(alarmTime)}')),
      );
    }
  }

  void _cancelAlarmForIndex(int index) {
    _alarmTimers[index]?.cancel();
    _alarmTimers.remove(index);
  }

  // ─────────────────────────────────────────────
  // Alarm sound start/stop
  // ─────────────────────────────────────────────
  Future<void> _startAlarm(int index) async {
    setState(() {
      _isRinging = true;
      _ringingAlarmIndex = index;
      _initialSteps = -1; // reset baseline so steps start counting fresh
      _stepsSinceAlarm = 0;
    });
    _stepsNotifier.value = 0;

    await _audioPlayer.stop();
    await _audioPlayer.setReleaseMode(ReleaseMode.loop);
    await _audioPlayer.play(
      AssetSource('sounds/test.mp3'),
      volume: 1.0,
    );
  }

  Future<void> _stopAlarm() async {
    if (!_isRinging) return;

    await _audioPlayer.stop();

    // RingingScreen shows "Good morning" and closes itself,
    // so there's no dialog to pop here anymore.

    setState(() {
      _isRinging = false;
      _ringingAlarmIndex = null;
      _initialSteps = -1;
      _stepsSinceAlarm = 0;
    });
  }

  Future<void> _onAlarmTriggered(int index) async {
    await _startAlarm(index);
    if (!mounted) return;

    final t = _alarms[index].time;
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final mm = t.minute.toString().padLeft(2, '0');

    // Not awaited, so the alarm still reschedules below while the screen is up.
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => RingingScreen(
          timeLabel: '$h:$mm',
          periodLabel: t.period == DayPeriod.am ? 'am' : 'pm',
          goal: stepsRequired,
          steps: _stepsNotifier,
          onDebugStep: _debugAddStep,
        ),
      ),
    );

    // Reschedule this alarm for the next day automatically (optional but typical)
    if (_alarms[index].enabled) {
      _scheduleAlarmForIndex(index, silent: true);
    }
  }

  // Emulator testing: fake one step (button only shows in debug builds)
  void _debugAddStep() {
    if (!_isRinging) return;
    setState(() => _stepsSinceAlarm++);
    _stepsNotifier.value = _stepsSinceAlarm;
    if (_stepsSinceAlarm >= stepsRequired) _stopAlarm();
  }

  // ─────────────────────────────────────────────
  // UI helpers
  // ─────────────────────────────────────────────
  String _formatTime(TimeOfDay t) {
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final mm = t.minute.toString().padLeft(2, '0');
    final ap = t.period == DayPeriod.am ? 'am' : 'pm';
    return "$h:$mm $ap";
  }

  /// "Next alarm in 7h 12m", or a hint when every alarm is off.
  String _nextAlarmText() {
    final now = DateTime.now();
    Duration? best;
    for (final a in _alarms.where((a) => a.enabled)) {
      var when = DateTime(now.year, now.month, now.day, a.time.hour, a.time.minute);
      if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
      final d = when.difference(now);
      if (best == null || d < best) best = d;
    }
    if (best == null) return 'All alarms are off';
    final h = best.inHours, m = best.inMinutes % 60;
    return h == 0 ? 'Next alarm in ${m}m' : 'Next alarm in ${h}h ${m}m';
  }

  Widget _alarmCard(int i) {
    final alarm = _alarms[i];
    final t = alarm.time;
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final mm = t.minute.toString().padLeft(2, '0');
    final on = alarm.enabled;

    return Material(
      color: _panel,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        // Tap to edit time
        onTap: () async {
          final picked = await showTimePicker(context: context, initialTime: alarm.time);
          if (picked == null) return;
          setState(() => alarm.time = picked);
          if (alarm.enabled) _scheduleAlarmForIndex(i, silent: true);
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 16, 14, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: on ? _hot.withAlpha(90) : _line),
          ),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$h:$mm',
                      style: TextStyle(
                        fontSize: 44,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.5,
                        color: on ? _ink : _mute,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      t.period == DayPeriod.am ? 'am' : 'pm',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: _mute),
                    ),
                  ],
                ),
              ),
              Switch(
                value: on,
                onChanged: (v) => _toggleAlarm(i, v),
                trackColor: WidgetStateProperty.resolveWith(
                  (s) => s.contains(WidgetState.selected) ? _hot : _line,
                ),
                thumbColor: WidgetStateProperty.resolveWith(
                  (s) => s.contains(WidgetState.selected) ? const Color(0xFF1A0D08) : _mute,
                ),
                trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addAlarm() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked == null) return;

    setState(() {
      _alarms.add(AlarmItem(time: picked, enabled: true));
      _alarms.sort((a, b) {
        final am = a.time.hour * 60 + a.time.minute;
        final bm = b.time.hour * 60 + b.time.minute;
        return am.compareTo(bm);
      });
    });

    // Schedule the newly added enabled alarm
    final idx = _alarms.indexWhere(
      (a) => a.time.hour == picked.hour && a.time.minute == picked.minute,
    );
    if (idx != -1) {
      _scheduleAlarmForIndex(idx, silent: true);
    }
  }

  void _toggleAlarm(int index, bool enabled) {
    setState(() => _alarms[index].enabled = enabled);

    if (enabled) {
      _scheduleAlarmForIndex(index, silent: true);
    } else {
      _cancelAlarmForIndex(index);
    }
  }
  Future<void> _editStepGoal() async {
  final controller = TextEditingController(text: '$stepsRequired');
  final result = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Steps to dismiss alarm'),
      content: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        autofocus: true,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, int.tryParse(controller.text)),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  if (result != null && result > 0 && !_isRinging) {
    setState(() => stepsRequired = result);
  }
}

  // ─────────────────────────────────────────────
  // UI
  // ─────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: _ink,
        elevation: 0,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgTop, _bgBottom],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              // Header
              const Text(
                'Alarms',
                style: TextStyle(
                  fontSize: 44,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.5,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(_nextAlarmText(), style: const TextStyle(fontSize: 17, color: _mute)),
              const SizedBox(height: 24),

              // Step goal
              Material(
                color: _panel,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _isRinging ? null : _editStepGoal,
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _line),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: _hot.withAlpha(36),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.directions_walk_rounded, color: _hot, size: 28),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Walk $stepsRequired steps to stop',
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _ink),
                              ),
                              const Text('Your step goal for every alarm',
                                  style: TextStyle(fontSize: 14, color: _mute)),
                            ],
                          ),
                        ),
                        const Text('Change',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _hot)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // Alarm list
              for (int i = 0; i < _alarms.length; i++) ...[
                _alarmCard(i),
                const SizedBox(height: 12),
              ],

              // Add alarm
              OutlinedButton.icon(
                onPressed: _addAlarm,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add alarm'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _hot,
                  minimumSize: const Size.fromHeight(60),
                  side: const BorderSide(color: _line, width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 28),

              // Try the ringing screen right now
              Center(
                child: TextButton.icon(
                  onPressed: _alarms.isEmpty ? null : () => _onAlarmTriggered(0),
                  icon: const Icon(Icons.play_arrow_rounded, color: _mute),
                  label: const Text('Test alarm', style: TextStyle(color: _mute, fontSize: 15)),
                ),
              ),

              // Sensor readout for debugging only
              if (kDebugMode)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Steps: $_stepsSinceAlarm / $stepsRequired   |   Raw: $_rawSteps'
                    '${_ringingAlarmIndex == null ? '' : '   |   Ringing: #$_ringingAlarmIndex'}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _mute, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}