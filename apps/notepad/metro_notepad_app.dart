import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../wp81/widgets/metro_controls.dart';
import '../../wp81/wp81_palette.dart';

class NoteItem {
  final String id;
  String title;
  String body;
  bool archived;
  int updatedAt;

  NoteItem({
    required this.id,
    required this.title,
    required this.body,
    this.archived = false,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'archived': archived,
        'updatedAt': updatedAt,
      };

  factory NoteItem.fromJson(Map<String, dynamic> json) => NoteItem(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        archived: json['archived'] as bool? ?? false,
        updatedAt: json['updatedAt'] as int? ?? 0,
      );
}

/// WP8.1 Notepad Panorama (notes + archive + markdown format bar).
class MetroNotepadApp extends StatefulWidget {
  final WP81Palette palette;
  const MetroNotepadApp({super.key, required this.palette});

  @override
  State<MetroNotepadApp> createState() => _MetroNotepadAppState();
}

class _MetroNotepadAppState extends State<MetroNotepadApp> {
  static const _storageKey = 'metro_notepad_notes';
  List<NoteItem> _notes = [];
  NoteItem? _editing;
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _bodyCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null) {
      final list = jsonDecode(raw) as List;
      setState(() {
        _notes = list.map((e) => NoteItem.fromJson(e as Map<String, dynamic>)).toList();
      });
    } else {
      _notes = [
        NoteItem(
          id: 'welcome',
          title: 'Welcome to Notepad',
          body: 'Write notes, checklists (- [ ]), and markdown here.',
          updatedAt: DateTime.now().millisecondsSinceEpoch,
        ),
      ];
      _save();
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_notes.map((e) => e.toJson()).toList()));
  }

  void _openEditor(NoteItem? note) {
    final n = note ??
        NoteItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          title: '',
          body: '',
          updatedAt: DateTime.now().millisecondsSinceEpoch,
        );
    if (note == null) _notes.insert(0, n);
    _titleCtrl.text = n.title;
    _bodyCtrl.text = n.body;
    setState(() => _editing = n);
  }

  void _insertFormat(String prefix) {
    final sel = _bodyCtrl.selection;
    final text = _bodyCtrl.text;
    final pos = sel.isValid ? sel.start : text.length;
    final next = text.substring(0, pos) + prefix + text.substring(pos);
    _bodyCtrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: pos + prefix.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    if (_editing != null) return _buildEditor(p);

    final active = _notes.where((n) => !n.archived).toList();
    final archived = _notes.where((n) => n.archived).toList();

    return Column(
      children: [
        Expanded(
          child: MetroPanorama(
            title: 'notepad',
            sections: const ['notes', 'archive'],
            palette: p,
            children: [
              _buildList(active, p, false),
              _buildList(archived, p, true),
            ],
          ),
        ),
        MetroAppBar(
          palette: p,
          primary: [
            MetroCommand(
              label: 'new note',
              icon: Icons.add,
              onTap: () => _openEditor(null),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildList(List<NoteItem> list, WP81Palette p, bool isArchive) {
    if (list.isEmpty) {
      return Center(
        child: Text(
          isArchive ? 'no archived notes' : 'no notes yet',
          style: TextStyle(fontFamily: 'SegoeUI', fontSize: 18, color: p.foregroundSubtle),
        ),
      );
    }
    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, __) => Divider(color: p.inactive),
      itemBuilder: (context, idx) {
        final n = list[idx];
        return InkWell(
          onTap: () => _openEditor(n),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        n.title.isEmpty ? 'Untitled' : n.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'SegoeUI',
                          fontSize: 20,
                          fontWeight: FontWeight.w400,
                          color: p.foreground,
                        ),
                      ),
                      if (n.body.isNotEmpty)
                        Text(
                          n.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: 'SegoeUI', fontSize: 13, color: p.foregroundSubtle),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    isArchive ? Icons.unarchive_outlined : Icons.archive_outlined,
                    color: p.foregroundSubtle,
                  ),
                  onPressed: () {
                    setState(() => n.archived = !n.archived);
                    _save();
                  },
                ),
                IconButton(
                  icon: Icon(Icons.delete_outline, color: p.foregroundSubtle),
                  onPressed: () {
                    setState(() => _notes.remove(n));
                    _save();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEditor(WP81Palette p) {
    return Container(
      color: p.background,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(Icons.arrow_back, color: p.foreground),
                  onPressed: () {
                    _editing!.title = _titleCtrl.text.trim();
                    _editing!.body = _bodyCtrl.text;
                    _editing!.updatedAt = DateTime.now().millisecondsSinceEpoch;
                    _save();
                    setState(() => _editing = null);
                  },
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _titleCtrl,
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 22,
                      fontWeight: FontWeight.w400,
                      color: p.foreground,
                    ),
                    decoration: InputDecoration(
                      hintText: 'title',
                      hintStyle: TextStyle(color: p.foregroundSubtle),
                      border: InputBorder.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // NoteFormatBar
          Container(
            color: p.chrome,
            height: 40,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _fmtBtn('H', () => _insertFormat('# '), p),
                _fmtBtn('B', () => _insertFormat('**text**'), p),
                _fmtBtn('I', () => _insertFormat('*text*'), p),
                _fmtBtn('•', () => _insertFormat('- '), p),
                _fmtBtn('☑', () => _insertFormat('- [ ] '), p),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _bodyCtrl,
                maxLines: null,
                expands: true,
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 17,
                  color: p.foreground,
                ),
                decoration: InputDecoration(
                  hintText: 'write something...',
                  hintStyle: TextStyle(color: p.foregroundSubtle),
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fmtBtn(String label, VoidCallback onTap, WP81Palette p) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'SegoeUI',
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: p.onChrome,
          ),
        ),
      ),
    );
  }
}
