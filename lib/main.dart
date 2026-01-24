import 'package:flutter/material.dart';
import 'dart:async';
import 'auth.dart';
import 'spotify_track.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'services/nearby_service.dart';
import 'package:flutter_nearby_connections/flutter_nearby_connections.dart';
import 'package:url_launcher/url_launcher.dart';

enum AuthStatus { unauthenticated, authenticated, error }

class AppState {
  static AuthStatus authStatus = AuthStatus.unauthenticated;
}

// Spotify brand colors
const spotifyGreen = Color(0xFF1DB954);
const spotifyBlack = Color(0xFF121212);
const spotifyDarkGrey = Color(0xFF282828);
const spotifyLightGrey = Color(0xFFB3B3B3);

Future<void> main() async {
  await dotenv.load(fileName: ".env");
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MusicPass',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: spotifyBlack,
        colorScheme: ColorScheme.dark(
          primary: Colors.deepPurple,
          secondary: spotifyGreen,
          surface: spotifyDarkGrey,
        ),
        cardTheme: CardThemeData(
          color: spotifyDarkGrey,
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: spotifyBlack,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: Colors.white),
          bodyMedium: TextStyle(color: Colors.white),
          bodySmall: TextStyle(color: spotifyLightGrey),
        ),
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

  Future<void> _handleLogin() async {
    setLoading(true);

    final success = await SpotifyAuthService.login();

    setLoading(false);

    setState(() {
      if (success) {
        AppState.authStatus = AuthStatus.authenticated;
      } else {
        AppState.authStatus = AuthStatus.unauthenticated;
      }
    });
  }

  Future<SpotifyTrack?> _getCurrentTrack(BuildContext context) async {
    setLoading(true);
    String message;
    try {
      final track = await SpotifyAuthService.getActiveTrack();
      setLoading(false);
      return track;
    } catch (e) {
      setLoading(false);
      if (e is SpotifyUnauthorizedException) {
        setState(() {
          AppState.authStatus = AuthStatus.unauthenticated;
        });
        message = 'Session expired. Please log in again.';
      } else if (e is NoTrackPlayingException) {
        message = 'No track currently playing.';
      } else {
        message = e.toString();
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

  Widget _buildLoadingOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.7),
        child: const Center(
          child: CircularProgressIndicator(color: spotifyGreen),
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
        page = ActivityPage(
            getCurrentTrack: (context) => _getCurrentTrack(context));
        break;
      default:
        throw UnimplementedError('widget for authStatus not found');
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.music_note, color: Colors.deepPurple.shade300),
            const SizedBox(width: 8),
            Text(widget.title),
          ],
        ),
      ),
      body: page,
    );
  }
}

// Login page widget
class LoginPage extends StatelessWidget {
  final Future<void> Function() onLogin;

  const LoginPage({
    super.key,
    required this.onLogin,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // App icon
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.deepPurple, Colors.deepPurple.shade300],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: Colors.deepPurple.withValues(alpha: 0.4),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                Icons.music_note_rounded,
                size: 60,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 40),
            // App name
            const Text(
              'MusicPass',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            // Subtitle
            Text(
              'Discover what people around you\nare listening to',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade400,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 60),
            // Spotify connect button
            ElevatedButton(
              onPressed: () async {
                await onLogin();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: spotifyGreen,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                elevation: 4,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.audiotrack_rounded, size: 24),
                  SizedBox(width: 12),
                  Text(
                    'Connect with Spotify',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
  Timer? uiRefreshTimer;
  late final MusicPassNearbyService nearbyService;
  StreamSubscription? _trackSub;
  late StreamSubscription? _deviceSub;
  Set<String> connectedPeerIds = {};

  late String? myName;

  List<SpotifyTrack> receivedTracks = [];
  int? expandedIndex;

  void _startAutoRefresh() {
    refreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _loadCurrentTrack(),
    );
    // Refresh UI every minute to update relative timestamps
    uiRefreshTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() {}),
    );
  }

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
  }

  void _listenForTracks() {
    _trackSub = nearbyService.onTrackReceived(
      callback: (track) {
        if (!mounted) return;

        setState(() {

          if (receivedTracks.isNotEmpty && receivedTracks[0].id == track.id) {
            debugPrint('duplicate track received; ignoring: ${track.name}');
            return;
          }

          receivedTracks.insert(0, track);
          debugPrint('track received!');
          debugPrint('received track name: ${track.name}');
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
            if (selfName!.compareTo(device.deviceName) < 0) {
              nearbyService.raw.invitePeer(
                deviceID: device.deviceId,
                deviceName: device.deviceName,
              );
            } else if (selfName.compareTo(device.deviceName) == 0) {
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

  Future<void> _openInSpotify(SpotifyTrack track) async {
    final uri = Uri.parse(track.spotifyUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    uiRefreshTimer?.cancel();
    _deviceSub?.cancel();
    _trackSub?.cancel();
    nearbyService.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Discovered Nearby Section
        Expanded(
          flex: 3,
          child: _buildDiscoveredSection(),
        ),
        // Current Track Section
        _buildCurrentTrackSection(),
      ],
    );
  }

  Widget _buildDiscoveredSection() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Row(
            children: [
              const Icon(Icons.explore, color: Colors.deepPurple, size: 24),
              const SizedBox(width: 8),
              const Text(
                'Discovered Nearby',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              if (receivedTracks.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${receivedTracks.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          // Track list
          Expanded(
            child: receivedTracks.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.wifi_tethering,
                            size: 48, color: Colors.grey.shade600),
                        const SizedBox(height: 16),
                        Text(
                          'Scanning for nearby listeners...',
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: receivedTracks.length,
                    itemBuilder: (_, index) {
                      final track = receivedTracks[index];
                      final isExpanded = expandedIndex == index;
                      return _buildTrackCard(track, index, isExpanded);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackCard(SpotifyTrack track, int index, bool isExpanded) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () {
          setState(() {
            expandedIndex = isExpanded ? null : index;
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              // Collapsed view
              Row(
                children: [
                  // Album art thumbnail
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      track.albumArtUrl,
                      width: 50,
                      height: 50,
                      fit: BoxFit.cover,
                      errorBuilder: (_,_,_,) => Container(
                        width: 50,
                        height: 50,
                        color: Colors.grey.shade800,
                        child: const Icon(Icons.music_note, color: Colors.grey),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Track info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          track.artist,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade400,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  // Timestamp
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        track.formattedTime(),
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Icon(
                        isExpanded
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        color: Colors.grey.shade500,
                      ),
                    ],
                  ),
                ],
              ),
              // Expanded view
              if (isExpanded) ...[
                const SizedBox(height: 16),
                const Divider(height: 1, color: Colors.grey),
                const SizedBox(height: 16),
                // Larger album art
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    track.albumArtUrl,
                    width: 160,
                    height: 160,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 16),
                // Full track info
                Text(
                  track.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  track.artist,
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.grey.shade400,
                  ),
                ),
                const SizedBox(height: 8),
                if (track.receivedAt != null)
                  Text(
                    'Received at ${_formatExactTime(track.receivedAt!)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                const SizedBox(height: 16),
                // Open in Spotify button
                ElevatedButton.icon(
                  onPressed: () => _openInSpotify(track),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Open in Spotify'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: spotifyGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatExactTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Widget _buildCurrentTrackSection() {
    return Container(
      decoration: BoxDecoration(
        color: spotifyDarkGrey,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade700,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            // Now Playing header
            Row(
              children: [
                _buildNowPlayingIndicator(),
                const SizedBox(width: 8),
                const Text(
                  'Now Playing',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: spotifyGreen,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Track info
            currentTrack == null
                ? _buildNoTrackPlaceholder()
                : _buildCurrentTrackInfo(),
          ],
        ),
      ),
    );
  }

  Widget _buildNowPlayingIndicator() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        3,
        (index) => _AnimatedBar(delay: index * 100),
      ),
    );
  }

  Widget _buildNoTrackPlaceholder() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.grey.shade800,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.music_off, color: Colors.grey.shade600, size: 32),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No track playing',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Play something on Spotify',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentTrackInfo() {
    return Row(
      children: [
        // Album art
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            currentTrack!.albumArtUrl,
            width: 64,
            height: 64,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(width: 16),
        // Track details
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                currentTrack!.name,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                currentTrack!.artist,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade400,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// Animated bar for "Now Playing" indicator
class _AnimatedBar extends StatefulWidget {
  final int delay;

  const _AnimatedBar({required this.delay});

  @override
  State<_AnimatedBar> createState() => _AnimatedBarState();
}

class _AnimatedBarState extends State<_AnimatedBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _animation = Tween<double>(begin: 4, end: 16).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) {
        _controller.repeat(reverse: true);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: 3,
          height: _animation.value,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            color: spotifyGreen,
            borderRadius: BorderRadius.circular(2),
          ),
        );
      },
    );
  }
}
