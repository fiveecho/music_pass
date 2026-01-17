import 'dart:async';
import 'dart:convert';
import 'package:flutter_nearby_connections_plus/flutter_nearby_connections_plus.dart';
import 'package:music_pass/spotify_track.dart';
import 'package:flutter/foundation.dart';


class MusicPassNearbyService {
  final NearbyService _nearby = NearbyService();

  Future<void> initNearby({
    required String deviceName,
    required String serviceType,
    Strategy strategy = Strategy.P2P_CLUSTER,
    Function(bool)? callback,
  }) async {
    await _nearby.init(
      serviceType: serviceType,
      deviceName: deviceName,
      strategy: strategy,
      callback: (isRunning) {
        if (callback != null) callback(isRunning);
      },
    );

    // Optionally start advertising & browsing right away
    await _nearby.startAdvertisingPeer();
    await _nearby.startBrowsingForPeers();
  }

  // Only wrap sending / receiving SpotifyTrack
  Future<void> sendTrack(String deviceID, SpotifyTrack track) async {
    final jsonString = jsonEncode(track.toJson());
    await _nearby.sendMessage(deviceID, jsonString);
  }

  StreamSubscription onTrackReceived({
    required void Function(SpotifyTrack track) callback,
  }) {
    return _nearby.dataReceivedSubscription(callback: (data) {
      try {
        final map = jsonDecode(data['message']);
        final track = SpotifyTrack.fromJson(map);
        callback(track);
      } catch (e) {
        debugPrint("Error decoding track: $e");
      }
    });
  }
}