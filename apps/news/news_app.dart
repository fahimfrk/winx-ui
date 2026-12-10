import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';
import '../../wp81/widgets/metro_controls.dart';
import '../../wp81/wp81_palette.dart';
import '../../wp81/wp81_settings.dart';

class NewsOutlet {
  final String id;
  final String name;
  final String feedUrl;
  const NewsOutlet(this.id, this.name, this.feedUrl);
}

class NewsArticle {
  final String outlet;
  final String title;
  final String summary;
  final String link;
  const NewsArticle({
    required this.outlet,
    required this.title,
    required this.summary,
    required this.link,
  });
}

/// WP8.1 News Panorama with live RSS/Atom feeds.
class NewsApp extends StatefulWidget {
  final WP81Palette palette;
  final WP81Settings settings;
  final ValueChanged<String> onOpenUrl;
  final ValueChanged<NewsArticle>? onTopHeadline;

  const NewsApp({
    super.key,
    required this.palette,
    required this.settings,
    required this.onOpenUrl,
    this.onTopHeadline,
  });

  @override
  State<NewsApp> createState() => _NewsAppState();
}

class _NewsAppState extends State<NewsApp> {
  static const List<NewsOutlet> _outlets = [
    NewsOutlet('bbc', 'BBC News', 'https://feeds.bbci.co.uk/news/rss.xml'),
    NewsOutlet('guardian', 'The Guardian', 'https://www.theguardian.com/world/rss'),
    NewsOutlet('npr', 'NPR', 'https://feeds.npr.org/1001/rss.xml'),
    NewsOutlet('aljazeera', 'Al Jazeera', 'https://www.aljazeera.com/xml/rss/all.xml'),
    NewsOutlet('dw', 'Deutsche Welle', 'https://rss.dw.com/rdf/rss-en-all'),
    NewsOutlet('sky', 'Sky News', 'https://feeds.skynews.com/feeds/rss/world.xml'),
    NewsOutlet('verge', 'The Verge', 'https://www.theverge.com/rss/index.xml'),
    NewsOutlet('arstechnica', 'Ars Technica', 'https://feeds.arstechnica.com/arstechnica/index'),
  ];

  final Map<String, List<NewsArticle>> _articles = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchAll();
  }

  Future<void> _fetchAll() async {
    setState(() => _loading = true);
    final active = _outlets.where((o) => widget.settings.newsFeeds.contains(o.id)).toList();
    for (final outlet in active) {
      try {
        final resp = await http.get(Uri.parse(outlet.feedUrl)).timeout(const Duration(seconds: 8));
        if (resp.statusCode == 200) {
          final doc = XmlDocument.parse(resp.body);
          final items = <NewsArticle>[];
          for (final item in doc.findAllElements('item').take(15)) {
            final title = item.findElements('title').firstOrNull?.innerText.trim() ?? '';
            final desc = item.findElements('description').firstOrNull?.innerText.trim() ?? '';
            final link = item.findElements('link').firstOrNull?.innerText.trim() ?? '';
            if (title.isNotEmpty) {
              items.add(NewsArticle(
                outlet: outlet.name,
                title: title,
                summary: desc.replaceAll(RegExp(r'<[^>]*>'), ''),
                link: link,
              ));
            }
          }
          // Atom fallback
          if (items.isEmpty) {
            for (final entry in doc.findAllElements('entry').take(15)) {
              final title = entry.findElements('title').firstOrNull?.innerText.trim() ?? '';
              final summary = entry.findElements('summary').firstOrNull?.innerText.trim() ?? '';
              final link = entry.findElements('link').firstOrNull?.getAttribute('href') ?? '';
              if (title.isNotEmpty) {
                items.add(NewsArticle(
                  outlet: outlet.name,
                  title: title,
                  summary: summary.replaceAll(RegExp(r'<[^>]*>'), ''),
                  link: link,
                ));
              }
            }
          }
          _articles[outlet.id] = items;
          if (items.isNotEmpty) widget.onTopHeadline?.call(items.first);
        }
      } catch (_) {}
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final active = _outlets.where((o) => widget.settings.newsFeeds.contains(o.id)).toList();

    return MetroPanorama(
      title: 'news',
      sections: [
        for (final o in active) o.name.toLowerCase(),
        'sources',
      ],
      palette: p,
      children: [
        for (final o in active) _buildFeed(o, p),
        _buildSources(p),
      ],
    );
  }

  Widget _buildFeed(NewsOutlet outlet, WP81Palette p) {
    final list = _articles[outlet.id] ?? [];
    if (_loading && list.isEmpty) {
      return Center(child: CircularProgressIndicator(color: p.accent));
    }
    if (list.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('No headlines loaded for ${outlet.name}.', style: TextStyle(color: p.foregroundSubtle)),
          const SizedBox(height: 10),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: p.accent, foregroundColor: Colors.white),
            onPressed: _fetchAll,
            child: const Text('refresh'),
          ),
        ],
      );
    }
    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, __) => Divider(color: p.inactive),
      itemBuilder: (context, i) {
        final a = list[i];
        return InkWell(
          onTap: () {
            if (a.link.isNotEmpty) widget.onOpenUrl(a.link);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.title,
                  style: TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 18,
                    fontWeight: FontWeight.w400,
                    color: p.foreground,
                  ),
                ),
                if (a.summary.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    a.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'SegoeUI', fontSize: 13, color: p.foregroundSubtle),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSources(WP81Palette p) {
    return ListView(
      children: [
        for (final o in _outlets)
          MetroToggle(
            title: o.name,
            value: widget.settings.newsFeeds.contains(o.id),
            onChanged: (_) async {
              await widget.settings.toggleNewsFeed(o.id);
              _fetchAll();
            },
            palette: p,
          ),
      ],
    );
  }
}
