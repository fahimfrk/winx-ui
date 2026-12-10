import 'package:flutter/material.dart';
import '../../services/platform_bridge.dart';
import '../../wp81/wp81_palette.dart';

class SmsMessageItem {
  final String text;
  final bool isMine;
  final String time;
  const SmsMessageItem({required this.text, required this.isMine, required this.time});
}

class SmsThread {
  final String id;
  final String sender;
  final List<SmsMessageItem> messages;
  SmsThread({required this.id, required this.sender, required this.messages});
}

/// WP8.1 Messaging app with two-column asymmetric chat bubbles.
class MessagingApp extends StatefulWidget {
  final WP81Palette palette;
  final String? initialRecipient;

  const MessagingApp({super.key, required this.palette, this.initialRecipient});

  @override
  State<MessagingApp> createState() => _MessagingAppState();
}

class _MessagingAppState extends State<MessagingApp> {
  final List<SmsThread> _threads = [
    SmsThread(
      id: '1',
      sender: 'Alice Lind',
      messages: [
        const SmsMessageItem(text: 'Hey! Are we still meeting at 6?', isMine: false, time: '16:12'),
        const SmsMessageItem(text: 'Yes, see you at the coffee shop.', isMine: true, time: '16:14'),
      ],
    ),
    SmsThread(
      id: '2',
      sender: 'Marcus Jensen',
      messages: [
        const SmsMessageItem(text: 'Sent you the Lumia photos.', isMine: false, time: 'Yesterday'),
      ],
    ),
  ];

  SmsThread? _active;
  final TextEditingController _msgCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialRecipient != null) {
      _active = SmsThread(id: 'new', sender: widget.initialRecipient!, messages: []);
      _threads.insert(0, _active!);
    }
    _loadThreads();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadThreads() async {
    final deviceThreads = await PlatformBridge.getSmsThreads();
    if (deviceThreads.isNotEmpty && mounted) {
      setState(() {
        _threads.clear();
        for (final t in deviceThreads) {
          _threads.add(SmsThread(
            id: t['id']?.toString() ?? '',
            sender: t['address']?.toString() ?? 'Unknown',
            messages: [
              SmsMessageItem(
                text: t['snippet']?.toString() ?? '',
                isMine: false,
                time: t['time']?.toString() ?? '',
              ),
            ],
          ));
        }
      });
    }
  }

  void _send() {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _active == null) return;
    setState(() {
      _active!.messages.add(SmsMessageItem(text: text, isMine: true, time: 'now'));
      _msgCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    if (_active != null) return _buildConversation(_active!, p);

    return Container(
      color: p.background,
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MESSAGING',
            style: TextStyle(fontFamily: 'SegoeUI', fontSize: 13, fontWeight: FontWeight.w600, color: p.foreground),
          ),
          Text(
            'threads',
            style: TextStyle(fontFamily: 'SegoeUI', fontSize: 42, fontWeight: FontWeight.w300, color: p.foreground),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.separated(
              itemCount: _threads.length,
              separatorBuilder: (_, __) => Divider(color: p.inactive),
              itemBuilder: (_, idx) {
                final t = _threads[idx];
                final last = t.messages.isNotEmpty ? t.messages.last.text : '';
                return InkWell(
                  onTap: () => setState(() => _active = t),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.sender,
                          style: TextStyle(
                            fontFamily: 'SegoeUI',
                            fontSize: 22,
                            fontWeight: FontWeight.w300,
                            color: p.foreground,
                          ),
                        ),
                        Text(
                          last,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: 'SegoeUI', fontSize: 14, color: p.foregroundSubtle),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConversation(SmsThread t, WP81Palette p) {
    return Container(
      color: p.background,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(Icons.arrow_back, color: p.foreground),
                  onPressed: () => setState(() => _active = null),
                ),
                const SizedBox(width: 6),
                Text(
                  t.sender,
                  style: TextStyle(fontFamily: 'SegoeUI', fontSize: 24, fontWeight: FontWeight.w300, color: p.foreground),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: t.messages.length,
              itemBuilder: (_, idx) {
                final m = t.messages[idx];
                return Align(
                  alignment: m.isMine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    padding: const EdgeInsets.all(12),
                    color: m.isMine ? p.accent : p.chrome,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.text,
                          style: TextStyle(
                            fontFamily: 'SegoeUI',
                            fontSize: 16,
                            color: m.isMine ? Colors.white : p.onChrome,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          m.time,
                          style: TextStyle(
                            fontFamily: 'SegoeUI',
                            fontSize: 11,
                            color: m.isMine ? Colors.white70 : p.foregroundSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            color: p.chrome,
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgCtrl,
                    style: const TextStyle(color: Colors.black, fontFamily: 'SegoeUI'),
                    decoration: p.fieldDecoration(hintText: 'type a message'),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: Icon(Icons.send, color: p.accent),
                  onPressed: _send,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
