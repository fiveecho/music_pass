import 'dart:convert';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'spotify_track.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

String generateCodeVerifier() {
  const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~';
  final rand = Random.secure();
  return List.generate(64, (_) => chars[rand.nextInt(chars.length)]).join();
}

String generateCodeChallenge(String verifier) {
  final bytes = utf8.encode(verifier);
  final digest = sha256.convert(bytes);
  return base64UrlEncode(digest.bytes).replaceAll('=', '');
}

class SpotifyUnauthorizedException implements Exception {
  @override
  String toString() => 'SpotifyUnauthorizedException: Spotify token expired or invalid';
}

class NoTrackPlayingException implements Exception {
  @override
  String toString() => 'No track currently playing';
}


class SpotifyAuthService {
  static final String clientId = dotenv.env['SPOTIFY_CLIENT_ID']!;
  static const String redirectUri = 'musicpass://callback';
  static String? _accessToken;

  static const List<String> scopes = [
    'user-read-currently-playing',
    'user-read-playback-state',
    'user-read-recently-played',
  ];

  static String? _codeVerifier;

  static Future<bool> login() async {
    try {
      _codeVerifier = generateCodeVerifier();
      final codeChallenge = generateCodeChallenge(_codeVerifier!);

      final authUrl =
          'https://accounts.spotify.com/authorize'
          '?response_type=code'
          '&client_id=$clientId'
          '&redirect_uri=$redirectUri'
          '&scope=${scopes.join(' ')}'
          '&code_challenge_method=S256'
          '&code_challenge=$codeChallenge';

      final result = await FlutterWebAuth2.authenticate(
        url: authUrl,
        callbackUrlScheme: 'musicpass',
      );

      final code = Uri.parse(result).queryParameters['code'];
      if (code == null) return false;

      await _exchangeCodeForToken(code);
      return _accessToken != null; // true if login worked
    } 
    catch (e) {
      debugPrint('Login failed: $e');
      return false;
    }
  }


  static Future<void> _exchangeCodeForToken(String code) async {
    final tokenUrl = Uri.parse('https://accounts.spotify.com/api/token');

    final response = await http.post(
      tokenUrl,
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: {
        'grant_type': 'authorization_code',
        'code': code,
        'redirect_uri': redirectUri,
        'client_id': clientId,
        'code_verifier': _codeVerifier!,
      },
    );

    final data = json.decode(response.body);

    _accessToken = data['access_token'];
    final refreshToken = data['refresh_token'];
    final expiresIn = data['expires_in'];

    debugPrint('==============================');
    debugPrint('ACCESS TOKEN: $_accessToken');
    debugPrint('REFRESH TOKEN: $refreshToken');
    debugPrint('EXPIRES IN: $expiresIn');
    debugPrint('==============================');
  }

  static Future<SpotifyTrack?> getActiveTrack() async {
    final url = Uri.parse('https://api.spotify.com/v1/me/player/currently-playing');

    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $_accessToken',
      },
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return SpotifyTrack.fromJson(data['item']);
    } 
    else if (response.statusCode == 401) {
      debugPrint('Error: ${response.statusCode}, authorisation token expired.');
      throw SpotifyUnauthorizedException();
    }
    else if (response.statusCode == 204) {
      debugPrint('Nothing currently playing'); 
      // throw NoTrackPlayingException();
      return getMostRecentTrack();
    }
    else {
      debugPrint('Error: Unknown error: ${response.statusCode}, ${response.body}, ${response.reasonPhrase}');
      throw Exception('Spotify API error: ${response.statusCode}');
    }
  }

  static Future<SpotifyTrack?> getMostRecentTrack() async {
    final url = Uri.parse('https://api.spotify.com/v1/me/player/recently-played?limit=1');
    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $_accessToken',
      },
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return SpotifyTrack.fromJson(data['items'][0]['track']);
    }

    else if (response.statusCode == 401) {
      debugPrint('Error: ${response.statusCode}, authorisation token expired.');
      throw SpotifyUnauthorizedException();
    }
    else {
      debugPrint('Error: Unknown error: ${response.statusCode}, ${response.body}, ${response.reasonPhrase}');
      throw Exception('Spotify API error: ${response.statusCode}');
    }
  }

}



