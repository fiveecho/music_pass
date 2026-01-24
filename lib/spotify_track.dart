class SpotifyTrack {
  final String id;
  final String name;
  final String artist;
  final String albumArtUrl;
  final DateTime? receivedAt;

  SpotifyTrack({
    required this.id,
    required this.name,
    required this.artist,
    required this.albumArtUrl,
    this.receivedAt,
  });

  factory SpotifyTrack.fromJson(Map<String, dynamic> item) {
    final id = item['id'];
    final name = item['name'];
    final artist = item['artists'][0]['name'];
    final albumArtUrl = item['album']['images'][0]['url'];
    final receivedAt = item['receivedAt'] != null
        ? DateTime.tryParse(item['receivedAt'])
        : null;

    return SpotifyTrack(
      id: id,
      name: name,
      artist: artist,
      albumArtUrl: albumArtUrl,
      receivedAt: receivedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'artists': [{'name': artist}],
      'album': {'images': [{'url': albumArtUrl}]},
      'id': id,
      if (receivedAt != null) 'receivedAt': receivedAt!.toIso8601String(),
    };
  }

  /// Returns a copy of this track with the given receivedAt timestamp
  SpotifyTrack copyWith({DateTime? receivedAt}) {
    return SpotifyTrack(
      id: id,
      name: name,
      artist: artist,
      albumArtUrl: albumArtUrl,
      receivedAt: receivedAt ?? this.receivedAt,
    );
  }

  /// Returns a relative time string like "Just now", "2 min ago", "1 hour ago"
  String formattedTime() {
    if (receivedAt == null) return '';

    final now = DateTime.now();
    final difference = now.difference(receivedAt!);

    if (difference.inSeconds < 60) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      final minutes = difference.inMinutes;
      return '$minutes min ago';
    } else if (difference.inHours < 24) {
      final hours = difference.inHours;
      return hours == 1 ? '1 hour ago' : '$hours hours ago';
    } else {
      final days = difference.inDays;
      return days == 1 ? '1 day ago' : '$days days ago';
    }
  }

  /// Returns the Spotify URL for this track
  String get spotifyUrl => 'https://open.spotify.com/track/$id';
}