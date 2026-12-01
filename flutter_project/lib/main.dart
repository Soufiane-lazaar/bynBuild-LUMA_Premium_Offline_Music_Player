import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();
final ctl = Ctl();

void toast(String msg) {
  messengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
}

String titleOf(String path) {
  var name = path.split(Platform.pathSeparator).last;
  final dot = name.lastIndexOf('.');
  if (dot > 0) name = name.substring(0, dot);
  return name;
}

String fmt(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

class Track {
  final String path;
  final String title;
  Track(this.path) : title = titleOf(path);

  int get _h => title.codeUnits.fold(7, (a, b) => (a * 31 + b) & 0x7fffffff);
  Color get c1 => HSVColor.fromAHSV(1, (_h % 360).toDouble(), .55, .9).toColor();
  Color get c2 => HSVColor.fromAHSV(1, ((_h + 70) % 360).toDouble(), .75, .4).toColor();
}

class Ctl extends ChangeNotifier {
  final player = AudioPlayer();
  final tracks = <Track>[];
  final favs = <String>{};
  int index = -1;
  bool shuffle = false;
  int repeat = 0; // 0 إيقاف، 1 تكرار الكل، 2 تكرار أغنية
  double volume = 1;
  SharedPreferences? _p;
  final _rnd = Random();

  Track? get current => (index >= 0 && index < tracks.length) ? tracks[index] : null;

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    for (final path in _p!.getStringList('tracks') ?? <String>[]) {
      if (File(path).existsSync()) tracks.add(Track(path));
    }
    favs.addAll(_p!.getStringList('favs') ?? <String>[]);
    favs.removeWhere((f) => !tracks.any((t) => t.path == f));
    player.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.completed) _onEnd();
      notifyListeners();
    });
    notifyListeners();
  }

  void _save() {
    _p?.setStringList('tracks', tracks.map((t) => t.path).toList());
    _p?.setStringList('favs', favs.toList());
  }

  Future<void> addFiles() async {
    try {
      final r = await FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: true);
      if (r == null) return;
      var added = 0;
      for (final f in r.files) {
        final p = f.path;
        if (p == null) continue;
        if (tracks.any((t) => t.title == titleOf(p))) continue;
        tracks.add(Track(p));
        added++;
      }
      _save();
      notifyListeners();
      toast(added > 0 ? 'تمت إضافة $added أغنية' : 'الأغاني موجودة مسبقًا');
    } catch (e) {
      toast('تعذّر اختيار الملفات');
    }
  }

  Future<void> playAt(int i) async {
    if (i < 0 || i >= tracks.length) return;
    index = i;
    notifyListeners();
    try {
      await player.setFilePath(tracks[i].path);
      player.play();
    } catch (e) {
      toast('تعذّر تشغيل هذا الملف');
    }
  }

  void toggle() {
    if (current == null) {
      if (tracks.isNotEmpty) playAt(0);
      return;
    }
    if (player.playing) {
      player.pause();
    } else {
      if (player.processingState == ProcessingState.completed) player.seek(Duration.zero);
      player.play();
    }
  }

  int _nextIndex() {
    final n = tracks.length;
    if (shuffle && n > 1) {
      int i;
      do {
        i = _rnd.nextInt(n);
      } while (i == index);
      return i;
    }
    return (index + 1) % n;
  }

  void next() {
    if (tracks.isEmpty) return;
    playAt(_nextIndex());
  }

  void prev() {
    if (tracks.isEmpty) return;
    if (player.position > const Duration(seconds: 3)) {
      player.seek(Duration.zero);
      return;
    }
    playAt((index - 1 + tracks.length) % tracks.length);
  }

  void _onEnd() {
    if (tracks.isEmpty) return;
    if (repeat == 2) {
      player.seek(Duration.zero);
      player.play();
    } else if (shuffle || index < tracks.length - 1 || repeat == 1) {
      playAt(_nextIndex());
    } else {
      player.pause();
      player.seek(Duration.zero);
    }
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    notifyListeners();
  }

  void cycleRepeat() {
    repeat = (repeat + 1) % 3;
    notifyListeners();
  }

  void setVolume(double v) {
    volume = v;
    player.setVolume(v);
    notifyListeners();
  }

  void toggleFav(Track t) {
    favs.contains(t.path) ? favs.remove(t.path) : favs.add(t.path);
    _save();
    notifyListeners();
  }

  Future<void> remove(int i) async {
    final t = tracks[i];
    if (i == index) {
      await player.stop();
      index = -1;
    } else if (i < index) {
      index--;
    }
    tracks.removeAt(i);
    favs.remove(t.path);
    try {
      final f = File(t.path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
    _save();
    notifyListeners();
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ctl.init();
  runApp(const MusicApp());
}

class MusicApp extends StatelessWidget {
  const MusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFE5384F);
    return MaterialApp(
      title: 'مشغل الموسيقى',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark),
        scaffoldBackgroundColor: const Color(0xFF111116),
        sliderTheme: SliderThemeData(
          trackHeight: 4,
          activeTrackColor: Colors.white,
          inactiveTrackColor: Colors.white24,
          thumbColor: Colors.white,
          overlayShape: SliderComponentShape.noOverlay,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        ),
      ),
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const HomePage(),
    );
  }
}

class Art extends StatelessWidget {
  final Track? track;
  final double size;
  final double radius;
  const Art({super.key, required this.track, required this.size, this.radius = 14});

  @override
  Widget build(BuildContext context) {
    final t = track;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: t == null ? [Colors.grey.shade700, Colors.grey.shade900] : [t.c1, t.c2],
        ),
      ),
      child: Icon(Icons.music_note_rounded, color: Colors.white.withOpacity(.85), size: size * .45),
    );
  }
}

class PlayBtn extends StatelessWidget {
  final double size;
  final bool filled;
  const PlayBtn({super.key, required this.size, this.filled = true});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<PlayerState>(
      stream: ctl.player.playerStateStream,
      builder: (context, snap) {
        final st = snap.data;
        final loading = st != null &&
            (st.processingState == ProcessingState.loading || st.processingState == ProcessingState.buffering);
        final playing = st?.playing ?? false;
        return GestureDetector(
          onTap: ctl.toggle,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: filled ? Colors.white : Colors.white12,
            ),
            child: loading
                ? Padding(
                    padding: EdgeInsets.all(size * .3),
                    child: CircularProgressIndicator(strokeWidth: 3, color: filled ? Colors.black : Colors.white),
                  )
                : Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: size * .6,
                    color: filled ? Colors.black : Colors.white,
                  ),
          ),
        );
      },
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String query = '';
  bool favOnly = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ctl,
      builder: (context, _) {
        final items = <int>[];
        for (var i = 0; i < ctl.tracks.length; i++) {
          final t = ctl.tracks[i];
          if (favOnly && !ctl.favs.contains(t.path)) continue;
          if (query.isNotEmpty && !t.title.toLowerCase().contains(query.toLowerCase())) continue;
          items.add(i);
        }
        return Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF2A1520), Color(0xFF111116)],
                stops: [0, .45],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('مكتبتي', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
                              Text('${ctl.tracks.length} أغنية',
                                  style: const TextStyle(color: Colors.white54, fontSize: 14)),
                            ],
                          ),
                        ),
                        IconButton.filled(
                          onPressed: ctl.addFiles,
                          tooltip: 'إضافة أغاني',
                          style: IconButton.styleFrom(backgroundColor: const Color(0xFFE5384F)),
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: TextField(
                      onChanged: (v) => setState(() => query = v.trim()),
                      decoration: InputDecoration(
                        hintText: 'ابحث في مكتبتك',
                        prefixIcon: const Icon(Icons.search_rounded),
                        filled: true,
                        fillColor: Colors.white10,
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('الكل'),
                          selected: !favOnly,
                          onSelected: (_) => setState(() => favOnly = false),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('المفضلة'),
                          avatar: const Icon(Icons.star_rounded, size: 18),
                          selected: favOnly,
                          onSelected: (_) => setState(() => favOnly = true),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: items.isEmpty
                        ? _empty()
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                            itemCount: items.length,
                            itemBuilder: (context, k) => _tile(items[k]),
                          ),
                  ),
                  if (ctl.current != null) const MiniPlayer(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _empty() {
    final noTracks = ctl.tracks.isEmpty;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(noTracks ? Icons.library_music_rounded : Icons.search_off_rounded, size: 72, color: Colors.white24),
            const SizedBox(height: 16),
            Text(
              noTracks
                  ? 'مكتبتك فارغة'
                  : favOnly && query.isEmpty
                      ? 'لا توجد أغاني مفضلة بعد'
                      : 'لا توجد نتائج',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            if (noTracks) ...[
              const SizedBox(height: 8),
              const Text('أضف ملفات صوتية من جهازك لتبدأ الاستماع',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white54)),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: ctl.addFiles,
                icon: const Icon(Icons.add_rounded),
                label: const Text('إضافة أغاني'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tile(int i) {
    final t = ctl.tracks[i];
    final isCurrent = i == ctl.index;
    final fav = ctl.favs.contains(t.path);
    return ListTile(
      onTap: () {
        if (isCurrent) {
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NowPlayingPage()));
        } else {
          ctl.playAt(i);
        }
      },
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      tileColor: isCurrent ? Colors.white10 : null,
      leading: Art(track: t, size: 52),
      title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w600, color: isCurrent ? const Color(0xFFFF6B80) : null)),
      subtitle: isCurrent ? const Text('قيد التشغيل', style: TextStyle(color: Colors.white54)) : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: () => ctl.toggleFav(t),
            icon: Icon(fav ? Icons.star_rounded : Icons.star_border_rounded,
                color: fav ? Colors.amber : Colors.white54),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white54),
            onSelected: (_) => ctl.remove(i),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'del', child: Text('حذف من المكتبة')),
            ],
          ),
        ],
      ),
    );
  }
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final t = ctl.current!;
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NowPlayingPage())),
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: const LinearGradient(colors: [Color(0xFFE5384F), Color(0xFF9E1B35)]),
          boxShadow: [BoxShadow(color: const Color(0xFFE5384F).withOpacity(.35), blurRadius: 20)],
        ),
        child: Row(
          children: [
            Art(track: t, size: 48, radius: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ),
            IconButton(onPressed: ctl.next, icon: const Icon(Icons.skip_next_rounded, size: 28)),
            const PlayBtn(size: 44),
          ],
        ),
      ),
    );
  }
}

class SeekBar extends StatefulWidget {
  const SeekBar({super.key});

  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  double? drag;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration?>(
      stream: ctl.player.durationStream,
      builder: (context, dSnap) {
        final total = dSnap.data ?? Duration.zero;
        final max = total.inMilliseconds.toDouble();
        return StreamBuilder<Duration>(
          stream: ctl.player.positionStream,
          builder: (context, pSnap) {
            final pos = pSnap.data ?? Duration.zero;
            final value = (drag ?? pos.inMilliseconds.toDouble()).clamp(0.0, max > 0 ? max : 1.0);
            final shown = Duration(milliseconds: value.round());
            return Column(
              children: [
                Slider(
                  value: max > 0 ? value : 0,
                  max: max > 0 ? max : 1,
                  onChanged: max > 0 ? (v) => setState(() => drag = v) : null,
                  onChangeEnd: (v) {
                    ctl.player.seek(Duration(milliseconds: v.round()));
                    setState(() => drag = null);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(fmt(shown), style: const TextStyle(color: Colors.white60, fontSize: 12)),
                      Text('-${fmt(total - shown)}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class NowPlayingPage extends StatelessWidget {
  const NowPlayingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ctl,
      builder: (context, _) {
        final t = ctl.current;
        if (t == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (Navigator.of(context).canPop()) Navigator.of(context).pop();
          });
          return const Scaffold();
        }
        final fav = ctl.favs.contains(t.path);
        final size = min(MediaQuery.of(context).size.width - 56, MediaQuery.of(context).size.height * .4);
        return Scaffold(
          body: AnimatedContainer(
            duration: const Duration(milliseconds: 500),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [t.c2, const Color(0xFF111116)],
              ),
            ),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: MediaQuery.of(context).size.height - 80),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
                          ),
                          const Expanded(
                            child: Text('قيد التشغيل',
                                textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600)),
                          ),
                          const SizedBox(width: 48),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 40, offset: const Offset(0, 20))],
                        ),
                        child: Art(track: t, size: size, radius: 28),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: Text(t.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                          ),
                          IconButton.filledTonal(
                            onPressed: () => ctl.toggleFav(t),
                            icon: Icon(fav ? Icons.star_rounded : Icons.star_border_rounded,
                                color: fav ? Colors.amber : Colors.white),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const SeekBar(),
                      const SizedBox(height: 8),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              onPressed: ctl.toggleShuffle,
                              tooltip: 'عشوائي',
                              icon: Icon(Icons.shuffle_rounded,
                                  color: ctl.shuffle ? const Color(0xFFFF6B80) : Colors.white60),
                            ),
                            IconButton(
                                onPressed: ctl.prev, iconSize: 42, icon: const Icon(Icons.skip_previous_rounded)),
                            const PlayBtn(size: 72),
                            IconButton(onPressed: ctl.next, iconSize: 42, icon: const Icon(Icons.skip_next_rounded)),
                            IconButton(
                              onPressed: ctl.cycleRepeat,
                              tooltip: 'تكرار',
                              icon: Icon(ctl.repeat == 2 ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                                  color: ctl.repeat == 0 ? Colors.white60 : const Color(0xFFFF6B80)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          children: [
                            const Icon(Icons.volume_down_rounded, color: Colors.white60),
                            Expanded(child: Slider(value: ctl.volume, onChanged: ctl.setVolume)),
                            const Icon(Icons.volume_up_rounded, color: Colors.white60),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
