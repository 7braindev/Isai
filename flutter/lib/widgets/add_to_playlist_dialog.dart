// add_to_playlist_dialog.dart
// Port of AddToPlaylistDialog.kt
// Dialog allowing user to add a song to existing playlists or create a new playlist

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import '../providers/home_provider.dart';
import '../theme/app_theme.dart';

class AddToPlaylistDialog extends ConsumerStatefulWidget {
  final Song song;

  const AddToPlaylistDialog({super.key, required this.song});

  static Future<void> show(BuildContext context, Song song) {
    return showDialog(
      context: context,
      builder: (ctx) => AddToPlaylistDialog(song: song),
    );
  }

  @override
  ConsumerState<AddToPlaylistDialog> createState() => _AddToPlaylistDialogState();
}

class _AddToPlaylistDialogState extends ConsumerState<AddToPlaylistDialog> {
  bool _isCreatingNew = false;
  final TextEditingController _nameController = TextEditingController();
  bool _isPublic = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final libraryState = ref.watch(libraryProvider);
    final playlists = libraryState.playlists;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dialogBg = isDark ? AppTheme.surface : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? AppTheme.onSurfaceVariant : const Color(0xFF64748B);
    final fieldBg = isDark ? AppTheme.surfaceVariant : const Color(0xFFF1F5F9);
    final dividerColor = isDark ? AppTheme.divider : const Color(0xFFE2E8F0);

    return AlertDialog(
      backgroundColor: dialogBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Add to Playlist',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.song.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: _isCreatingNew
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _nameController,
                    autofocus: true,
                    style: TextStyle(color: textPrimary),
                    decoration: InputDecoration(
                      labelText: 'New Playlist Name',
                      labelStyle: TextStyle(color: textSecondary),
                      hintText: 'e.g. My Favorites',
                      hintStyle: TextStyle(color: textSecondary.withValues(alpha: 0.6)),
                      filled: true,
                      fillColor: fieldBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: dividerColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Privacy Setting:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _isPublic = false),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                            decoration: BoxDecoration(
                              color: !_isPublic
                                  ? AppTheme.primary.withValues(alpha: 0.15)
                                  : fieldBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: !_isPublic ? AppTheme.primary : dividerColor,
                                width: 1.2,
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text('🔒 '),
                                    Text(
                                      'Private',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: !_isPublic ? AppTheme.primary : textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Only you',
                                  style: TextStyle(fontSize: 10, color: textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _isPublic = true),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                            decoration: BoxDecoration(
                              color: _isPublic
                                  ? AppTheme.secondary.withValues(alpha: 0.15)
                                  : fieldBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _isPublic ? AppTheme.secondary : dividerColor,
                                width: 1.2,
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text('🌐 '),
                                    Text(
                                      'Public',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: _isPublic ? AppTheme.secondary : textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Shareable',
                                  style: TextStyle(fontSize: 10, color: textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.add_rounded, color: AppTheme.primary),
                    ),
                    title: Text(
                      'Create New Playlist',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    onTap: () => setState(() => _isCreatingNew = true),
                  ),
                  Divider(color: dividerColor),
                  if (playlists.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'No playlists created yet.\nTap above to create one!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: textSecondary, fontSize: 13),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 250),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: playlists.length,
                        itemBuilder: (ctx, i) {
                          final pl = playlists[i];
                          final hasSong = pl.songs.any((s) => s.videoId == widget.song.videoId);

                          return ListTile(
                            leading: Icon(
                              pl.isPublic ? Icons.public_rounded : Icons.lock_outline_rounded,
                              color: textSecondary,
                              size: 20,
                            ),
                            title: Text(
                              pl.name,
                              style: TextStyle(
                                color: textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${pl.songs.length} songs',
                              style: TextStyle(
                                color: textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            trailing: hasSong
                                ? const Icon(Icons.check_circle_rounded, color: AppTheme.primary)
                                : Icon(Icons.add_circle_outline_rounded, color: textSecondary.withValues(alpha: 0.5)),
                            onTap: () async {
                              if (hasSong) {
                                await ref
                                    .read(libraryProvider.notifier)
                                    .removeSongFromPlaylist(pl.id, widget.song.videoId);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Removed from ${pl.name}')),
                                  );
                                }
                              } else {
                                await ref
                                    .read(libraryProvider.notifier)
                                    .addSongToPlaylist(pl.id, widget.song);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Added to ${pl.name}')),
                                  );
                                }
                              }
                              if (context.mounted) Navigator.of(context).pop();
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            if (_isCreatingNew) {
              setState(() => _isCreatingNew = false);
            } else {
              Navigator.of(context).pop();
            }
          },
          child: Text(
            _isCreatingNew ? 'Back' : 'Cancel',
            style: TextStyle(color: textSecondary),
          ),
        ),
        if (_isCreatingNew)
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final name = _nameController.text.trim();
              if (name.isNotEmpty) {
                final newPl = await ref
                    .read(libraryProvider.notifier)
                    .createPlaylist(name, isPublic: _isPublic);
                await ref
                    .read(libraryProvider.notifier)
                    .addSongToPlaylist(newPl.id, widget.song);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Created "$name" & added song')),
                  );
                  Navigator.of(context).pop();
                }
              }
            },
            child: const Text('Create & Add', style: TextStyle(color: Colors.white)),
          ),
      ],
    );
  }
}
