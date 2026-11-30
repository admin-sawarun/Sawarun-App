import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_providers.dart';
import '../../profile/data/profile_providers.dart';
import 'block_providers.dart';

/// Users for the Explore screen, filtered by [style] ('All' = no filter).
///
/// Only the style filter runs server-side (a single equality filter, no
/// composite index needed). The text search is applied on the client — this
/// avoids the orderBy + range query that could stall the listener, and lets us
/// match anywhere in the username OR name, not just a prefix.
final exploreUsersProvider =
    StreamProvider.family<List<UserProfile>, String>((ref, style) {
  final me = ref.watch(authStateProvider).value?.uid;
  // Blocked users are hidden from search/explore.
  final blocked = ref.watch(blockedSetProvider);

  Query<Map<String, dynamic>> query =
      FirebaseFirestore.instance.collection('users');
  if (style != 'All') {
    query = query.where('style', isEqualTo: style);
  }

  return query.limit(100).snapshots().map((snap) => snap.docs
      .where((d) => d.id != me && !blocked.contains(d.id))
      .map((d) => UserProfile.fromDoc(d.id, d.data()))
      .toList());
});

/// Trending / popular users for the Explore header: the authors behind the
/// most-liked outfit posts right now. One cheap query (posts ordered by likes)
/// doubles as a popularity ranking — the people whose looks people love most.
final trendingUsersProvider = StreamProvider<List<UserProfile>>((ref) {
  final me = ref.watch(authStateProvider).value?.uid;
  final blocked = ref.watch(blockedSetProvider);

  return FirebaseFirestore.instance
      .collection('posts')
      .orderBy('likes', descending: true)
      .limit(40)
      .snapshots()
      .map((snap) {
    final seen = <String>{};
    final out = <UserProfile>[];
    for (final d in snap.docs) {
      final data = d.data();
      final uid = (data['authorUid'] ?? '').toString();
      final likes = (data['likes'] ?? 0) as int;
      // Only actually-liked posts count as trending; skip me, blocked, dupes.
      if (likes <= 0) break; // list is sorted, so we're past the liked ones
      if (uid.isEmpty || uid == me || blocked.contains(uid) || seen.contains(uid)) {
        continue;
      }
      seen.add(uid);
      out.add(UserProfile(
        uid: uid,
        name: (data['authorName'] ?? 'Savarun User').toString(),
        username: null,
        handle: '',
        email: null,
        phone: null,
        photoURL: (data['authorPhoto'] ?? '').toString(),
        bio: '',
        style: data['style'] as String?,
        wardrobePublic: true,
      ));
      if (out.length >= 12) break;
    }
    return out;
  });
});

/// Client-side text match over username + name (case-insensitive, substring).
List<UserProfile> filterUsersByText(List<UserProfile> users, String text) {
  final t = text.trim().toLowerCase();
  if (t.isEmpty) return users;
  return users.where((u) {
    final username = (u.username ?? '').toLowerCase();
    final name = u.name.toLowerCase();
    return username.contains(t) || name.contains(t);
  }).toList();
}
