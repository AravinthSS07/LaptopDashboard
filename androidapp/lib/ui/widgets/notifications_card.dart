import 'package:flutter/material.dart';

import '../../models/notification_model.dart';
import '../../theme/tonal_theme.dart';

class NotificationsCard extends StatelessWidget {
  final List<NotificationModel> notifications;
  final VoidCallback onClearAll;
  final ValueChanged<int> onDismiss;

  const NotificationsCard({
    super.key,
    required this.notifications,
    required this.onClearAll,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: TonalTheme.surfaceContainer,
        borderRadius: BorderRadius.circular(TonalTheme.radiusContainer),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Bell Icon, Title, Badge, Clear All Pill
          Row(
            children: [
              const Icon(
                Icons.notifications_active_outlined,
                color: TonalTheme.primaryContainer,
                size: 20,
              ),
              const SizedBox(width: 6),
              const Flexible(
                child: Text(
                  'Notifications',
                  style: TextStyle(
                    color: TonalTheme.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: TonalTheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${notifications.length}',
                  style: const TextStyle(
                    color: TonalTheme.onPrimaryContainer,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    fontFeatures: TonalTheme.tabularFigures,
                  ),
                ),
              ),
              const Spacer(),
              if (notifications.isNotEmpty)
                TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: TonalTheme.surfaceContainerHigh,
                    foregroundColor: TonalTheme.onSurfaceVariant,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: onClearAll,
                  child: const Text(
                    'Clear All',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Scrollable List or Empty State
          Expanded(
            child: notifications.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.notifications_off_outlined,
                          size: 36,
                          color: TonalTheme.outlineVariant,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'No new notifications',
                          style: TextStyle(
                            color: TonalTheme.outline,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: notifications.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = notifications[index];
                      return Container(
                        padding: const EdgeInsets.all(12.0),
                        decoration: BoxDecoration(
                          color: TonalTheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(
                            TonalTheme.radiusNotificationItem,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // App Icon Badge
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: TonalTheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.chat_bubble_outline,
                                color: TonalTheme.primaryContainer,
                                size: 16,
                              ),
                            ),
                            const SizedBox(width: 10),

                            // Notification Content
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.app,
                                          style: const TextStyle(
                                            color: TonalTheme.primaryContainer,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        item.relativeTime,
                                        style: const TextStyle(
                                          color: TonalTheme.outline,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (item.title.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      item.title,
                                      style: const TextStyle(
                                        color: TonalTheme.onSurface,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                  if (item.body.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      item.body,
                                      style: const TextStyle(
                                        color: TonalTheme.onSurfaceVariant,
                                        fontSize: 12,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ],
                              ),
                            ),

                            // Dismiss Button
                            IconButton(
                              icon: const Icon(
                                Icons.close,
                                size: 16,
                                color: TonalTheme.outline,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              onPressed: () => onDismiss(item.id),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
