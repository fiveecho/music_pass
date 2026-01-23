class SpotifyTrack {
  final String id;
  final String name;
  final String artist;
  final String albumArtUrl;

  SpotifyTrack({
    required this.id,
    required this.name,
    required this.artist,
    required this.albumArtUrl,
  });

  factory SpotifyTrack.fromJson(Map<String, dynamic> item) {
    // final item = json['item'];

    final id = item['id'];
    final name = item['name'];
    final artist = item['artists'][0]['name'];
    final albumArtUrl = item['album']['images'][0]['url'];

    return SpotifyTrack(
      id: id,
      name: name,
      artist: artist,
      albumArtUrl: albumArtUrl,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      // Match Spotify track json structure
      'name': name,
      'artists': [{'name': artist}],
      'album':{'images':[{'url':albumArtUrl}]},
      'id': id,
    };
  }
}