part of 'shell.dart';

class Inbox extends StatelessWidget {
  final String branch;
  const Inbox(this.branch, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Обращения')),
    body: StreamBuilder(
      stream: api.live('support/$branch'),
      builder: (_, s) {
        if (s.hasError) return const Center(child: Text('Чат недоступен'));
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        if (s.data!.isEmpty) return const Center(child: Text('Нет сообщений'));
        return ListView(
          children: [
            for (final entry in s.data!.entries)
              ListTile(
                title: Text(entry.key),
                subtitle: Text(
                  entry.value['meta']?['lastMessage'] ?? 'Сообщение',
                ),
                trailing:
                    (entry.value['meta']?['lastAt'] ?? 0) >
                        (entry.value['read']?[api.uid] ?? 0)
                    ? const Icon(Icons.mark_chat_unread)
                    : null,
                onTap: () => context.page(Chat(branch, entry.key)),
              ),
          ],
        );
      },
    ),
  );
}

class Chat extends StatefulWidget {
  final String branch, guest;
  final String? order;
  const Chat(this.branch, this.guest, {this.order, super.key});
  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat> {
  final input = TextEditingController();
  late final room = '${widget.branch}/${widget.guest}';
  late final messages = api.messages('support/$room/messages'),
      online = api.live('presence/$room'),
      typing = api.live('typing/$room');
  Timer? timer;
  bool sending = false;
  String? read;
  @override
  void initState() {
    super.initState();
    api.signal('presence/$room', true);
  }

  @override
  void dispose() {
    timer?.cancel();
    input.dispose();
    if (api.uid.isNotEmpty) {
      api.signal('typing/$room', null);
      api.signal('presence/$room', null);
    }
    super.dispose();
  }

  Future<void> send(bool photo) async {
    if (sending || (!photo && input.text.trim().isEmpty)) return;
    setState(() => sending = true);
    await attempt(context, () async {
      final file = photo
          ? await ImagePicker().pickImage(
              source: ImageSource.gallery,
              maxWidth: 1280,
              imageQuality: 82,
            )
          : null;
      if (photo && file == null) return;
      await api.message(
        room,
        input.text.trim(),
        widget.order,
        await file?.readAsBytes(),
      );
      if (mounted) input.clear();
      await api.signal('typing/$room', null);
    });
    if (mounted) setState(() => sending = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Поддержка')),
    body: SafeArea(
      child: Column(
        children: [
          for (final e in [(online, 'В сети'), (typing, 'Печатает…')])
            StreamBuilder(
              stream: e.$1,
              builder: (_, s) =>
                  (s.data?.keys.any((k) => k != api.uid) ?? false)
                  ? Text(e.$2)
                  : const SizedBox.shrink(),
            ),
          if (widget.order != null) Text('Прикреплён заказ ${widget.order}'),
          Expanded(
            child: StreamBuilder(
              stream: messages,
              builder: (_, s) {
                if (s.hasError) {
                  return const Center(
                    child: Text('Не удалось подключиться к чату'),
                  );
                }
                if (!s.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final list = s.data!.entries.toList()
                  ..sort((a, b) => b.key.compareTo(a.key));
                if (list.isEmpty) {
                  return const Center(child: Text('Напишите первое сообщение'));
                }
                if (read != list.first.key) {
                  read = list.first.key;
                  api.readChat(room);
                }
                return ListView.builder(
                  reverse: true,
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final m = list[i].value;
                    final mine = m['senderId'] == api.uid;
                    return Align(
                      alignment: mine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Card(
                        color: mine
                            ? context.theme.colorScheme.primaryContainer
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (m['photo'] == true)
                                FutureBuilder(
                                  future: api.photo(room, list[i].key),
                                  builder: (_, image) => image.data == null
                                      ? const Icon(Icons.image)
                                      : Image.memory(image.data!, height: 140),
                                ),
                              if (m['orderId'] != null)
                                TextButton(
                                  onPressed: () => context.page(
                                    Orders(
                                      widget.branch,
                                      widget.guest == api.uid
                                          ? 'guest'
                                          : 'admin',
                                      focus: m['orderId'],
                                    ),
                                  ),
                                  child: const Text('Открыть заказ'),
                                ),
                              Text(m['text'] ?? ''),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Row(
            children: [
              IconButton(
                onPressed: sending ? null : () => send(true),
                icon: const Icon(Icons.photo_outlined),
              ),
              Expanded(
                child: TextField(
                  controller: input,
                  onChanged: (v) {
                    timer?.cancel();
                    api.signal('typing/$room', true);
                    timer = Timer(
                      const Duration(seconds: 2),
                      () => api.signal('typing/$room', null),
                    );
                  },
                  decoration: const InputDecoration(hintText: 'Сообщение'),
                ),
              ),
              IconButton(
                onPressed: sending ? null : () => send(false),
                icon: const Icon(Icons.send),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
