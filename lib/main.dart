import 'package:flutter/material.dart';
import 'auth.dart';
import 'spotify_track.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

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

  // This widget is the home page of your application. It is stateful, meaning
  // that it has a State object (defined below) that contains fields that affect
  // how it looks.

  // This class is the configuration for the state. It holds the values (in this
  // case the title) provided by the parent (in this case the App widget) and
  // used by the build method of the State. Fields in a Widget subclass are
  // always marked "final".

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {

  bool isLoading = false;
  Future<void> _handleLogin() async {
    final success = await SpotifyAuthService.login();

    setState(() {
      if (success) {
        AppState.authStatus = AuthStatus.authenticated;
      } else {
        AppState.authStatus = AuthStatus.unauthenticated;
      }
    });
  }

  Future<SpotifyTrack?> _getCurrentTrack(BuildContext context) async 
  {
    String message;
    try {
      final track = await SpotifyAuthService.getCurrentlyPlaying();
      return track;
    } 
    catch (e) {
      if (e is SpotifyUnauthorizedException) {
        AppState.authStatus = AuthStatus.unauthenticated;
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
    // This method is rerun every time setState is called, for instance as done
    // by the _incrementCounter method above.
    //
    // The Flutter framework has been optimized to make rerunning build methods
    // fast, so that you can just rebuild anything that needs updating rather
    // than having to individually change instances of widgets.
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
        // TRY THIS: Try changing the color here to a specific color (to
        // Colors.amber, perhaps?) and trigger a hot reload to see the AppBar
        // change color while the other colors stay the same.
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        // Here we take the value from the MyHomePage object that was created by
        // the App.build method, and use it to set our appbar title.
        title: Text(widget.title),
      ),
      body: Center(
        // Center is a layout widget. It takes a single child and positions it
        // in the middle of the parent.
        child: page,
      ),
      
    );
  }
}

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
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: .center,
          children: [
            Text('Current track:'),
            const SizedBox(height: 10),
            currentTrack == null
            ? const Text('No track loaded yet')
            : Column(
                children: [
                  Image.network(
                    currentTrack!.albumArtUrl,
                    width: 200,  // adjust as needed
                    height: 200,
                    fit: BoxFit.cover,
                  ),
                  const SizedBox(height: 10),
                  Text('Track: ${currentTrack!.name}'),
                  Text('Artist: ${currentTrack!.artist}'),
                ],
              ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () async {
                debugPrint('Button pushed.');
                
                SpotifyTrack? fetchedTrack = await widget.getCurrentTrack(context);

                setState(() {
                  currentTrack = fetchedTrack;
                });
                
                if (currentTrack == null) {
                  debugPrint('error in fetching current track');
                  String? status = AppState.authStatus.toString();
                  debugPrint(status);
                }
                else {
                  String? name = currentTrack?.name;
                  debugPrint(name);
                }
              }, 
              child: Text('Get current track')
            ),
          ],
        ),
      ),
    );
  }
}

