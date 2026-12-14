import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';

const kGreen = Color(0xFF008069);
const kAccent = Color(0xFF00A884);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: Config.supabaseUrl,
    anonKey: Config.supabaseAnonKey,
  );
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
            : const ChatListScreen(),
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

// ---------- daftar chat ----------
class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  List<Map<String, dynamic>> _profiles = [];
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
      final data = await supabase
          .from('profiles')
          .select()
          .neq('id', _me)
          .order('username');
      if (!mounted) return;
      setState(() {
        _profiles = List<Map<String, dynamic>>.from(data);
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
    final list = _profiles
        .where((p) => '${p['username'] ?? ''}'.toLowerCase().contains(q))
        .toList();
    list.sort((a, b) {
      final la = last[a['id']];
      final lb = last[b['id']];
      if (la != null && lb != null) return msgTime(lb).compareTo(msgTime(la));
      if (la != null) return -1;
      if (lb != null) return 1;
      return '${a['username']}'.compareTo('${b['username']}');
    });

    if (list.isEmpty) {
      return _query.isEmpty
          ? _info(Icons.people_outline, 'Belum ada pengguna lain',
              'Ajak temanmu daftar di AVYRA, lalu tarik layar ke bawah untuk menyegarkan.')
          : _info(Icons.search_off, 'Tidak ditemukan', '');
    }

    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: list.length,
      separatorBuilder: (_, __) =>
          Divider(height: 1, indent: 82, color: muted.withOpacity(0.15)),
      itemBuilder: (context, i) {
        final p = list[i];
        final name = '${p['username'] ?? 'User'}';
        final lm = last[p['id']];
        final preview = lm == null
            ? 'Ketuk untuk mulai ngobrol'
            : '${lm['sender_id'] == _me ? 'Kamu: ' : ''}${lm['content']}';
        return ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Avatar(name: name, radius: 26),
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
              builder: (_) =>
                  ChatScreen(peerId: p['id'] as String, peerName: name),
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
              if (v == 'logout') supabase.auth.signOut();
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
  const ChatScreen({super.key, required this.peerId, required this.peerName});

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
                        child: Text('Belum ada pesan. Sapa ${widget.peerName}!',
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
