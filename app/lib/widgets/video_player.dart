import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import '../theme.dart';

/// A news channel's clip, played inside the app (YouTube's own player, so the channel keeps its views).
class NewsVideo extends StatefulWidget {
  const NewsVideo(this.videoId, {super.key, this.autoPlay = true, this.mute = false});
  final String videoId;
  final bool autoPlay, mute;

  @override
  State<NewsVideo> createState() => _NewsVideoState();
}

class _NewsVideoState extends State<NewsVideo> {
  late final YoutubePlayerController c = YoutubePlayerController.fromVideoId(
    videoId: widget.videoId,
    autoPlay: widget.autoPlay,
    params: YoutubePlayerParams(
      mute: widget.mute,
      showControls: true,
      showFullscreenButton: true,
      enableCaption: true,
      playsInline: true,
      strictRelatedVideos: true,
    ),
  );

  @override
  void dispose() {
    c.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => YoutubePlayer(controller: c, aspectRatio: 16 / 9);
}

/// Full-screen player opened from a video card: the clip, the headline, and a close button.
/// Swipe down or tap × to go back to the deck.
class VideoScreen extends StatelessWidget {
  const VideoScreen({super.key, required this.videoId, required this.headline, required this.channel, this.onReadStory});
  final String videoId, headline, channel;
  final VoidCallback? onReadStory;

  static Future<void> open(BuildContext context, {required String videoId, required String headline, required String channel, VoidCallback? onReadStory}) =>
      Navigator.of(context).push(PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.black,
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, __, ___) => VideoScreen(videoId: videoId, headline: headline, channel: channel, onReadStory: onReadStory),
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
      ));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: GestureDetector(
            onVerticalDragEnd: (d) {
              if ((d.primaryVelocity ?? 0) > 300) Navigator.of(context).maybePop();
            },
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ),
              const Spacer(),
              NewsVideo(videoId),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.smart_display, color: Color(0xFFFF3B30), size: 16),
                    const SizedBox(width: 6),
                    Text('$channel · YouTube', style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 8),
                  Text(headline, style: Brand.headline(26, color: Colors.white)),
                  if (onReadStory != null) ...[
                    const SizedBox(height: 14),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white38)),
                      onPressed: () {
                        Navigator.of(context).pop();
                        onReadStory!();
                      },
                      child: const Text('Read the story'),
                    ),
                  ],
                ]),
              ),
              const Spacer(flex: 2),
            ]),
          ),
        ),
      );
}
