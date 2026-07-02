import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_button.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_empty_state.dart';
import '../../../../core/widgets/k_error_state.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../domain/learning_models.dart';
import '../providers/learning_providers.dart';

class LearningHomeScreen extends ConsumerWidget {
  const LearningHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guides = ref.watch(learningGuidesProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Learning Center'),
      body: guides.when(
        data: (items) {
          if (items.isEmpty) {
            return const KEmptyState(
              icon: Iconsax.book,
              title: 'No guides yet',
              subtitle:
                  'Published learning guides will appear here after Supabase content is added.',
            );
          }

          final featured = items.where((guide) => guide.isFeatured).firstOrNull;
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(learningGuidesProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _FeaturedGuideCard(guide: featured ?? items.first),
                const SizedBox(height: AppSpacing.xl),
                for (final entry in learningCategories.entries) ...[
                  _CategorySection(
                    title: entry.value,
                    category: entry.key,
                    guides: items
                        .where((guide) => guide.category == entry.key)
                        .toList(),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ],
            ),
          );
        },
        loading: () => const _LearningLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Learning guides could not load',
          onRetry: () => ref.invalidate(learningGuidesProvider),
        ),
      ),
    );
  }
}

class VideoGuideScreen extends ConsumerWidget {
  const VideoGuideScreen({super.key, required this.guideId});

  final String guideId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guide = ref.watch(learningGuideProvider(guideId));

    return Scaffold(
      appBar: const KAppBar(title: 'Video Guide', showBack: true),
      body: guide.when(
        data: (item) {
          if (item == null || !item.isVideo) {
            return const KEmptyState(
              icon: Iconsax.video_play,
              title: 'Video not found',
              subtitle: 'This guide may have been removed.',
            );
          }

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _VideoPlayerCard(guide: item),
              const SizedBox(height: AppSpacing.md),
              Text(item.title, style: AppTypography.title),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  KBadge(label: item.categoryLabel, type: KBadgeType.info),
                  if (item.durationText != null &&
                      item.durationText!.isNotEmpty)
                    KBadge(label: item.durationText!, type: KBadgeType.draft),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(item.summary, style: AppTypography.body),
              const SizedBox(height: AppSpacing.xl),
              _RelatedGuides(guide: item),
            ],
          );
        },
        loading: () => const _LearningLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Video guide could not load',
          onRetry: () => ref.invalidate(learningGuideProvider(guideId)),
        ),
      ),
    );
  }
}

class LearningArticleScreen extends ConsumerStatefulWidget {
  const LearningArticleScreen({super.key, required this.articleId});

  final String articleId;

  @override
  ConsumerState<LearningArticleScreen> createState() =>
      _LearningArticleScreenState();
}

class _LearningArticleScreenState extends ConsumerState<LearningArticleScreen> {
  bool? _isHelpful;

  @override
  Widget build(BuildContext context) {
    final article = ref.watch(learningGuideProvider(widget.articleId));

    return article.when(
      data: (item) {
        if (item == null || !item.isArticle) {
          return const Scaffold(
            appBar: KAppBar(title: 'Article', showBack: true),
            body: KEmptyState(
              icon: Iconsax.book,
              title: 'Article not found',
              subtitle: 'This article may have been removed.',
            ),
          );
        }

        return Scaffold(
          appBar: KAppBar(title: _shortTitle(item.title), showBack: true),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Text(item.title, style: AppTypography.title),
              const SizedBox(height: AppSpacing.xs),
              KBadge(label: item.categoryLabel, type: KBadgeType.info),
              if (item.description != null && item.description!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  item.description!,
                  style: AppTypography.body.copyWith(
                    color: AppColors.mediumGray,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              KCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: MarkdownBody(
                  data: item.contentMarkdown?.trim().isNotEmpty == true
                      ? item.contentMarkdown!
                      : item.summary,
                  selectable: true,
                  onTapLink: (_, href, _) => _openLink(href),
                  styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context))
                      .copyWith(
                        p: AppTypography.body,
                        h1: AppTypography.title,
                        h2: AppTypography.subtitle,
                        h3: AppTypography.subtitle,
                        listBullet: AppTypography.body,
                        blockquote: AppTypography.body.copyWith(
                          color: AppColors.mediumGray,
                        ),
                      ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _HelpfulCard(value: _isHelpful, onChanged: _submitFeedback),
              const SizedBox(height: AppSpacing.xl),
              _RelatedGuides(guide: item, articlesOnly: true),
            ],
          ),
        );
      },
      loading: () => const Scaffold(
        appBar: KAppBar(title: 'Article', showBack: true),
        body: _LearningLoadingList(),
      ),
      error: (_, _) => Scaffold(
        appBar: const KAppBar(title: 'Article', showBack: true),
        body: KErrorState(
          message: 'Article could not load',
          onRetry: () =>
              ref.invalidate(learningGuideProvider(widget.articleId)),
        ),
      ),
    );
  }

  Future<void> _submitFeedback(bool isHelpful) async {
    setState(() => _isHelpful = isHelpful);
    await ref
        .read(learningRepositoryProvider)
        .submitFeedback(guideId: widget.articleId, isHelpful: isHelpful);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Thanks for the feedback')));
  }

  Future<void> _openLink(String? href) async {
    if (href == null || href.isEmpty) return;
    await launchUrl(Uri.parse(href), mode: LaunchMode.externalApplication);
  }

  String _shortTitle(String value) {
    if (value.length <= 24) return value;
    return '${value.substring(0, 21)}...';
  }
}

class _FeaturedGuideCard extends StatelessWidget {
  const _FeaturedGuideCard({required this.guide});

  final LearningGuide guide;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push(guide.route),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _GuideVisual(guide: guide, height: 148),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const KBadge(label: 'Featured', type: KBadgeType.ai),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  guide.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.title,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  guide.summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body.copyWith(
                    color: AppColors.mediumGray,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({
    required this.title,
    required this.category,
    required this.guides,
  });

  final String title;
  final String category;
  final List<LearningGuide> guides;

  @override
  Widget build(BuildContext context) {
    if (guides.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              learningCategoryIcon(category),
              size: 20,
              color: AppColors.primaryBlue,
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(title, style: AppTypography.subtitle),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: 212,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: guides.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, index) {
              return SizedBox(
                width: 220,
                child: _LearningGuideCard(guide: guides[index]),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _LearningGuideCard extends StatelessWidget {
  const _LearningGuideCard({required this.guide});

  final LearningGuide guide;

  @override
  Widget build(BuildContext context) {
    return KCard(
      padding: EdgeInsets.zero,
      onTap: () => context.push(guide.route),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _GuideVisual(guide: guide, height: 92),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KBadge(
                  label: guide.isVideo ? 'Video' : 'Article',
                  type: guide.isVideo ? KBadgeType.info : KBadgeType.draft,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  guide.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  guide.summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.micro,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GuideVisual extends StatelessWidget {
  const _GuideVisual({required this.guide, required this.height});

  final LearningGuide guide;
  final double height;

  @override
  Widget build(BuildContext context) {
    final thumbnail = guide.thumbnailUrl;
    if (thumbnail != null && thumbnail.isNotEmpty) {
      return ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppSpacing.cardRadius),
        ),
        child: Image.network(
          thumbnail,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              _FallbackVisual(guide: guide, height: height),
        ),
      );
    }

    return _FallbackVisual(guide: guide, height: height);
  }
}

class _FallbackVisual extends StatelessWidget {
  const _FallbackVisual({required this.guide, required this.height});

  final LearningGuide guide;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      color: guide.isVideo ? AppColors.darkNavy : AppColors.lightBlue,
      child: Center(
        child: Icon(
          guide.icon,
          size: height > 120 ? 46 : 34,
          color: guide.isVideo ? AppColors.white : AppColors.primaryBlue,
        ),
      ),
    );
  }
}

class _VideoPlayerCard extends StatefulWidget {
  const _VideoPlayerCard({required this.guide});

  final LearningGuide guide;

  @override
  State<_VideoPlayerCard> createState() => _VideoPlayerCardState();
}

class _VideoPlayerCardState extends State<_VideoPlayerCard> {
  VideoPlayerController? _controller;
  Future<void>? _initialize;

  @override
  void initState() {
    super.initState();
    _setupController();
  }

  @override
  void didUpdateWidget(covariant _VideoPlayerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.guide.videoUrl != widget.guide.videoUrl) {
      _disposeController();
      _setupController();
    }
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.guide.videoUrl;
    if (url == null || url.isEmpty) {
      return KCard(
        child: Column(
          children: [
            Icon(Iconsax.video_play, size: 44, color: AppColors.mediumGray),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Video URL is not available yet.',
              style: AppTypography.body,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final controller = _controller;
    if (controller == null || _initialize == null) {
      return const KShimmer(
        child: SizedBox(height: 210, width: double.infinity),
      );
    }

    return KCard(
      padding: EdgeInsets.zero,
      child: FutureBuilder<void>(
        future: _initialize,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const KShimmer(
              child: SizedBox(height: 210, width: double.infinity),
            );
          }

          if (snapshot.hasError) {
            return SizedBox(
              height: 210,
              child: Center(
                child: KButton(
                  label: 'Open Video',
                  icon: Iconsax.video_play,
                  isFullWidth: false,
                  onTap: () => launchUrl(
                    Uri.parse(url),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ),
            );
          }

          return Stack(
            alignment: Alignment.center,
            children: [
              AspectRatio(
                aspectRatio: controller.value.aspectRatio,
                child: VideoPlayer(controller),
              ),
              IconButton.filled(
                icon: Icon(
                  controller.value.isPlaying ? Iconsax.pause : Iconsax.play,
                ),
                onPressed: () {
                  setState(() {
                    controller.value.isPlaying
                        ? controller.pause()
                        : controller.play();
                  });
                },
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: VideoProgressIndicator(
                  controller,
                  allowScrubbing: true,
                  colors: const VideoProgressColors(
                    playedColor: AppColors.primaryBlue,
                    bufferedColor: AppColors.borderGray,
                    backgroundColor: AppColors.mediumGray,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _setupController() {
    final url = widget.guide.videoUrl;
    if (url == null || url.isEmpty) return;
    final controller = VideoPlayerController.networkUrl(Uri.parse(url));
    _controller = controller;
    _initialize = controller.initialize().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _disposeController() {
    _controller?.dispose();
    _controller = null;
    _initialize = null;
  }
}

class _HelpfulCard extends StatelessWidget {
  const _HelpfulCard({required this.value, required this.onChanged});

  final bool? value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          Expanded(
            child: Text('Was this helpful?', style: AppTypography.subtitle),
          ),
          IconButton(
            tooltip: 'Helpful',
            onPressed: () => onChanged(true),
            color: value == true
                ? AppColors.successGreen
                : AppColors.mediumGray,
            icon: const Icon(Iconsax.like_1),
          ),
          IconButton(
            tooltip: 'Not helpful',
            onPressed: () => onChanged(false),
            color: value == false ? AppColors.errorRed : AppColors.mediumGray,
            icon: const Icon(Iconsax.dislike),
          ),
        ],
      ),
    );
  }
}

class _RelatedGuides extends ConsumerWidget {
  const _RelatedGuides({required this.guide, this.articlesOnly = false});

  final LearningGuide guide;
  final bool articlesOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final related = ref.watch(relatedLearningGuidesProvider(guide));

    return related.when(
      data: (items) {
        final filtered = articlesOnly
            ? items.where((item) => item.isArticle).toList()
            : items;
        if (filtered.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              articlesOnly ? 'Related Articles' : 'Related Guides',
              style: AppTypography.subtitle,
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 212,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: filtered.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.sm),
                itemBuilder: (context, index) {
                  return SizedBox(
                    width: 220,
                    child: _LearningGuideCard(guide: filtered[index]),
                  );
                },
              ),
            ),
          ],
        );
      },
      loading: () =>
          const KShimmer(child: SizedBox(height: 104, width: double.infinity)),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}

class _LearningLoadingList extends StatelessWidget {
  const _LearningLoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: const [
        KShimmer(child: SizedBox(height: 220, width: double.infinity)),
        SizedBox(height: AppSpacing.md),
        KShimmer(child: SizedBox(height: 112, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 112, width: double.infinity)),
      ],
    );
  }
}
