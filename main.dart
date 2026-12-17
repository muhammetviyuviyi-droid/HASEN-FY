import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';

// developer.jamendo.com adresinden ücretsiz aldığın client_id'yi buraya yaz.
const String kClientId = '07289047';

void main() => runApp(const MuzikApp());

class MuzikApp extends StatelessWidget {
  const MuzikApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Müzik',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF121212),
        colorScheme: const ColorScheme.dark(primary: Color(0xFF1DB954)),
      ),
      home: const HomePage(),
    );
  }
}

class Track {
  final String id;
  final String name;
  final String artist;
  final String image;
  final String audioUrl;

  Track({
    required this.id,
    required this.name,
    required this.artist,
    required this.image,
    required this.audioUrl,
  });

  factory Track.fromJson(Map<String, dynamic> j) => Track(
        id: j['id'].toString(),
        name: j['name'] ?? '',
        artist: j['artist_name'] ?? '',
        image: j['image'] ?? '',
        audioUrl: j['audio'] ?? '',
      );
}

class Api {
  static Future<List<Track>> fetch({String? query}) async {
    final params = <String, String>{
      'client_id': kClientId,
      'format': 'json',
      'limit': '40',
      'audioformat': 'mp32',
      'imagesize': '200',
      if (query != null && query.isNotEmpty)
        'search': query
      else
        'order': 'popularity_week',
    };
    final uri = Uri.https('api.jamendo.com', '/v3.0/tracks/', params);
    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception('Sunucu hatası: ${res.statusCode}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return (data['results'] as List)
        .map((e) => Track.fromJson(e as Map<String, dynamic>))
        .where((t) => t.audioUrl.isNotEmpty)
        .toList();
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _player = AudioPlayer();
  final _search = TextEditingController();
  List<Track> _tracks = [];
  int _index = -1;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _player.processingStateStream.listen((s) {
      if (s == ProcessingState.completed) _next();
    });
  }

  @override
  void dispose() {
    _player.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load([String? q]) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final t = await Api.fetch(query: q);
      if (!mounted) return;
      setState(() {
        _tracks = t;
        _index = -1;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error =
          'Şarkılar yüklenemedi. İnternet bağlantını ve client_id değerini kontrol et.');
    }
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _play(int i) async {
    if (i < 0 || i >= _tracks.length) return;
    setState(() => _index = i);
    try {
      await _player.setUrl(_tracks[i].audioUrl);
      _player.play();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Şarkı çalınamadı.')),
      );
    }
  }

  void _next() {
    if (_index + 1 < _tracks.length) _play(_index + 1);
  }

  void _prev() {
    if (_index > 0) _play(_index - 1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Müzik',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) => _load(v.trim()),
              decoration: InputDecoration(
                hintText: 'Şarkı veya sanatçı ara',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(child: _buildList()),
        ],
      ),
      bottomNavigationBar: _index >= 0 ? _buildPlayer() : null,
    );
  }

  Widget _buildList() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      );
    }
    if (_tracks.isEmpty) return const Center(child: Text('Sonuç bulunamadı.'));
    return ListView.builder(
      itemCount: _tracks.length,
      itemBuilder: (context, i) {
        final t = _tracks[i];
        final selected = i == _index;
        return ListTile(
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.network(
              t.image,
              width: 52,
              height: 52,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.music_note, size: 52),
            ),
          ),
          title: Text(
            t.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? const Color(0xFF1DB954) : null,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: () => _play(i),
        );
      },
    );
  }

  Widget _buildPlayer() {
    final t = _tracks[_index];
    return Container(
      color: const Color(0xFF181818),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.network(
                    t.image,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.music_note, size: 48),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text(t.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
                IconButton(
                    icon: const Icon(Icons.skip_previous), onPressed: _prev),
                StreamBuilder<PlayerState>(
                  stream: _player.playerStateStream,
                  builder: (context, snap) {
                    final playing = snap.data?.playing ?? false;
                    return IconButton(
                      iconSize: 40,
                      icon: Icon(playing
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_filled),
                      onPressed: playing ? _player.pause : _player.play,
                    );
                  },
                ),
                IconButton(icon: const Icon(Icons.skip_next), onPressed: _next),
              ],
            ),
            StreamBuilder<Duration?>(
              stream: _player.durationStream,
              builder: (context, dsnap) {
                final total = dsnap.data ?? Duration.zero;
                return StreamBuilder<Duration>(
                  stream: _player.positionStream,
                  builder: (context, psnap) {
                    final pos = psnap.data ?? Duration.zero;
                    final max = total.inMilliseconds > 0
                        ? total.inMilliseconds.toDouble()
                        : 1.0;
                    final val =
                        pos.inMilliseconds.toDouble().clamp(0.0, max).toDouble();
                    return Slider(
                      value: val,
                      max: max,
                      onChanged: (v) =>
                          _player.seek(Duration(milliseconds: v.toInt())),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
