import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../data/feed_providers.dart';
import '../data/report_service.dart';
import 'report_sheet.dart';

/// The home feed of outfit posts from people you follow (Module 3).
/// Renders nothing until there's at least one post, so an empty feed doesn't
/// clutter the analyzer-focused home screen.
class FeedSection extends ConsumerWidget {
  const FeedSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(homeFeedProvider);

    return feed.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (posts) {
        if (posts.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'From People You Follow',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 12),
            for (final post in posts) _PostCard(post: post),
          ],
        );
      },
    );
  }
}

class _PostCard extends ConsumerWidget {
  const _PostCard({required this.post});
  final OutfitPost post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author row.
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // Avatar + name together open the author's profile.
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: post.authorUid.isEmpty
                        ? null
                        : () => context.push(Routes.otherProfile,
                            extra: post.authorUid),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: AppColors.surface,
                          backgroundImage: post.authorPhoto.isNotEmpty
                              ? NetworkImage(post.authorPhoto)
                              : null,
                          child: post.authorPhoto.isEmpty
                              ? const Icon(Icons.person_outline_rounded,
                                  size: 18, color: AppColors.inkMuted)
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            post.authorName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (post.fitScore != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${post.fitScore}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                if (post.authorUid != FirebaseAuth.instance.currentUser?.uid)
                  _PostMenu(post: post),
              ],
            ),
          ),
          // Photo.
          if (post.imageUrl.isNotEmpty)
            AspectRatio(
              aspectRatio: 1,
              child: Image.network(
                post.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: AppColors.surface,
                  child: const Icon(Icons.broken_image_outlined,
                      color: AppColors.inkMuted),
                ),
              ),
            ),
          // Like row + caption.
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 14, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _LikeButton(post: post),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      post.caption,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Shop this look — brand buy-links added by the author.
          if (post.productLinks.isNotEmpty)
            _ShopThisLook(links: post.productLinks),
        ],
      ),
    );
  }
}

/// A "Shop this look" row: a tappable chip per brand link that opens the
/// brand's product page so viewers can buy the items in the photo.
class _ShopThisLook extends StatelessWidget {
  const _ShopThisLook({required this.links});
  final List<ProductLink> links;

  Future<void> _open(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    final ok = uri != null &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this link')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.shopping_bag_outlined,
                  size: 16, color: AppColors.ink),
              SizedBox(width: 6),
              Text(
                'Shop this look',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final l in links)
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _open(context, l.url),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.primary, width: 1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l.brand.isEmpty ? 'Shop' : l.brand,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Icon(Icons.north_east_rounded,
                            size: 14, color: AppColors.primary),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Heart toggle showing the live like count (popularity).
class _LikeButton extends ConsumerWidget {
  const _LikeButton({required this.post});
  final OutfitPost post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liked = ref.watch(hasLikedProvider(post.id)).value ?? false;

    return TextButton.icon(
      onPressed: () async {
        try {
          await ref.read(feedRepoProvider).toggleLike(post.id, !liked);
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Could not update like: $e')),
            );
          }
        }
      },
      style: TextButton.styleFrom(
        foregroundColor: liked ? AppColors.danger : AppColors.inkMuted,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 36),
      ),
      icon: Icon(
        liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        size: 18,
      ),
      label: Text(
        '${post.likes}',
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Overflow menu on someone else's post — currently just "Report".
class _PostMenu extends StatelessWidget {
  const _PostMenu({required this.post});
  final OutfitPost post;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_horiz_rounded, color: AppColors.inkMuted),
      padding: EdgeInsets.zero,
      onSelected: (_) => showReportSheet(
        context,
        targetType: ReportTarget.post,
        targetId: post.id,
        targetUid: post.authorUid,
      ),
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: 'report',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.flag_outlined),
            title: Text('Report post'),
          ),
        ),
      ],
    );
  }
}
