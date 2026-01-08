class SpotifyTrack {
  final String name;
  final String artist;
  final String albumArtUrl;

  SpotifyTrack({
    required this.name,
    required this.artist,
    required this.albumArtUrl,
  });

  factory SpotifyTrack.fromJson(Map<String, dynamic> json) {
    final item = json['item'];

    final name = item['name'];
    final artist = item['artists'][0]['name'];
    final albumArtUrl = item['album']['images'][0]['url'];

    return SpotifyTrack(
      name: name,
      artist: artist,
      albumArtUrl: albumArtUrl,
    );
  }
}