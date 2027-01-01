import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'challenge.dart';
import 'store.dart';

const _bg = Color(0xFF111412);
const _card = Color(0xFF1C211E);
const _line = Color(0xFF343B37);
const _accent = Color(0xFFB8F04A);
const _muted = Color(0xFFA3ADA7);
const _warn = Color(0xFFFFB45C);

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
          onPrimary: _bg,
          surface: _bg,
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
        content: const Text('This clears your checklist. It can\'t be undone.'),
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
        const Text(
          '75 days',
          style: TextStyle(fontSize: 56, fontWeight: FontWeight.w800, height: 1),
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
          child: const Text('Start day 1 today', style: TextStyle(fontSize: 17)),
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
          children: [
            IconButton(
              tooltip: 'Previous day',
              onPressed: day > 1
                  ? () => setState(() => _viewing = day - 1)
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                day == today ? 'Today' : 'Looking back',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted, fontSize: 15),
              ),
            ),
            IconButton(
              tooltip: 'Next day',
              onPressed: day < today
                  ? () => setState(
                      () => _viewing = day + 1 == today ? null : day + 1,
                    )
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              'Day $day',
              style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 10),
            const Text(
              'of $totalDays',
              style: TextStyle(fontSize: 20, color: _muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: count / tasks.length,
            minHeight: 8,
            color: _accent,
            backgroundColor: _line,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          count == tasks.length
              ? 'Day $day is done.'
              : '$count of ${tasks.length} done',
          style: const TextStyle(color: _muted, fontSize: 15),
        ),
        const SizedBox(height: 16),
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
        const SizedBox(height: 28),
        const Text(
          'All 75 days',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        _dayGrid(day, today),
        if (_photos.isNotEmpty) ...[
          const SizedBox(height: 28),
          const Text(
            'Photos',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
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
        color: _card,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          onTap: () =>
              _update(() => _challenge.setDone(day, task.id, !done)),
          leading: Icon(
            done ? Icons.check_circle : Icons.circle_outlined,
            color: done ? _accent : _muted,
            size: 28,
          ),
          title: Text(
            task.title,
            style: TextStyle(fontSize: 17, color: done ? _muted : null),
          ),
          subtitle: Text(task.detail, style: const TextStyle(color: _muted)),
          trailing: isPhoto
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (photo != null)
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
                    IconButton(
                      tooltip: 'Add photo',
                      onPressed: () => _addPhoto(day),
                      icon: const Icon(Icons.photo_camera_outlined),
                    ),
                  ],
                )
              : null,
        ),
      ),
    );
  }

  Widget _dayGrid(int viewing, int today) {
    return GridView.count(
      crossAxisCount: 10,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 5,
      crossAxisSpacing: 5,
      children: [
        for (var d = 1; d <= totalDays; d++)
          GestureDetector(
            onTap: d <= today
                ? () => setState(() => _viewing = d == today ? null : d)
                : null,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _challenge.isComplete(d) ? _accent : _card,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  width: d == viewing ? 2 : 1,
                  color: d == viewing
                      ? Colors.white
                      : d < today && !_challenge.isComplete(d)
                      ? _warn
                      : _line,
                ),
              ),
              child: Text(
                '$d',
                style: TextStyle(
                  fontSize: 12,
                  color: _challenge.isComplete(d)
                      ? _bg
                      : d <= today
                      ? Colors.white
                      : _muted,
                ),
              ),
            ),
          ),
      ],
    );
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
