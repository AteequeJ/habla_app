import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/supabase.dart';
import '../../profile/data/profile_repository.dart';
import '../../review/data/flashcards_repository.dart';
import '../data/contacts_repository.dart';
import '../domain/contact.dart';
import 'chat_time.dart';

/// Home: the learner's chats, one per character, most recent first.
class ChatsScreen extends ConsumerWidget {
  const ChatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(contactsProvider);
    final level = ref.watch(profileProvider).value?.level;
    final dueCards = ref.watch(cardCountsProvider).value?.due ?? 0;

    // On launch a character may text first; refresh the list when that lands.
    ref.watch(appOpenNudgeProvider);
    ref.listen(appOpenNudgeProvider, (_, next) {
      if (next.value != null) ref.invalidate(contactsProvider);
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chats'),
        actions: [
          if (level != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: ActionChip(
                avatar: const Icon(Icons.school_outlined, size: 18),
                label: Text(level.code),
                tooltip: 'Your level: ${level.label}. Tap to change.',
                onPressed: () => context.push('/level'),
              ),
            ),
          IconButton(
            tooltip: dueCards > 0 ? 'Repasar: $dueCards cards due' : 'Repasar (flashcards)',
            icon: Badge(
              isLabelVisible: dueCards > 0,
              label: Text(dueCards > 99 ? '99+' : '$dueCards'),
              child: const Icon(Icons.style_outlined),
            ),
            onPressed: () async {
              await context.push('/review');
              ref.invalidate(cardCountsProvider);
            },
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(supabaseProvider).auth.signOut(),
          ),
        ],
      ),
      body: contacts.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Could not load your chats.\n$e', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => ref.invalidate(contactsProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (list) => RefreshIndicator(
          onRefresh: () => ref.refresh(contactsProvider.future),
          child: ListView.separated(
            itemCount: list.length,
            separatorBuilder: (_, _) => const Divider(height: 1, indent: 80),
            itemBuilder: (_, i) => _ContactTile(
              contact: list[i],
              onTap: () async {
                await context.push('/chat/${list[i].id}', extra: list[i]);
                ref.invalidate(contactsProvider); // new last message, unread reset
                ref.invalidate(cardCountsProvider); // new cards from words / corrections
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({required this.contact, required this.onTap});
  final Contact contact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final c = contact;
    final hasUnread = c.unread > 0;

    final subtitle = c.lastMessage == null
        ? Text(
            '${c.relationship ?? ''}\nSay hola 👋',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          )
        : Text(
            '${c.lastMessageFromMe ? 'Tú: ' : ''}${c.lastMessage}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: hasUnread ? scheme.onSurface : scheme.onSurfaceVariant,
              fontWeight: hasUnread ? FontWeight.w600 : null,
            ),
          );

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: CircleAvatar(
        radius: 26,
        backgroundColor: scheme.secondaryContainer,
        child: Text(c.avatarEmoji, style: const TextStyle(fontSize: 26)),
      ),
      title: Text('${c.name} ${c.regionFlag}',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: hasUnread ? FontWeight.w700 : null,
          )),
      subtitle: subtitle,
      isThreeLine: c.lastMessage == null,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (c.lastMessageAt != null)
            Text(
              chatListTime(c.lastMessageAt!),
              style: theme.textTheme.labelSmall?.copyWith(
                color: hasUnread ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
          if (hasUnread) ...[
            const SizedBox(height: 4),
            Badge(label: Text('${c.unread}'), backgroundColor: scheme.primary),
          ],
        ],
      ),
    );
  }
}
