import 'package:flutter/material.dart';

import '../../domain/entities/announcement.dart';

/// Satu baris daftar pengumuman.
///
/// Dipisah dari [AnnouncementList] supaya:
/// - bisa dipakai `const` (ikon & layout tidak dibuat ulang),
/// - dibungkus [RepaintBoundary] sehingga repaint satu baris tidak
///   memicu repaint seluruh daftar.
class AnnouncementTile extends StatelessWidget {
  const AnnouncementTile({
    super.key,
    required this.announcement,
    required this.onTap,
  });

  final Announcement announcement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ListTile(
        leading: const Icon(Icons.campaign),
        title: Text(announcement.title),
        subtitle: Text(announcement.body),
        onTap: onTap,
      ),
    );
  }
}
