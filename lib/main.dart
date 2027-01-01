import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'challenge.dart';
import 'store.dart';

const _bg = Color(0xFF000000);
const _card = Color(0xFF161618);
const _cardDone = Color(0xFF26080B);
const _line = Color(0xFF38383C);
const _accent = Color(0xFFC0141F); // ring and icons
const _fill = Color(0xFF9E0F18); // behind white text
const _muted = Color(0xFFA8A8AE);
const _warn = Color(0xFFFFB45C);

const _bigFont = 'BarlowCondensed';

const _notePrompt =
    'Make notes of any challenges, insights, or breakthroughs you achieve.';

const _taskIcons = {
  'diet': Icons.restaurant,
  'alcohol': Icons.no_drinks,
  'workout1': Icons.fitness_center,
  'workout2': Icons.directions_run,
  'water': Icons.water_drop,
  'read': Icons.menu_book,
  photoTaskId: Icons.accessibility_new,
};

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String _formatDate(DateTime d) =>
    '${_weekdays[d.weekday - 1]}, ${_months[d.month - 1]} ${d.day}';

const _heading = TextStyle(
  fontFamily: _bigFont,
  fontSize: 26,
  fontWeight: FontWeight.w800,
);

void main() => runApp(const HardTrackerApp());

class HardTrackerApp extends StatelessWidget {
  const HardTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hard Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _accent,
          brightness: Brightness.dark,
          primary: _accent,
          onPrimary: Colors.white,
          surface: _card,
          onSurface: Colors.white,
        ),
        fontFamily: 'Barlow',
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: Colors.white),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _fill,
            foregroundColor: Colors.white,
          ),
        ),
        scaffoldBackgroundColor: _bg,
      ),
      home: const TrackerPage(),
    );
  }
}

class TrackerPage extends StatefulWidget {
  const TrackerPage({super.key});

  @override
  State<TrackerPage> createState() => _TrackerPageState();
}

class _TrackerPageState extends State<TrackerPage> with WidgetsBindingObserver {
  late final Challenge _challenge = Challenge.fromJson(loadState());
  final Map<int, Uint8List> _photos = {};

  /// The day being viewed. Null means "whatever today is".
  int? _viewing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPhotos();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back to the app on a new day refreshes the day number.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(() {});
  }

  Uint8List _decode(String dataUrl) =>
      base64Decode(dataUrl.substring(dataUrl.indexOf(',') + 1));

  Future<void> _loadPhotos() async {
    if (_challenge.start == null) return;
    final last = _challenge.today(DateTime.now());
    for (var day = 1; day <= last; day++) {
      if (!_challenge.isDone(day, photoTaskId)) continue;
      try {
        final data = await getPhoto(_challenge.photoKey(day));
        if (!mounted) return;
        if (data != null) setState(() => _photos[day] = _decode(data));
      } catch (_) {
        return; // Photo storage is unavailable. The checklist still works.
      }
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _update(VoidCallback change) {
    setState(change);
    try {
      saveState(_challenge.toJson());
    } catch (_) {
      _message("Couldn't save. Check that private browsing is off.");
    }
  }

  void _begin() {
    _update(() {
      _challenge.begin(DateTime.now());
      _photos.clear();
      _viewing = null;
    });
  }

  Future<void> _confirmRestart() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start over at day 1?'),
        content: const Text(
          'This clears your checklist and notes. It can\'t be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Start over'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) _begin();
  }

  Future<void> _addPhoto(int day) async {
    try {
      final data = await pickPhoto(_challenge.photoKey(day));
      if (data == null || !mounted) return;
      _update(() {
        _photos[day] = _decode(data);
        _challenge.setDone(day, photoTaskId, true);
      });
    } catch (_) {
      if (mounted) _message("Couldn't add that photo. Try another one.");
    }
  }

  Future<void> _flipPhoto(int day) async {
    try {
      final data = await flipPhoto(_challenge.photoKey(day));
      if (data == null || !mounted) return;
      setState(() => _photos[day] = _decode(data));
    } catch (_) {
      if (mounted) _message("Couldn't flip that photo.");
    }
  }

  void _openPhoto(int day) {
    showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => Dialog(
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Image.memory(_photos[day]!, fit: BoxFit.contain)),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Text('Day $day'),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () async {
                        await _flipPhoto(day);
                        if (context.mounted) refresh(() {});
                      },
                      icon: const Icon(Icons.flip),
                      label: const Text('Flip'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close'),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: _challenge.start == null ? null : _notesBar(),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: _challenge.start == null ? _startView() : _trackerView(),
          ),
        ),
      ),
    );
  }

  Widget _startView() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 48, 20, 32),
      children: [
        const Align(alignment: Alignment.centerLeft, child: Logo(height: 56)),
        const SizedBox(height: 32),
        const Text(
          '75 DAYS',
          style: TextStyle(
            fontFamily: _bigFont,
            fontSize: 92,
            fontWeight: FontWeight.w800,
            height: 1,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Finish every task, every day. Miss one and you go back to day 1.',
          style: TextStyle(fontSize: 17, color: _muted, height: 1.4),
        ),
        const SizedBox(height: 28),
        for (final task in tasks)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.check, color: _accent, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(task.title, style: const TextStyle(fontSize: 17)),
                ),
              ],
            ),
          ),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: _begin,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
          child: const Text(
            'Start day 1 today',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _trackerView() {
    final now = DateTime.now();
    final today = _challenge.today(now);
    final day = (_viewing ?? today).clamp(1, today);
    final missed = _challenge.missedDay(now);
    final count = _challenge.countDone(day);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Flexible(child: Logo(height: 44)),
            OutlinedButton.icon(
              onPressed: () => _openCalendar(day, today),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: _line),
              ),
              icon: const Icon(Icons.calendar_month),
              label: const Text('Calendar'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          _formatDate(_challenge.dateOf(day)),
          textAlign: TextAlign.center,
          style: _heading,
        ),
        if (day != today)
          const Text(
            'Looking back',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 16),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            IconButton(
              tooltip: 'Previous day',
              onPressed: day > 1
                  ? () => setState(() => _viewing = day - 1)
                  : null,
              icon: const Icon(Icons.chevron_left, size: 30),
            ),
            Expanded(
              child: Center(
                child: DayRing(day: day, done: count),
              ),
            ),
            IconButton(
              tooltip: 'Next day',
              onPressed: day < today
                  ? () => setState(
                      () => _viewing = day + 1 == today ? null : day + 1,
                    )
                  : null,
              icon: const Icon(Icons.chevron_right, size: 30),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          count == tasks.length
              ? 'Day $day is done.'
              : '$count of ${tasks.length} done',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: count == tasks.length ? Colors.white : _muted,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 20),
        if (_challenge.finished)
          _notice('You finished all $totalDays days.', _accent, const [])
        else if (missed != null)
          _notice('Day $missed isn\'t finished.', _warn, [
            TextButton(
              onPressed: () => setState(() => _viewing = missed),
              child: Text('Check day $missed'),
            ),
            TextButton(
              onPressed: _confirmRestart,
              child: const Text('Start over'),
            ),
          ]),
        for (final task in tasks) _taskRow(task, day),
        if (_photos.isNotEmpty) ...[
          const SizedBox(height: 28),
          const Text('Photos', style: _heading),
          const SizedBox(height: 12),
          _photoStrip(),
        ],
        const SizedBox(height: 28),
        Center(
          child: TextButton(
            onPressed: _confirmRestart,
            child: const Text(
              'Start over at day 1',
              style: TextStyle(color: _muted),
            ),
          ),
        ),
      ],
    );
  }

  Widget _notice(String text, Color color, List<Widget> actions) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: TextStyle(color: color, fontSize: 16)),
          if (actions.isNotEmpty) Wrap(children: actions),
        ],
      ),
    );
  }

  Widget _taskRow(Task task, int day) {
    final done = _challenge.isDone(day, task.id);
    final isPhoto = task.id == photoTaskId;
    final photo = _photos[day];

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: done ? _cardDone : _card,
        animationDuration: _motion(context, 250),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          onTap: () => _update(() => _challenge.setDone(day, task.id, !done)),
          leading: Icon(
            _taskIcons[task.id],
            color: done ? Colors.white : _muted,
            size: 28,
          ),
          title: Text(
            task.title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(task.detail, style: const TextStyle(color: _muted)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isPhoto && photo != null)
                GestureDetector(
                  onTap: () => _openPhoto(day),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.memory(
                      photo,
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              if (isPhoto)
                IconButton(
                  tooltip: 'Add photo',
                  onPressed: () => _addPhoto(day),
                  icon: const Icon(Icons.photo_camera, color: Colors.white),
                ),
              _Pop(
                on: done,
                from: 0.3,
                child: Icon(
                  done ? Icons.check_circle : Icons.circle_outlined,
                  color: done ? _accent : _muted,
                  size: 32,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Stays at the bottom of the screen while the checklist scrolls.
  Widget _notesBar() {
    final today = _challenge.today(DateTime.now());
    final day = (_viewing ?? today).clamp(1, today);
    final note = _challenge.notes[day];

    return Material(
      color: _card,
      shape: const Border(top: BorderSide(color: _line)),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 4,
              ),
              onTap: () => _editNote(day),
              leading: const Icon(Icons.edit_note, size: 32),
              title: const Text(
                'Notes for the day',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                note ?? _notePrompt,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: note == null ? _muted : Colors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _editNote(int day) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      builder: (context) => Padding(
        // Keeps the box above the keyboard.
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Day $day notes', style: _heading),
            const SizedBox(height: 4),
            const Text(
              _notePrompt,
              style: TextStyle(color: _muted, fontSize: 16),
            ),
            const SizedBox(height: 16),
            TextFormField(
              initialValue: _challenge.notes[day],
              autofocus: true,
              minLines: 5,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: 17),
              decoration: const InputDecoration(
                filled: true,
                fillColor: _bg,
                hintText: 'Write here',
                border: OutlineInputBorder(),
              ),
              // Saves as you type.
              onChanged: (text) => _update(() => _challenge.setNote(day, text)),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: const Text('Done', style: TextStyle(fontSize: 18)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCalendar(int viewing, int today) async {
    final picked = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) =>
            CalendarPage(challenge: _challenge, viewing: viewing, today: today),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _viewing = picked == today ? null : picked);
  }

  Widget _photoStrip() {
    final days = _photos.keys.toList()..sort();
    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => GestureDetector(
          onTap: () => _openPhoto(days[i]),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(
                  _photos[days[i]]!,
                  width: 92,
                  height: 120,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 4),
              Text('Day ${days[i]}', style: const TextStyle(color: _muted)),
            ],
          ),
        ),
      ),
    );
  }
}

/// All 75 days. Tapping one goes back to the checklist for that day.
class CalendarPage extends StatelessWidget {
  const CalendarPage({
    super.key,
    required this.challenge,
    required this.viewing,
    required this.today,
  });

  final Challenge challenge;
  final int viewing;
  final int today;

  @override
  Widget build(BuildContext context) {
    var finished = 0;
    for (var d = 1; d <= totalDays; d++) {
      if (challenge.isComplete(d)) finished++;
    }
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _bg,
        title: const Text('Calendar', style: _heading),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Text(
                  '$finished of $totalDays days done',
                  style: const TextStyle(fontSize: 18, color: _muted),
                ),
                const SizedBox(height: 16),
                GridView.count(
                  crossAxisCount: 7,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  children: [
                    for (var d = 1; d <= totalDays; d++) _cell(context, d),
                  ],
                ),
                const SizedBox(height: 20),
                const Wrap(
                  spacing: 20,
                  runSpacing: 8,
                  children: [
                    _Key(fill: _fill, border: _fill, label: 'Done'),
                    _Key(fill: _card, border: _warn, label: 'Not finished'),
                    _Key(fill: _card, border: Colors.white, label: 'Viewing'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, int d) {
    final complete = challenge.isComplete(d);
    final missed = d < today && !complete;
    return Material(
      color: complete ? _fill : _card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          width: d == viewing ? 2.5 : 1.5,
          color: d == viewing
              ? Colors.white
              : missed
              ? _warn
              : complete
              ? _fill
              : _card,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: d <= today ? () => Navigator.pop(context, d) : null,
        child: Center(
          child: Text(
            '$d',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: d <= today ? Colors.white : _muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.fill, required this.border, required this.label});

  final Color fill;
  final Color border;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(color: border, width: 1.5),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(color: _muted)),
      ],
    );
  }
}

/// A red hexagon with a check breaking out of it, next to the app's name.
class Logo extends StatelessWidget {
  const Logo({super.key, required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Hard Tracker',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
              size: Size.square(height),
              painter: const _LogoPainter(),
            ),
            SizedBox(width: height * 0.22),
            Text(
              'HARD\nTRACKER',
              style: TextStyle(
                fontFamily: _bigFont,
                fontSize: height * 0.54,
                height: 0.88,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  Path _path(List<Offset> points, double s, {bool close = true}) =>
      Path()..addPolygon([for (final p in points) p * s], close);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    const hexagon = [
      Offset(0.48, 0.02),
      Offset(0.90, 0.26),
      Offset(0.90, 0.74),
      Offset(0.48, 0.98),
      Offset(0.06, 0.74),
      Offset(0.06, 0.26),
    ];
    const lowerHalf = [
      Offset(0.90, 0.26),
      Offset(0.90, 0.74),
      Offset(0.48, 0.98),
      Offset(0.06, 0.74),
    ];
    const check = [Offset(0.27, 0.50), Offset(0.45, 0.68), Offset(0.96, 0.16)];

    canvas.drawPath(_path(hexagon, s), Paint()..color = _accent);
    canvas.drawPath(
      _path(lowerHalf, s),
      Paint()..color = const Color(0xFF7D0A12),
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.miter;
    final line = _path(check, s, close: false);
    canvas.drawPath(
      line,
      stroke
        ..color = _bg
        ..strokeWidth = s * 0.25,
    );
    canvas.drawPath(
      line,
      stroke
        ..color = Colors.white
        ..strokeWidth = s * 0.14,
    );
  }

  @override
  bool shouldRepaint(_LogoPainter old) => false;
}

/// Animation length, or none if the phone is set to reduce motion.
Duration _motion(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

/// Bounces its child when [on] becomes true.
class _Pop extends StatelessWidget {
  const _Pop({required this.on, required this.from, required this.child});

  final bool on;
  final double from;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(on),
      tween: Tween(begin: on ? from : 1, end: 1),
      duration: _motion(context, 650),
      curve: Curves.elasticOut,
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: child,
    );
  }
}

/// The big ring: one segment per task, with the day number inside.
class DayRing extends StatelessWidget {
  const DayRing({super.key, required this.day, required this.done});

  final int day;
  final int done;

  @override
  Widget build(BuildContext context) {
    return _Pop(
      on: done == tasks.length,
      from: 0.85,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: done.toDouble()),
        duration: _motion(context, 450),
        curve: Curves.easeOutCubic,
        builder: (_, value, child) => CustomPaint(
          painter: _RingPainter(value, tasks.length),
          child: child,
        ),
        child: SizedBox.square(
          dimension: 232,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'DAY',
                style: TextStyle(
                  fontFamily: _bigFont,
                  fontSize: 26,
                  height: 1,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '$day',
                style: const TextStyle(
                  fontFamily: _bigFont,
                  fontSize: 104,
                  height: 0.95,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Text(
                'of $totalDays',
                style: TextStyle(fontSize: 18, color: _muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value, this.segments);

  final double value;
  final int segments;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 16.0;
    const gap = 0.16;
    final rect = (Offset.zero & size).deflate(width / 2);
    final step = 2 * math.pi / segments;
    final sweep = step - gap;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;

    for (var i = 0; i < segments; i++) {
      final start = -math.pi / 2 + i * step + gap / 2;
      canvas.drawArc(rect, start, sweep, false, paint..color = _line);
      final filled = (value - i).clamp(0.0, 1.0);
      if (filled > 0) {
        canvas.drawArc(
          rect,
          start,
          sweep * filled,
          false,
          paint..color = _accent,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.segments != segments;
}
