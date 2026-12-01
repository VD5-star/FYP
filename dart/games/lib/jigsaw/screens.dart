import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/ui.dart';
import 'draw.dart';

class PictureCard extends StatelessWidget {
  const PictureCard({
    super.key,
    required this.image,
    required this.label,
    required this.onTap,
  });

  final ui.Image? image;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: jigsawLook.surface,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AspectRatio(
          aspectRatio: 3 / 2,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (image != null)
                RawImage(
                  image: image,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                )
              else
                Center(
                  child: SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: jigsawLook.faint,
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[Color(0x00000000), Color(0xAA000000)],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 28, 18, 14),
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OwnPhotoCard extends StatelessWidget {
  const OwnPhotoCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: jigsawLook.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: jigsawLook.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 88),
          child: Row(
            children: <Widget>[
              const SizedBox(width: 22),
              Icon(
                Icons.add_photo_alternate_outlined,
                color: jigsawLook.accent,
                size: 32,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'your own photo',
                      style: TextStyle(
                        color: jigsawLook.text,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'pick one from your gallery',
                      style: TextStyle(color: jigsawLook.faint, fontSize: 14),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: jigsawLook.faint),
              const SizedBox(width: 14),
            ],
          ),
        ),
      ),
    );
  }
}

class DoneCard extends StatelessWidget {
  const DoneCard({
    super.key,
    required this.busy,
    required this.onAgain,
    required this.onPictures,
  });

  final bool busy;
  final VoidCallback onAgain;
  final VoidCallback onPictures;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0x66000000),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Material(
            color: jigsawLook.sheet,
            borderRadius: BorderRadius.circular(24),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'done',
                    style: TextStyle(
                      color: jigsawLook.text,
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'the picture is whole again',
                    style: TextStyle(color: jigsawLook.faint, fontSize: 15),
                  ),
                  const SizedBox(height: 24),
                  BigButton(
                    look: jigsawLook,
                    label: 'play again',
                    busy: busy,
                    onTap: onAgain,
                  ),
                  const SizedBox(height: 10),
                  BigButton(
                    look: jigsawLook,
                    label: 'choose another picture',
                    primary: false,
                    onTap: onPictures,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
