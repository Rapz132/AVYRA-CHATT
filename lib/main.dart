import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';

const kGreen = Color(0xFF008069);
const kAccent = Color(0xFF00A884);

// ---------- notifikasi push (Firebase) ----------
const _fbApiKey = String.fromEnvironment('FB_API_KEY');
const _fbAppId = String.fromEnvironment('FB_APP_ID');
const _fbSenderId = String.fromEnvironment('FB_SENDER_ID');
const _fbProjectId = String.fromEnvironment('FB_PROJECT_ID');

bool pushEnabled = false;
bool _tokenListenerAdded = false;

Future<void> initPush() async {
  if (_fbApiKey.isEmpty || _fbAppId.isEmpty) return;
  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: _fbApiKey,
        appId: _fbAppId,
        messagingSenderId: _fbSenderId,
        projectId: _fbProjectId,
      ),
    );
    pushEnabled = true;
  } catch (_) {}
}

Future<void> registerPush() async {
  if (!pushEnabled) return;
  try {
    final fm = FirebaseMessaging.instance;
    await fm.requestPermission();
    final token = await fm.getToken();
    if (token != null) {
      await supabase.rpc('register_device', params: {'p_token': token});
    }
    if (!_tokenListenerAdded) {
      _tokenListenerAdded = true;
      fm.onTokenRefresh.listen((t) {
        supabase.rpc('register_device', params: {'p_token': t});
      });
    }
  } catch (_) {}
}

Future<void> logout() async {
  try {
    if (pushEnabled) await FirebaseMessaging.instance.deleteToken();
  } catch (_) {}
  await supabase.auth.signOut();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: Config.supabaseUrl,
    anonKey: Config.supabaseAnonKey,
  );
  await initPush();
  runApp(const AvyraApp());
}

bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

// ---------- helper waktu ----------
DateTime msgTime(Map<String, dynamic> m) =>
    DateTime.tryParse('${m['created_at']}')?.toLocal() ?? DateTime.now();

String hm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

int _daysAgo(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return today.difference(DateTime(d.year, d.month, d.day)).inDays;
}

String dayLabel(DateTime d) {
  final diff = _daysAgo(d);
  if (diff == 0) return 'Hari ini';
  if (diff == 1) return 'Kemarin';
  return '${d.day}/${d.month}/${d.year}';
}

String listTime(DateTime d) {
  final diff = _daysAgo(d);
  if (diff == 0) return hm(d);
  if (diff == 1) return 'Kemarin';
  return '${d.day}/${d.month}/${d.year % 100}';
}

// ---------- app ----------
class AvyraApp extends StatelessWidget {
  const AvyraApp({super.key});

  @override
  Widget build(BuildContext context) {
    final light = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
          seedColor: kGreen, brightness: Brightness.light),
      scaffoldBackgroundColor: Colors.white,
      appBarTheme: const AppBarTheme(
        backgroundColor: kGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      snackBarTheme:
          const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
    final dark = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
          seedColor: kAccent, brightness: Brightness.dark),
      scaffoldBackgroundColor: const Color(0xFF111B21),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF202C33),
        foregroundColor: Colors.white,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      snackBarTheme:
          const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );

    return MaterialApp(
      title: 'AVYRA',
      debugShowCheckedModeBanner: false,
      theme: light,
      darkTheme: dark,
      themeMode: ThemeMode.system,
      home: StreamBuilder<AuthState>(
        stream: supabase.auth.onAuthStateChange,
        builder: (context, _) => supabase.auth.currentSession == null
            ? const LoginScreen()
            : const HomeScreen(),
      ),
    );
  }
}

// ---------- avatar ----------
class Avatar extends StatelessWidget {
  final String name;
  final double radius;
  const Avatar({super.key, required this.name, this.radius = 24});

  static const _palette = [
    Color(0xFF00A884),
    Color(0xFF5E35B1),
    Color(0xFFE91E63),
    Color(0xFFFF7043),
    Color(0xFF1E88E5),
    Color(0xFF8D6E63),
    Color(0xFF43A047),
    Color(0xFFD81B60),
  ];

  @override
  Widget build(BuildContext context) {
    final color = _palette[name.hashCode.abs() % _palette.length];
    return CircleAvatar(
      radius: radius,
      backgroundColor: color,
      child: Text(
        name.isEmpty ? '?' : name[0].toUpperCase(),
        style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: radius * 0.85),
      ),
    );
  }
}

// ---------- login ----------
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _username = TextEditingController();
  bool _isSignUp = false;
  bool _loading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _username.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final pass = _password.text;
    final name = _username.text.trim();
    if (email.isEmpty || pass.isEmpty || (_isSignUp && name.isEmpty)) {
      _toast('Lengkapi semua kolom dulu ya');
      return;
    }
    if (_isSignUp && pass.length < 6) {
      _toast('Password minimal 6 karakter');
      return;
    }
    setState(() => _loading = true);
    try {
      if (_isSignUp) {
        final res = await supabase.auth.signUp(
          email: email,
          password: pass,
          data: {'username': name},
        );
        if (res.session == null) {
          _toast('Akun dibuat. Cek email untuk konfirmasi, lalu masuk.');
        }
      } else {
        await supabase.auth.signInWithPassword(email: email, password: pass);
      }
    } on AuthException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast('Gagal: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final fill = dark ? const Color(0xFF2A3942) : const Color(0xFFF0F2F5);

    InputDecoration deco(String label, IconData icon, {Widget? suffix}) {
      return InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        suffixIcon: suffix,
        filled: true,
        fillColor: fill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      );
    }

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? const [Color(0xFF0B3D36), Color(0xFF111B21)]
                : const [kGreen, kAccent],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black26,
                            blurRadius: 16,
                            offset: Offset(0, 6)),
                      ],
                    ),
                    child: const Icon(Icons.chat_bubble_rounded,
                        size: 42, color: kGreen),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'AVYRA',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text('Ngobrol cepat, realtime',
                      style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: dark ? const Color(0xFF1F2C34) : Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: const [
                        BoxShadow(
                            color: Colors.black26,
                            blurRadius: 20,
                            offset: Offset(0, 8)),
                      ],
                    ),
                    child: Column(
                      children: [
                        Text(
                          _isSignUp ? 'Buat akun' : 'Selamat datang',
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 16),
                        if (_isSignUp) ...[
                          TextField(
                            controller: _username,
                            textInputAction: TextInputAction.next,
                            decoration:
                                deco('Username', Icons.person_outline),
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: deco('Email', Icons.mail_outline),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _password,
                          obscureText: _obscure,
                          onSubmitted: (_) => _submit(),
                          decoration: deco(
                            'Password',
                            Icons.lock_outline,
                            suffix: IconButton(
                              icon: Icon(_obscure
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _loading ? null : _submit,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            backgroundColor: dark ? kAccent : kGreen,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          child: _loading
                              ? const SizedBox(
                                  height: 22,
                                  width: 22,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2.5, color: Colors.white),
                                )
                              : Text(
                                  _isSignUp ? 'Daftar' : 'Masuk',
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white),
                                ),
                        ),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: () =>
                              setState(() => _isSignUp = !_isSignUp),
                          child: Text(_isSignUp
                              ? 'Sudah punya akun? Masuk'
                              : 'Belum punya akun? Daftar'),
                        ),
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
  }
}

// ---------- beranda (tab Chat & Status) ----------
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    registerPush();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: const [ChatListScreen(), StatusScreen()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.chat_outlined),
            selectedIcon: Icon(Icons.chat),
            label: 'Chat',
          ),
          NavigationDestination(
            icon: Icon(Icons.donut_large_outlined),
            selectedIcon: Icon(Icons.donut_large),
            label: 'Status',
          ),
        ],
      ),
    );
  }
}

// ---------- daftar chat ----------
class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  List<Map<String, dynamic>> _profiles = [];
  String _myName = 'Saya';
  bool _loading = true;
  String? _error;
  bool _searching = false;
  String _query = '';
  late final Stream<List<Map<String, dynamic>>> _stream;

  String get _me => supabase.auth.currentUser!.id;

  @override
  void initState() {
    super.initState();
    _stream = supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .limit(500);
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await supabase.from('profiles').select().order('username');
      final all = List<Map<String, dynamic>>.from(data);
      if (!mounted) return;
      setState(() {
        _profiles = all.where((p) => p['id'] != _me).toList();
        final mine = all.where((p) => p['id'] == _me);
        if (mine.isNotEmpty) _myName = '${mine.first['username'] ?? 'Saya'}';
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Widget _info(IconData icon, String title, String sub) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: 420,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon,
                      size: 64,
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                  const SizedBox(height: 12),
                  Text(title,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w600)),
                  if (sub.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(sub,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _body(List<Map<String, dynamic>> msgs) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return _info(Icons.error_outline, 'Gagal memuat kontak', _error!);
    }

    final last = <String, Map<String, dynamic>>{};
    for (final m in msgs) {
      final peer =
          (m['sender_id'] == _me ? m['receiver_id'] : m['sender_id']) as String;
      last.putIfAbsent(peer, () => m);
    }

    final q = _query.toLowerCase();
    final others = _profiles
        .where((p) => '${p['username'] ?? ''}'.toLowerCase().contains(q))
        .toList();
    others.sort((a, b) {
      final la = last[a['id']];
      final lb = last[b['id']];
      if (la != null && lb != null) return msgTime(lb).compareTo(msgTime(la));
      if (la != null) return -1;
      if (lb != null) return 1;
      return '${a['username']}'.compareTo('${b['username']}');
    });

    final self = <String, dynamic>{
      'id': _me,
      'username': _myName,
      '__self': true,
    };
    final showSelf =
        q.isEmpty || _myName.toLowerCase().contains(q) || 'kamu'.contains(q);
    final items = <Map<String, dynamic>>[if (showSelf) self, ...others];
    if (items.isEmpty) return _info(Icons.search_off, 'Tidak ditemukan', '');

    final showHint = _profiles.isEmpty && q.isEmpty;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: items.length + (showHint ? 1 : 0),
      separatorBuilder: (_, __) =>
          Divider(height: 1, indent: 82, color: muted.withOpacity(0.15)),
      itemBuilder: (context, i) {
        if (i >= items.length) {
          return Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              'Ajak temanmu daftar di AVYRA, lalu tarik layar ke bawah untuk menyegarkan.',
              textAlign: TextAlign.center,
              style: TextStyle(color: muted),
            ),
          );
        }
        final p = items[i];
        final isSelf = p['__self'] == true;
        final uname = '${p['username'] ?? 'User'}';
        final name = isSelf ? '$uname (Kamu)' : uname;
        final lm = last[p['id']];
        String preview;
        if (lm == null) {
          preview = isSelf
              ? 'Kirim pesan ke dirimu sendiri'
              : 'Ketuk untuk mulai ngobrol';
        } else {
          final prefix = (!isSelf && lm['sender_id'] == _me) ? 'Kamu: ' : '';
          preview = '$prefix${lm['content']}';
        }
        return ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Avatar(name: uname, radius: 26),
          title: Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 16.5)),
          subtitle: Text(preview,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: muted)),
          trailing: lm == null
              ? null
              : Text(listTime(msgTime(lm)),
                  style: TextStyle(fontSize: 12, color: muted)),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChatScreen(
                  peerId: p['id'] as String, peerName: name, isSelf: isSelf),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: _searching
            ? TextField(
                autofocus: true,
                cursorColor: Colors.white,
                style: const TextStyle(color: Colors.white, fontSize: 17),
                decoration: const InputDecoration(
                  hintText: 'Cari nama...',
                  hintStyle: TextStyle(color: Colors.white70),
                  border: InputBorder.none,
                ),
                onChanged: (v) => setState(() => _query = v),
              )
            : const Text('AVYRA',
                style: TextStyle(
                    fontWeight: FontWeight.w800, letterSpacing: 2)),
        actions: [
          if (_searching)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => setState(() {
                _searching = false;
                _query = '';
              }),
            )
          else
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () => setState(() => _searching = true),
            ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'logout') logout();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'logout', child: Text('Keluar')),
            ],
          ),
        ],
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snap) => RefreshIndicator(
          onRefresh: _load,
          child: _body(snap.data ?? const <Map<String, dynamic>>[]),
        ),
      ),
    );
  }
}

// ---------- layar chat ----------
class ChatScreen extends StatefulWidget {
  final String peerId;
  final String peerName;
  final bool isSelf;
  const ChatScreen({
    super.key,
    required this.peerId,
    required this.peerName,
    this.isSelf = false,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  late final Stream<List<Map<String, dynamic>>> _stream;

  String get _me => supabase.auth.currentUser!.id;

  @override
  void initState() {
    super.initState();
    _stream = supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    try {
      await supabase.from('messages').insert({
        'sender_id': _me,
        'receiver_id': widget.peerId,
        'content': text,
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal kirim: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final wallpaper =
        dark ? const Color(0xFF0B141A) : const Color(0xFFECE5DD);
    final inputBg = dark ? const Color(0xFF2A3942) : Colors.white;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Avatar(name: widget.peerName, radius: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Text(widget.peerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
      body: Container(
        color: wallpaper,
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: _stream,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final msgs = snapshot.data!.where((m) {
                    final s = m['sender_id'];
                    final r = m['receiver_id'];
                    return (s == _me && r == widget.peerId) ||
                        (s == widget.peerId && r == _me);
                  }).toList();

                  if (msgs.isEmpty) {
                    return Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: dark
                              ? const Color(0xFF182229)
                              : Colors.white70,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                            widget.isSelf
                                ? 'Catat apa saja di sini. Hanya kamu yang bisa melihatnya.'
                                : 'Belum ada pesan. Sapa ${widget.peerName}!',
                            style: TextStyle(
                                color:
                                    dark ? Colors.white70 : Colors.black54)),
                      ),
                    );
                  }

                  return ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 8),
                    itemCount: msgs.length,
                    itemBuilder: (context, i) {
                      final m = msgs[i];
                      final t = msgTime(m);
                      final older =
                          i + 1 < msgs.length ? msgTime(msgs[i + 1]) : null;
                      final showDay = older == null || !sameDay(older, t);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showDay) DayChip(label: dayLabel(t)),
                          Bubble(
                            text: '${m['content']}',
                            mine: m['sender_id'] == _me,
                            time: hm(t),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: inputBg,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: TextField(
                          controller: _controller,
                          minLines: 1,
                          maxLines: 5,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: 'Ketik pesan',
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 18, vertical: 12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Material(
                      color: dark ? kAccent : kGreen,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _send,
                        child: const SizedBox(
                          width: 50,
                          height: 50,
                          child: Icon(Icons.send_rounded,
                              color: Colors.white, size: 22),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DayChip extends StatelessWidget {
  final String label;
  const DayChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF182229) : Colors.white70,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 12.5,
                color: dark ? Colors.white70 : Colors.black54)),
      ),
    );
  }
}

class Bubble extends StatelessWidget {
  final String text;
  final bool mine;
  final String time;
  const Bubble(
      {super.key, required this.text, required this.mine, required this.time});

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final bg = mine
        ? (dark ? const Color(0xFF005C4B) : const Color(0xFFD9FDD3))
        : (dark ? const Color(0xFF202C33) : Colors.white);
    final fg = dark ? Colors.white : const Color(0xFF111B21);
    final sub = dark ? Colors.white60 : Colors.black45;

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(
            top: 2, bottom: 2, left: mine ? 56 : 0, right: mine ? 0 : 56),
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),
            topRight: const Radius.circular(12),
            bottomLeft: Radius.circular(mine ? 12 : 2),
            bottomRight: Radius.circular(mine ? 2 : 12),
          ),
          boxShadow: const [
            BoxShadow(
                color: Colors.black12, blurRadius: 1, offset: Offset(0, 1)),
          ],
        ),
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 8,
          children: [
            Text(text, style: TextStyle(color: fg, fontSize: 15.5)),
            Text(time, style: TextStyle(color: sub, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}


// ---------- STATUS ----------
const kStatusColors = [
  Color(0xFF128C7E),
  Color(0xFF5E35B1),
  Color(0xFFD81B60),
  Color(0xFFE65100),
  Color(0xFF1565C0),
  Color(0xFF2E7D32),
  Color(0xFF424242),
];

class StatusRing extends StatelessWidget {
  final String name;
  final bool active;
  const StatusRing({super.key, required this.name, required this.active});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
            color: active ? kAccent : Colors.transparent, width: 2.5),
      ),
      child: Avatar(name: name, radius: 23),
    );
  }
}

class StatusScreen extends StatefulWidget {
  const StatusScreen({super.key});

  @override
  State<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends State<StatusScreen> {
  bool _loading = true;
  String? _error;
  final Map<String, String> _names = {};
  Map<String, List<Map<String, dynamic>>> _byUser = {};

  String get _me => supabase.auth.currentUser!.id;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profiles = await supabase.from('profiles').select('id, username');
      final since = DateTime.now()
          .toUtc()
          .subtract(const Duration(hours: 24))
          .toIso8601String();
      final rows = await supabase
          .from('statuses')
          .select()
          .gte('created_at', since)
          .order('created_at', ascending: true);
      final grouped = <String, List<Map<String, dynamic>>>{};
      for (final r in List<Map<String, dynamic>>.from(rows)) {
        grouped.putIfAbsent('${r['user_id']}', () => []).add(r);
      }
      if (!mounted) return;
      setState(() {
        for (final p in List<Map<String, dynamic>>.from(profiles)) {
          _names['${p['id']}'] = '${p['username'] ?? 'User'}';
        }
        _byUser = grouped;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _create() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const StatusComposer()),
    );
    if (ok == true) _load();
  }

  Future<void> _open(String uid, List<Map<String, dynamic>> items) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StatusViewer(
          name: _names[uid] ?? 'User',
          items: items,
          isMine: uid == _me,
        ),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final mine = _byUser[_me] ?? const <Map<String, dynamic>>[];
    final others = _byUser.entries.where((e) => e.key != _me).toList()
      ..sort((a, b) => msgTime(b.value.last).compareTo(msgTime(a.value.last)));

    String when(Map<String, dynamic> m) {
      final t = msgTime(m);
      return '${dayLabel(t)}, ${hm(t)}';
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Status',
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: isDark(context) ? kAccent : kGreen,
        foregroundColor: Colors.white,
        onPressed: _create,
        child: const Icon(Icons.edit),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('Gagal memuat status: $_error',
                          style: TextStyle(color: muted)),
                    ),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 4),
                    leading: StatusRing(
                        name: _names[_me] ?? 'Saya', active: mine.isNotEmpty),
                    title: const Text('Status saya',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 16.5)),
                    subtitle: Text(
                      mine.isEmpty
                          ? 'Ketuk untuk menambah status'
                          : '${mine.length} pembaruan · ${when(mine.last)}',
                      style: TextStyle(color: muted),
                    ),
                    onTap: () => mine.isEmpty ? _create() : _open(_me, mine),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                    child: Text('Pembaruan terbaru',
                        style: TextStyle(
                            color: muted, fontWeight: FontWeight.w600)),
                  ),
                  if (others.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('Belum ada status dari temanmu.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: muted)),
                    ),
                  for (final e in others)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      leading: StatusRing(
                          name: _names[e.key] ?? 'User', active: true),
                      title: Text(_names[e.key] ?? 'User',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 16.5)),
                      subtitle: Text(when(e.value.last),
                          style: TextStyle(color: muted)),
                      onTap: () => _open(e.key, e.value),
                    ),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }
}

class StatusComposer extends StatefulWidget {
  const StatusComposer({super.key});

  @override
  State<StatusComposer> createState() => _StatusComposerState();
}

class _StatusComposerState extends State<StatusComposer> {
  final _c = TextEditingController();
  int _color = 0;
  bool _sending = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    final text = _c.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await supabase.from('statuses').insert({
        'user_id': supabase.auth.currentUser!.id,
        'content': text,
        'bg_color': _color,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal posting: $e')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kStatusColors[_color],
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.palette_outlined),
            onPressed: () =>
                setState(() => _color = (_color + 1) % kStatusColors.length),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: TextField(
            controller: _c,
            autofocus: true,
            maxLines: null,
            maxLength: 300,
            textAlign: TextAlign.center,
            cursorColor: Colors.white,
            style: const TextStyle(
                color: Colors.white, fontSize: 28, fontWeight: FontWeight.w500),
            decoration: const InputDecoration(
              hintText: 'Ketik status',
              hintStyle: TextStyle(color: Colors.white60),
              border: InputBorder.none,
              counterStyle: TextStyle(color: Colors.white70),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.white,
        foregroundColor: kGreen,
        onPressed: _sending ? null : _post,
        child: _sending
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5))
            : const Icon(Icons.send_rounded),
      ),
    );
  }
}

class StatusViewer extends StatefulWidget {
  final String name;
  final List<Map<String, dynamic>> items;
  final bool isMine;
  const StatusViewer({
    super.key,
    required this.name,
    required this.items,
    required this.isMine,
  });

  @override
  State<StatusViewer> createState() => _StatusViewerState();
}

class _StatusViewerState extends State<StatusViewer> {
  static const _dur = Duration(seconds: 5);
  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer(_dur, _next);
  }

  void _next() {
    if (!mounted) return;
    if (_i < widget.items.length - 1) {
      setState(() => _i++);
      _start();
    } else {
      Navigator.pop(context);
    }
  }

  void _prev() {
    if (_i > 0) {
      setState(() => _i--);
      _start();
    }
  }

  Future<void> _delete() async {
    _timer?.cancel();
    try {
      await supabase
          .from('statuses')
          .delete()
          .eq('id', widget.items[_i]['id']);
    } catch (_) {}
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.items[_i];
    final color = kStatusColors[
        ((item['bg_color'] ?? 0) as num).toInt() % kStatusColors.length];
    final t = msgTime(item);

    return Scaffold(
      backgroundColor: color,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final w = MediaQuery.of(context).size.width;
          if (d.globalPosition.dx < w / 3) {
            _prev();
          } else {
            _next();
          }
        },
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Row(
                  children: [
                    for (var k = 0; k < widget.items.length; k++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: k == _i
                                ? TweenAnimationBuilder<double>(
                                    key: ValueKey(_i),
                                    tween: Tween(begin: 0, end: 1),
                                    duration: _dur,
                                    builder: (_, v, __) =>
                                        LinearProgressIndicator(
                                      value: v,
                                      minHeight: 3,
                                      backgroundColor: Colors.white30,
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                              Colors.white),
                                    ),
                                  )
                                : LinearProgressIndicator(
                                    value: k < _i ? 1 : 0,
                                    minHeight: 3,
                                    backgroundColor: Colors.white30,
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                            Colors.white),
                                  ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Avatar(name: widget.name, radius: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.name,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16)),
                          Text('${dayLabel(t)}, ${hm(t)}',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 12)),
                        ],
                      ),
                    ),
                    if (widget.isMine)
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.white),
                        onPressed: _delete,
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Text(
                      '${item['content']}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
