import 'package:flutter/material.dart';
import 'dart:async';
import 'auth.dart';
import 'spotify_track.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'services/nearby_service.dart';
import 'package:flutter_nearby_connections/flutter_nearby_connections.dart';

enum AuthStatus { unauthenticated, authenticated, error }

class AppState {
  static AuthStatus authStatus = AuthStatus.unauthenticated;
}

Future <void> main() async{
  await dotenv.load(fileName: ".env");
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MusicPass',
      theme: ThemeData(
        
        colorScheme: .fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const MyHomePage(title: 'MusicPass'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {

  bool _isLoading = false;

  void setLoading(bool value) {
    setState(() {
      _isLoading = value;
    });
  }
  // To avoid having to write setState every time


  Future<void> _handleLogin() async {
    setLoading(true);

    final success = await SpotifyAuthService.login();

    setLoading(false);

    // Update authentication status

    setState(() {
      if (success) {
        AppState.authStatus = AuthStatus.authenticated;
      } else {
        AppState.authStatus = AuthStatus.unauthenticated;
      }
    });
  }


  // Gets users current/most recent track based on if currently listening
  Future<SpotifyTrack?> _getCurrentTrack(BuildContext context) async 
  {
    setLoading(true);
    String message;
    try {
      final track = await SpotifyAuthService.getActiveTrack();
      setLoading(false);
      return track;
    } 
    catch (e) {
      setLoading(false);
      if (e is SpotifyUnauthorizedException) {
        setState(() {
          AppState.authStatus = AuthStatus.unauthenticated;
        });
        message = 'Session expired. Please log in again.';
      } 
      else if (e is NoTrackPlayingException) {
        message = 'No track currently playing.';
      } 
      else {
        message = e.toString(); // generic error
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: Colors.redAccent),
        );
      }
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        _buildMainContent(),
        if (_isLoading) _buildLoadingOverlay(),
      ],
    );
    
  }


// Loading overlay
  Widget _buildLoadingOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.5),
        child: const Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      ),
    );
  } 

  Widget _buildMainContent() {
    Widget page;
    switch (AppState.authStatus) {
      case AuthStatus.unauthenticated:
        page = LoginPage(onLogin: _handleLogin);
        break;
      case AuthStatus.authenticated:
        page = ActivityPage(getCurrentTrack: (context) => _getCurrentTrack(context));
        break;
      default:
        throw UnimplementedError('widget for authStatus not found');
    }
    
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(widget.title),
      ),
      body: Center(
        child: page,
      ),
      
    );
  }
}


// Login page widget --> handle authentication/reauthentication
class LoginPage extends StatelessWidget {
  
  final Future<void> Function() onLogin;

  const LoginPage({
    super.key, 
    required this.onLogin,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: .center,
      children: [
        const Text('Click here to login to Spotify:'),
        ElevatedButton(
          onPressed: () async {
            await onLogin();
          }, 
          child: const Icon(Icons.audiotrack_rounded)
        ),
      ],
    );
  }
}

class ActivityPage extends StatefulWidget {
  final Future<SpotifyTrack?> Function(dynamic) getCurrentTrack;
  const ActivityPage({super.key, required this.getCurrentTrack});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  
  SpotifyTrack? currentTrack;
  Timer? refreshTimer;
  late final MusicPassNearbyService nearbyService;
  StreamSubscription? _trackSub;
  late StreamSubscription? _deviceSub;
  Set<String> connectedPeerIds = {};

  late String? myName;

  List<SpotifyTrack> receivedTracks = [];


  // Auto-refresh for current track retrieval
  void _startAutoRefresh() {
    refreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _loadCurrentTrack(),
    );
  }

  // Function to load current/recently listened 
  void _loadCurrentTrack() async {
    SpotifyTrack? fetchedTrack = await widget.getCurrentTrack(context);
    setState(() {
      currentTrack = fetchedTrack;
    });
    if (currentTrack == null) {
      debugPrint('error in fetching current track');
      String? status = AppState.authStatus.toString();
      debugPrint(status);
    }
    // else {
    //   String? name = currentTrack?.name;
    //   debugPrint(name);
    // }
  }

  // Receive track via message, add to list of tracks
  void _listenForTracks() {
    _trackSub = nearbyService.onTrackReceived(
      callback: (track) {
        if (!mounted) return;

        setState(() {
          receivedTracks.insert(0, track);
          debugPrint('track received!');
          debugPrint('received track name: ${track.name}');
          debugPrint('first track in list: ${receivedTracks[0].name}');
        });
      },
    );
  }


  @override
  void initState() {
    debugPrint('made it to init');
    super.initState();

    nearbyService = MusicPassNearbyService();

    _initNearby();
    debugPrint('made it past init, loading name and track');
    final myName = nearbyService.deviceName;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCurrentTrack();
    });
    debugPrint('loaded current track i hope');
    _listenForDeviceState(myName);
    _listenForTracks();
    _startAutoRefresh();
  }

  Future<void> _initNearby() async {
    await nearbyService.initNearby(
      deviceName: 'MusicPass-${DateTime.now().millisecondsSinceEpoch}',
      serviceType: 'mp-connection',
    );
  }

  void _onPeerConnected(Device device) {
    connectedPeerIds.add(device.deviceId);
    if (currentTrack == null) return;

    nearbyService.sendTrack(
      device.deviceId,
      currentTrack!,
    );
  }


  void _listenForDeviceState(String? selfName) {
    _deviceSub = nearbyService.raw.stateChangedSubscription(
      callback: (devices) {
        for (final device in devices) {
          debugPrint('device in list: ${device.deviceName}');
          if (device.state == SessionState.notConnected) {
            if (selfName!.compareTo(device.deviceName) < 0){
              nearbyService.raw.invitePeer(
                deviceID: device.deviceId,
                deviceName: device.deviceName,
              );
            }
            else if (selfName.compareTo(device.deviceName) == 0) {
              debugPrint('ruhroh identical device names');
            }
          }

          if (device.state == SessionState.connected) {
            _onPeerConnected(device);
          }
        }
      },
    );
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    _deviceSub?.cancel();
    _trackSub?.cancel();
    nearbyService.stop();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: .center,
          children: [
            Text('Received tracks:'),
            const SizedBox(height: 10),
            receivedTracks.isNotEmpty
            ? Expanded(
              child: ListView.builder(
                  itemCount: receivedTracks.length,
                  itemBuilder: (_, index) {
                    final track = receivedTracks[index];
                    return ListTile(
                      title: Text(track.name),
                      subtitle: Text(track.artist),
                    );
                  },
                ),
            )
            : const Center(child: Text('No items')),
            const SizedBox(height: 10),
            Text('Your current track:'),
            const SizedBox(height: 10),
            currentTrack == null
            ? const Text('No track loaded yet')
            : Column(
                children: [
                  Image.network(
                    currentTrack!.albumArtUrl,
                    width: 200,  
                    height: 200,
                    fit: BoxFit.cover,
                  ),
                  const SizedBox(height: 10),
                  Text('Track: ${currentTrack!.name}'),
                  Text('Artist: ${currentTrack!.artist}'),
                ],
              ),
            // const SizedBox(height: 20),
            // ElevatedButton(
            //   onPressed: () async {
            //     debugPrint('Button pushed.');
                
            //     SpotifyTrack? fetchedTrack = await widget.getCurrentTrack(context);

            //     setState(() {
            //       currentTrack = fetchedTrack;
            //     });
                
            //     if (currentTrack == null) {
            //       debugPrint('error in fetching current track');
            //       String? status = AppState.authStatus.toString();
            //       debugPrint(status);
            //     }
            //     else {
            //       String? name = currentTrack?.name;
            //       debugPrint(name);
            //     }
            //   }, 
            //   child: Text('Get current track')
            // ),
          ],
        ),
      ),
    );
  }
}

