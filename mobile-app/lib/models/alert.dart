class Alert {
  final String id;
  final String cameraId;
  final DateTime timestamp;
  final double initialConfidence;
  final bool isVerifiedThreat;
  final String? aiDescription;
  final String status;
  final String? snapshotUrl;
  final String? videoClipUrl;

  Alert({
    required this.id,
    required this.cameraId,
    required this.timestamp,
    required this.initialConfidence,
    required this.isVerifiedThreat,
    this.aiDescription,
    required this.status,
    this.snapshotUrl,
    this.videoClipUrl,
  });

  factory Alert.fromJson(Map<String, dynamic> json) {
    return Alert(
      id: json['id'],
      cameraId: json['camera_id'],
      timestamp: DateTime.parse(json['timestamp']),
      initialConfidence: (json['initial_confidence'] as num).toDouble(),
      isVerifiedThreat: json['is_verified_threat'] ?? false,
      aiDescription: json['ai_description'],
      status: json['status'] ?? 'pending',
      snapshotUrl: json['snapshot_url'],
      videoClipUrl: json['video_clip_url'],
    );
  }

  String get timeAgo {
    final difference = DateTime.now().difference(timestamp);
    
    if (difference.inSeconds < 60) {
      return '${difference.inSeconds}s atrás';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m atrás';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h atrás';
    } else {
      return '${difference.inDays}d atrás';
    }
  }
}
