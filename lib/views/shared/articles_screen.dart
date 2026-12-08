import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../services/article_api.dart';
import '../../services/auth_api.dart';
import '../../services/home_api.dart';

const _purple = Color(0xFF6B4EFF);
const _accent = Color(0xFF8B5CF6);
const _lavender = Color(0xFFF3EDFF);
const _cardBorder = Color(0xFFEBE8FC);

String _text(Map<String, dynamic> article, String key) =>
    article[key]?.toString().trim() ?? '';

int? _id(Map<String, dynamic> article) => int.tryParse(_text(article, 'id'));

AppBar _articlesBar() => AppBar(
  title: const Text(
    'Articles',
    style: TextStyle(
      fontFamily: 'Poppins',
      fontSize: 22,
      fontWeight: FontWeight.w600,
      color: _purple,
    ),
  ),
  centerTitle: false,
  leadingWidth: 44,
  titleSpacing: 0,
  leading: const BackButton(color: _purple),
  backgroundColor: Colors.white,
  foregroundColor: Colors.black,
  surfaceTintColor: Colors.transparent,
);

class ArticlesScreen extends StatefulWidget {
  const ArticlesScreen({super.key, required this.audience});
  final String audience;

  @override
  State<ArticlesScreen> createState() => _ArticlesScreenState();
}

class _ArticlesScreenState extends State<ArticlesScreen> {
  List<Map<String, dynamic>> _articles = const [];
  String? _category;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final articles = await ArticleApi.list();
      if (!mounted) return;
      setState(() {
        _articles = articles.where((article) {
          final audience = _text(article, 'audience').toLowerCase();
          return audience.isEmpty ||
              audience == 'both' ||
              audience == widget.audience;
        }).toList();
        if (!_articles.any(
          (article) => _text(article, 'category_name') == _category,
        )) {
          _category = null;
        }
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _open(Map<String, dynamic> article) {
    if (_id(article) == null) return;
    Get.to(() => ArticleDetailScreen(summary: article, articles: _articles));
  }

  @override
  Widget build(BuildContext context) {
    final categories = _articles
        .map((article) => _text(article, 'category_name'))
        .where((name) => name.isNotEmpty)
        .toSet();
    final featured =
        _articles.firstWhereOrNull(
          (article) => {
            '1',
            'true',
          }.contains(_text(article, 'is_featured').toLowerCase()),
        ) ??
        _articles.firstOrNull;
    final visible = _articles.where(
      (article) =>
          _category == null || _text(article, 'category_name') == _category,
    );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _articlesBar(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                const Text(
                  'Learn. Grow. Earn',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else if (_error != null)
                  _MessageCard(message: _error!, onRetry: _load)
                else if (_articles.isEmpty)
                  const _MessageCard(message: 'No articles available yet.')
                else ...[
                  if (featured != null) ...[
                    _featuredCard(featured),
                    const SizedBox(height: 20),
                  ],
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Wrap(
                      spacing: 10,
                      children: [
                        _categoryChip('All', null),
                        for (final category in categories)
                          _categoryChip(category, category),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _ArticleGrid(articles: visible.toList(), onOpen: _open),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _categoryChip(String label, String? category) {
    final selected = _category == category;
    return ChoiceChip(
      label: Text(label),
      labelPadding: const EdgeInsets.symmetric(horizontal: 12),
      labelStyle: TextStyle(
        fontFamily: 'Poppins',
        fontSize: 13,
        color: selected ? Colors.white : Colors.black87,
        fontWeight: FontWeight.w600,
      ),
      selected: selected,
      onSelected: (_) => setState(() => _category = category),
      showCheckmark: false,
      backgroundColor: _lavender,
      selectedColor: _accent,
      shape: const StadiumBorder(),
      side: BorderSide.none,
    );
  }

  Widget _featuredCard(Map<String, dynamic> article) {
    final title = _text(article, 'title');
    final description = _text(article, 'description');
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_purple, Color(0xFFE5D9FF)],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Poppins',
              color: Colors.white,
              fontSize: 22,
              height: 1.25,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                height: 1.3,
                color: Colors.white,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _id(article) == null ? null : () => _open(article),
              label: const Text('Read Article'),
              icon: const Icon(Icons.arrow_forward),
              iconAlignment: IconAlignment.end,
              style: TextButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF7C5CFF),
                textStyle: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ArticleGrid extends StatelessWidget {
  const _ArticleGrid({required this.articles, required this.onOpen});
  final List<Map<String, dynamic>> articles;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  Widget build(BuildContext context) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    itemCount: articles.length,
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      mainAxisExtent: 240,
    ),
    itemBuilder: (context, index) {
      final article = articles[index];
      return _ArticleCard(article: article, onOpen: () => onOpen(article));
    },
  );
}

class _ArticleCard extends StatelessWidget {
  const _ArticleCard({
    required this.article,
    required this.onOpen,
    this.horizontal = false,
  });

  final Map<String, dynamic> article;
  final VoidCallback onOpen;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final category = _text(article, 'category_name');
    final readTime = _readingTime(article);
    final likes = _text(article, 'total_likes');
    final image = _ArticleImage(
      url: HomeApi.mediaImageUrl(article['banner_image']),
      height: horizontal ? 100 : null,
      width: horizontal ? 100 : double.infinity,
    );
    final metadata = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _text(article, 'title'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              height: 1.2,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (category.isNotEmpty) ...[
            const SizedBox(height: 4),
            _CategoryLabel(category),
          ],
          if (readTime.isNotEmpty || likes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              children: [
                if (readTime.isNotEmpty)
                  _ArticleStat(icon: Icons.access_time, label: readTime),
                if (likes.isNotEmpty)
                  _ArticleStat(icon: Icons.favorite_border, label: likes),
              ],
            ),
          ],
        ],
      ),
    );
    final radius = BorderRadius.circular(horizontal ? 14 : 16);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: _cardBorder, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _id(article) == null ? null : onOpen,
        child: horizontal
            ? Row(
                children: [
                  image,
                  Expanded(child: metadata),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 58, child: image),
                  Expanded(flex: 42, child: metadata),
                ],
              ),
      ),
    );
  }
}

String _readingTime(Map<String, dynamic> article) {
  final minutes = int.tryParse(_text(article, 'read_time_minutes'));
  return minutes != null && minutes > 0
      ? '$minutes min read'
      : _text(article, 'read_time');
}

class _ArticleStat extends StatelessWidget {
  const _ArticleStat({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 13, color: Colors.black54),
      const SizedBox(width: 4),
      Text(
        label,
        style: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 10,
          color: Colors.black54,
        ),
      ),
    ],
  );
}

class _ArticleImage extends StatelessWidget {
  const _ArticleImage({
    required this.url,
    this.height,
    this.width = double.infinity,
  });
  final String? url;
  final double? height;
  final double width;

  static const _placeholder = ColoredBox(
    color: _lavender,
    child: Center(child: Icon(Icons.image_outlined, color: _accent)),
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: url == null
        ? _placeholder
        : Image.network(
            url!,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _placeholder,
          ),
  );
}

class _CategoryLabel extends StatelessWidget {
  const _CategoryLabel(this.category);
  final String category;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: const ShapeDecoration(shape: StadiumBorder(), color: _lavender),
    child: Text(
      category,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontFamily: 'Poppins',
        fontSize: 10,
        color: _accent,
        fontWeight: FontWeight.w500,
      ),
    ),
  );
}

class ArticleDetailScreen extends StatefulWidget {
  const ArticleDetailScreen({
    super.key,
    required this.summary,
    required this.articles,
  });
  final Map<String, dynamic> summary;
  final List<Map<String, dynamic>> articles;

  @override
  State<ArticleDetailScreen> createState() => _ArticleDetailScreenState();
}

class _ArticleDetailScreenState extends State<ArticleDetailScreen> {
  int get _articleId => _id(widget.summary)!;
  Map<String, dynamic>? _article;
  int? _likes;
  bool _liked = false;
  bool _loading = true;
  bool _sending = false;
  bool? _helpful;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final likesRequest = _fetchLikes();
    try {
      final details = await ArticleApi.details(_articleId);
      if (!mounted) return;
      final count = await likesRequest;
      final userLike = details['is_liked'] ?? details['liked'];
      final liked = userLike == null
          ? await ArticleApi.likedOnThisDevice(_articleId)
          : {'true', '1'}.contains(userLike.toString().toLowerCase());
      if (!mounted) return;
      setState(() {
        _article = {...widget.summary, ...details};
        _liked = liked;
        _likes = count;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<int?> _fetchLikes() async {
    try {
      return await ArticleApi.likeCount(_articleId);
    } on ApiException {
      return null;
    }
  }

  Future<void> _toggleLike() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final liked = await ArticleApi.setLiked(_articleId, !_liked);
      final count = await _fetchLikes();
      if (mounted) {
        setState(() {
          _liked = liked;
          _likes = count;
        });
      }
    } on ApiException catch (error) {
      if (mounted) _notice(error.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _feedback(bool helpful) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await ArticleApi.submitFeedback(_articleId, helpful);
      if (mounted) {
        setState(() => _helpful = helpful);
        _notice('Thanks for your feedback.');
      }
    } on ApiException catch (error) {
      if (mounted) _notice(error.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _notice(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final article = _article;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _articlesBar(),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : article == null
          ? Center(
              child: _MessageCard(
                message: _error ?? 'Article not available.',
                onRetry: _load,
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: _details(article),
              ),
            ),
    );
  }

  Widget _details(Map<String, dynamic> article) {
    final image = HomeApi.mediaImageUrl(article['banner_image']);
    final category = _text(article, 'category_name');
    final categoryId = _text(article, 'category_id');
    final description = _text(article, 'description');
    final readTime = _readingTime(article);
    final sections = article['sections'];
    final related = widget.articles
        .where(
          (item) =>
              _id(item) != _articleId &&
              _id(item) != null &&
              categoryId.isNotEmpty &&
              _text(item, 'category_id') == categoryId,
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        if (image != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: _ArticleImage(url: image, height: 200),
          ),
          const SizedBox(height: 14),
        ],
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (category.isNotEmpty) _CategoryLabel(category),
            IconButton(
              tooltip: _liked ? 'Unlike article' : 'Like article',
              onPressed: _sending ? null : _toggleLike,
              icon: Icon(_liked ? Icons.favorite : Icons.favorite_border),
              color: _purple,
              iconSize: 16,
              visualDensity: VisualDensity.compact,
            ),
            if (_likes != null)
              Text(
                '$_likes',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            if (readTime.isNotEmpty)
              _ArticleStat(icon: Icons.access_time, label: readTime),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          _text(article, 'title'),
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 20,
            height: 1.25,
            fontWeight: FontWeight.bold,
          ),
        ),
        DefaultTextStyle.merge(
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            height: 1.5,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (description.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(description),
              ],
              const SizedBox(height: 24),
              if (sections is List)
                ...sections.whereType<Map<String, dynamic>>().map(_section),
            ],
          ),
        ),
        const Text(
          'Was this article helpful?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: _feedbackButton(true)),
            const SizedBox(width: 16),
            Expanded(child: _feedbackButton(false)),
          ],
        ),
        if (related.isNotEmpty) ...[
          const SizedBox(height: 28),
          const Text(
            'Related Articles',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 12),
          for (final item in related)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ArticleCard(
                article: item,
                horizontal: true,
                onOpen: () => Get.to(
                  () => ArticleDetailScreen(
                    summary: item,
                    articles: widget.articles,
                  ),
                  preventDuplicates: false,
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _feedbackButton(bool helpful) {
    final selected = _helpful == helpful;
    return OutlinedButton.icon(
      onPressed: _sending ? null : () => _feedback(helpful),
      icon: Icon(
        helpful ? Icons.thumb_up : Icons.thumb_down,
        color: selected ? Colors.white : _purple,
        size: 18,
      ),
      label: Text(helpful ? 'Yes' : 'No'),
      style: OutlinedButton.styleFrom(
        foregroundColor: selected ? Colors.white : Colors.black,
        backgroundColor: selected
            ? _purple
            : (helpful ? Colors.white : _lavender),
        side: const BorderSide(color: _cardBorder, width: 1.5),
        padding: const EdgeInsets.symmetric(vertical: 12),
        textStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      ),
    );
  }

  Widget _section(Map<String, dynamic> section) {
    final heading = _text(section, 'heading');
    final body = _text(section, 'body');
    final bullets = section['bullet_points'];
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (heading.isNotEmpty)
            Text(
              heading,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          if (body.isNotEmpty) ...[const SizedBox(height: 8), Text(body)],
          if (bullets is List)
            for (final point in bullets.whereType<String>())
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('• $point'),
              ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, this.onRetry});
  final String message;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 10),
            TextButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ],
      ),
    ),
  );
}
