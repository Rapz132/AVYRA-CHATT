import 'package:flutter/material.dart';
import '../config.dart';
import 'chat_screen.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  Future<List<Map<String, dynamic>>> _loadContacts() async {
    final me = supabase.auth.currentUser!.id;
    final data = await supabase
        .from('profiles')
        .select()
        .neq('id', me)
        .order('username');
    return List<Map<String, dynamic>>.from(data);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AVYRA'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => supabase.auth.signOut(),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _loadContacts(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          final contacts = snapshot.data ?? [];
          if (contacts.isEmpty) {
            return const Center(child: Text('Belum ada pengguna lain'));
          }
          return ListView.builder(
            itemCount: contacts.length,
            itemBuilder: (context, i) {
              final c = contacts[i];
              final name = (c['username'] ?? 'User') as String;
              return ListTile(
                leading: CircleAvatar(
                    child: Text(name.isEmpty ? '?' : name[0].toUpperCase())),
                title: Text(name),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        ChatScreen(peerId: c['id'] as String, peerName: name),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
