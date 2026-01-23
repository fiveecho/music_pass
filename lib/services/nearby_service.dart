import 'dart:async';
import 'dart:convert';
import 'package:flutter_nearby_connections/flutter_nearby_connections.dart';
import 'package:music_pass/spotify_track.dart';
import 'package:flutter/foundation.dart';


class MusicPassNearbyService {
  final NearbyService _nearby = NearbyService();

  late final String deviceName;

  NearbyService get raw => _nearby;

  Future<void> initNearby({
    required String deviceName,
    required String serviceType,
    Strategy strategy = Strategy.P2P_CLUSTER,
    Function(bool)? callback,
  }) async {
    this.deviceName = deviceName;

    await _nearby.init(
      serviceType: serviceType,
      deviceName: deviceName,
      strategy: strategy,
      callback: (isRunning) {
        if (callback != null) callback(isRunning);
      },
    );

    debugPrint('my devicename: $deviceName');

    // Optionally start advertising & browsing right away
    await _nearby.startAdvertisingPeer();
    await _nearby.startBrowsingForPeers();
  }

  // Only wrap sending / receiving SpotifyTrack
  Future<void> sendTrack(String deviceID, SpotifyTrack track) async {
    final jsonString = json.encode(track.toJson());
    await _nearby.sendMessage(deviceID, jsonString);
  }

  Future<void> stop() async {
    await _nearby.stopAdvertisingPeer();
    await _nearby.stopBrowsingForPeers();
    debugPrint('stopped advertising');
  }

  StreamSubscription onTrackReceived({
    required void Function(SpotifyTrack track) callback,
  }) {
    return _nearby.dataReceivedSubscription(callback: (data) {
      try {
        debugPrint("trying to decode track");
        final map = json.decode(data['message']);
        debugPrint('decoded track, $map');
        final track = SpotifyTrack.fromJson(map);
        // Set receivedAt timestamp when track is received
        final trackWithTimestamp = track.copyWith(receivedAt: DateTime.now());
        callback(trackWithTimestamp);
      } catch (e) {
        debugPrint("error decoding track: $e");
      }
    });
  }
}