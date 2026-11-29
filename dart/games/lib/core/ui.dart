import 'package:flutter/material.dart';

class Look {
  const Look({
    required this.top,
    required this.bottom,
    required this.accent,
    required this.onAccent,
    this.text = const Color(0xFFF3F1EC),
    this.dim = const Color(0xFFC2C7CC),
    this.faint = const Color(0xFF8E959C),
    this.surface = const Color(0x1AFFFFFF),
    this.surfaceHi = const Color(0x2EFFFFFF),
    this.line = const Color(0x24FFFFFF),
    this.sheet = const Color(0xFF1C2226),
  });

  final Color top;
  final Color bottom;
  final Color accent;
  final Color onAccent;
  final Color text;
  final Color dim;
  final Color faint;
  final Color surface;
  final Color surfaceHi;
  final Color line;
  final Color sheet;
}

class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.look, required this.child});

  final Look look;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[look.top, look.bottom],
        ),
      ),
      child: child,
    );
  }
}

class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.look,
    this.title,
    this.onBack,
    this.trailing,
  });

  final Look look;
  final String? title;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: Row(
        children: <Widget>[
          const SizedBox(width: 8),
          if (onBack != null)
            RoundIcon(
              look: look,
              icon: Icons.arrow_back_rounded,
              onTap: onBack!,
            )
          else
            const SizedBox(width: 8),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title ?? '',
              style: TextStyle(
                color: look.text,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ?trailing,
          const SizedBox(width: 12),
        ],
      ),
    );
  }
}

class RoundIcon extends StatelessWidget {
  const RoundIcon({
    super.key,
    required this.look,
    required this.icon,
    required this.onTap,
    this.size = 48,
  });

  final Look look;
  final IconData icon;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: look.surface,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: look.text, size: size * 0.5),
        ),
      ),
    );
  }
}

class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.look,
    required this.label,
    required this.onTap,
    this.primary = true,
    this.busy = false,
  });

  final Look look;
  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final bool on = onTap != null && !busy;
    final Color bg = primary
        ? (on ? look.accent : look.accent.withValues(alpha: 0.45))
        : look.surface;
    final Color fg = primary ? look.onAccent : look.text;
    return SizedBox(
      height: 58,
      width: double.infinity,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: on ? onTap : null,
          child: Center(
            child: busy
                ? SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      color: fg,
                    ),
                  )
                : Text(
                    label,
                    style: TextStyle(
                      color: fg,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.look,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.icon,
  });

  final Look look;
  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? look.surfaceHi : look.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? look.accent : look.line,
          width: selected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null)
                Icon(icon, color: selected ? look.accent : look.dim, size: 28),
              if (icon != null) const SizedBox(height: 6),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? look.text : look.dim,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle != null) const SizedBox(height: 2),
              if (subtitle != null)
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: look.faint, fontSize: 13),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, required this.look});

  final String text;
  final Look look;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: TextStyle(
          color: look.faint,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class SheetAction {
  const SheetAction(this.key, this.label, this.icon, {this.lead = false});

  final String key;
  final String label;
  final IconData icon;
  final bool lead;
}

Future<String?> showActionSheet(
  BuildContext context,
  Look look,
  String title,
  List<SheetAction> actions,
) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: look.sheet,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext c) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: look.text,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final SheetAction a in actions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: a.lead
                      ? BigButton(
                          look: look,
                          label: a.label,
                          onTap: () => Navigator.of(c).pop(a.key),
                        )
                      : _SheetRow(look: look, action: a),
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({required this.look, required this.action});

  final Look look;
  final SheetAction action;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: look.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).pop(action.key),
        child: SizedBox(
          height: 58,
          child: Row(
            children: <Widget>[
              const SizedBox(width: 18),
              Icon(action.icon, color: look.dim),
              const SizedBox(width: 14),
              Text(
                action.label,
                style: TextStyle(color: look.text, fontSize: 17),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
