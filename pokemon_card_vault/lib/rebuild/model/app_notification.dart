enum NotificationCategory { important, offers }

class AppNotification {
  const AppNotification(
      {required this.id,
      required this.title,
      required this.message,
      required this.category});
  final String id, title, message;
  final NotificationCategory category;
}
