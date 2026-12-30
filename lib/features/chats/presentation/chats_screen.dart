import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../../home/presentation/home_header.dart';
import '../../review/data/flashcards_repository.dart';
import '../data/contacts_repository.dart';
import '../domain/contact.dart';
import 'chat_time.dart';

/// Home tab: the learner's chats, one per character, most recent first.
class ChatsScreen extends ConsumerWidget {
  const ChatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(contactsProvider);

    // On launch a character may text first; refresh the list when that lands.
    ref.watch(appOpenNudgeProvider);
    ref.listen(appOpenNudgeProvider, (_, next) {
      if (next.value != null) ref.invalidate(contactsProvider);
    });

    const header = HomeHeader(title: 'Chats', subtitle: 'Your friends text you in Spanish.');

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: contacts.when(
          loading: () => const Column(
            children: [header, Expanded(child: Center(child: CircularProgressIndicator()))],
          ),
          error: (e, _) => Column(
            children: [
              header,
              Expanded(
                child: ErrorRetry(
                  message: 'Could not load your chats.\n$e',
                  onRetry: () => ref.invalidate(contactsProvider),
                ),
              ),
            ],
          ),
          data: (list) => RefreshIndicator(
            onRefresh: () => ref.refresh(contactsProvider.future),
            child: ListView.builder(
              // Room at the bottom for the floating tab bar.
              padding: const EdgeInsets.only(bottom: 120),
              itemCount: list.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) return header;
                final c = list[i - 1];
                return _ContactTile(
                  contact: c,
                  onTap: () async {
                    await context.push('/chat/${c.id}', extra: c);
                    ref.invalidate(contactsProvider); // new last message, unread reset
                    ref.invalidate(cardCountsProvider); // new cards from words / corrections
                  },
                );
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
    final c = contact;
    final hasUnread = c.unread > 0;

    final preview = c.lastMessage == null
        ? '${c.relationship ?? ''} · Say hola 👋'
        : '${c.lastMessageFromMe ? 'Tú: ' : ''}${c.lastMessage}';

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          children: [
            PastelAvatar(emoji: c.avatarEmoji, color: c.color, size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${c.name} ${c.regionFlag}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      if (c.lastMessageAt != null)
                        Text(
                          chatListTime(c.lastMessageAt!),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: hasUnread ? AppColors.lime : AppColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: hasUnread ? AppColors.text : AppColors.textMuted,
                            fontWeight: hasUnread ? FontWeight.w600 : null,
                          ),
                        ),
                      ),
                      if (hasUnread) ...[
                        const SizedBox(width: 8),
                        Container(
                          constraints: const BoxConstraints(minWidth: 22),
                          height: 22,
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.lime,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Text(
                            '${c.unread}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
