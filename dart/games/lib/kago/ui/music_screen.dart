import 'package:flutter/material.dart';

import 'device.dart';
import 'music.dart';
import 'palette.dart';
import 'parts.dart';

const String _search = 'calm relaxing sleep music';

class MusicScreen extends StatelessWidget {
  const MusicScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final Player m = Player.instance;
    return ListenableBuilder(
      listenable: m,
      builder: (BuildContext context, Widget? _) {
        final Palette p = Hue.of(context);
        return Screen(
          title: 'Music',
          children: <Widget>[
            const Body(
              'Your own music in the background while you talk, rest or sleep. '
              'It keeps playing when you go back to the chat.',
            ),
            const Label('Your music'),
            Line(
              key: const Key('own-music'),
              title: m.playing == null ? 'Pick a song from this phone' : 'Playing your song',
              detail: m.playing == null ? 'plays here, on repeat' : 'tap to stop',
              icon: m.playing == null ? Icons.music_note_outlined : Icons.graphic_eq,
              lit: m.playing != null,
              onTap: m.loading
                  ? null
                  : m.playing != null
                  ? () => m.stop()
                  : () async {
                      final String? path = await Device.pickAudio();
                      if (path != null) await m.play(path);
                    },
              trailing: m.playing == null
                  ? null
                  : Glyph(
                      icon: Icons.stop_outlined,
                      selected: true,
                      tip: 'Stop',
                      onTap: () => m.stop(),
                    ),
            ),
            const Label('Volume'),
            Row(
              children: <Widget>[
                Icon(Icons.volume_down_outlined, color: p.faint),
                Expanded(
                  child: Slider(
                    value: m.volume,
                    activeColor: p.green,
                    inactiveColor: p.line,
                    onChanged: m.setVolume,
                  ),
                ),
                Icon(Icons.volume_up_outlined, color: p.faint),
              ],
            ),
            const Label('Other apps'),
            Line(
              title: 'YouTube',
              detail: 'open calm music in YouTube',
              icon: Icons.smart_display_outlined,
              onTap: () => Device.open(
                'https://www.youtube.com/results?search_query=${Uri.encodeComponent(_search)}',
              ),
            ),
            Line(
              title: 'Spotify',
              detail: 'open calm music in Spotify',
              icon: Icons.album_outlined,
              onTap: () => Device.open(
                'https://open.spotify.com/search/${Uri.encodeComponent(_search)}',
              ),
            ),
            if (m.loading)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: LinearProgressIndicator(color: p.green, backgroundColor: p.line),
              ),
          ],
        );
      },
    );
  }
}
