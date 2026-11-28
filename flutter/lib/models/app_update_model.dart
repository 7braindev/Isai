// app_update_model.dart
// Model representation for in-app software updates

class AppUpdateModel {
  final int latestVersionCode;
  final String latestVersionName;
  final int minRequiredVersionCode;
  final String updateTitle;
  final String updateMessage;
  final List<String> releaseNotes;
  final String downloadUrl;
  final bool isForceUpdate;
  final String targetMode; // "ALL", "TESTERS_ONLY", "BETA", "SPECIFIC_USERS"
  final List<String> targetEmails;
  final List<String> targetUserIds;

  const AppUpdateModel({
    this.latestVersionCode = 1,
    this.latestVersionName = '1.0.0',
    this.minRequiredVersionCode = 1,
    this.updateTitle = 'New Update Available! 🚀',
    this.updateMessage = 'A fresh version of ISAI is ready with new features and improvements.',
    this.releaseNotes = const [],
    this.downloadUrl = '',
    this.isForceUpdate = false,
    this.targetMode = 'ALL',
    this.targetEmails = const [],
    this.targetUserIds = const [],
  });

  factory AppUpdateModel.fromJson(Map<String, dynamic> json) {
    return AppUpdateModel(
      latestVersionCode: (json['latestVersionCode'] as num?)?.toInt() ?? 1,
      latestVersionName: json['latestVersionName']?.toString() ?? '1.0.0',
      minRequiredVersionCode: (json['minRequiredVersionCode'] as num?)?.toInt() ?? 1,
      updateTitle: json['updateTitle']?.toString() ?? 'New Update Available! 🚀',
      updateMessage: json['updateMessage']?.toString() ??
          'A fresh version of ISAI is ready with new features and improvements.',
      releaseNotes: (json['releaseNotes'] as List?)
              ?.map((e) => e?.toString() ?? '')
              .where((e) => e.isNotEmpty)
              .toList() ??
          const [],
      downloadUrl: json['downloadUrl']?.toString() ?? '',
      isForceUpdate: json['isForceUpdate'] as bool? ?? false,
      targetMode: (json['targetMode']?.toString() ?? 'ALL').toUpperCase().trim(),
      targetEmails: (json['targetEmails'] as List?)
              ?.map((e) => e?.toString().trim().toLowerCase() ?? '')
              .where((e) => e.isNotEmpty)
              .toList() ??
          const [],
      targetUserIds: (json['targetUserIds'] as List?)
              ?.map((e) => e?.toString().trim() ?? '')
              .where((e) => e.isNotEmpty)
              .toList() ??
          const [],
    );
  }

  AppUpdateModel copyWith({
    int? latestVersionCode,
    String? latestVersionName,
    int? minRequiredVersionCode,
    String? updateTitle,
    String? updateMessage,
    List<String>? releaseNotes,
    String? downloadUrl,
    bool? isForceUpdate,
    String? targetMode,
    List<String>? targetEmails,
    List<String>? targetUserIds,
  }) {
    return AppUpdateModel(
      latestVersionCode: latestVersionCode ?? this.latestVersionCode,
      latestVersionName: latestVersionName ?? this.latestVersionName,
      minRequiredVersionCode:
          minRequiredVersionCode ?? this.minRequiredVersionCode,
      updateTitle: updateTitle ?? this.updateTitle,
      updateMessage: updateMessage ?? this.updateMessage,
      releaseNotes: releaseNotes ?? this.releaseNotes,
      downloadUrl: downloadUrl ?? this.downloadUrl,
      isForceUpdate: isForceUpdate ?? this.isForceUpdate,
      targetMode: targetMode ?? this.targetMode,
      targetEmails: targetEmails ?? this.targetEmails,
      targetUserIds: targetUserIds ?? this.targetUserIds,
    );
  }
}
