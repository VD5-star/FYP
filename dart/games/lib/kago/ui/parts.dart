import 'package:flutter/material.dart';

import 'palette.dart';

class Glyph extends StatefulWidget {
  const Glyph({
    super.key,
    required this.icon,
    required this.onTap,
    this.selected = false,
    this.size = 26,
    this.tip,
    this.color,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool selected;
  final double size;
  final String? tip;
  final Color? color;

  @override
  State<Glyph> createState() => _GlyphState();
}

class _GlyphState extends State<Glyph> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final Color c = widget.onTap == null
        ? p.faint
        : (widget.selected || _down)
        ? p.green
        : (widget.color ?? p.ink);
    final Widget body = InkWell(
      onTap: widget.onTap,
      onHighlightChanged: (bool v) => setState(() => _down = v),
      borderRadius: BorderRadius.circular(10),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: SizedBox(
        width: widget.size + 22,
        height: widget.size + 22,
        child: Icon(widget.icon, color: c, size: widget.size),
      ),
    );
    return widget.tip == null
        ? body
        : Tooltip(message: widget.tip, child: body);
  }
}

class Gear extends StatefulWidget {
  const Gear({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  State<Gear> createState() => _GearState();
}

class _GearState extends State<Gear> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final Color c = _down ? p.green : p.ink;
    return Tooltip(
      message: 'Settings',
      child: InkWell(
        onTap: widget.onTap,
        onHighlightChanged: (bool v) => setState(() => _down = v),
        customBorder: const CircleBorder(),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: c, width: 1.6),
          ),
          child: Icon(Icons.settings_outlined, color: c, size: 28),
        ),
      ),
    );
  }
}

class Pill extends StatefulWidget {
  const Pill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.selected = false,
    this.strong = false,
    this.wide = false,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool selected;
  final bool strong;
  final bool wide;
  final bool danger;

  @override
  State<Pill> createState() => _PillState();
}

class _PillState extends State<Pill> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final bool on = widget.onTap != null;
    final bool lit = on && (widget.selected || _down);
    final Color edge = !on
        ? p.line
        : widget.danger
        ? p.danger
        : (lit || widget.strong)
        ? p.green
        : p.line;
    final Color fill = lit
        ? (widget.danger ? p.danger : p.green)
        : Colors.transparent;
    final Color fg = !on
        ? p.faint
        : lit
        ? (widget.danger ? p.base : p.onGreen)
        : widget.danger
        ? p.danger
        : p.ink;
    final Widget row = Row(
      mainAxisSize: widget.wide ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (widget.icon != null) Icon(widget.icon, color: fg, size: 20),
        if (widget.icon != null) const SizedBox(width: 8),
        Flexible(
          child: Text(
            widget.label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fg,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
    return Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: edge, width: 1.4),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        onHighlightChanged: (bool v) => setState(() => _down = v),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          child: row,
        ),
      ),
    );
  }
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.size = 26, this.green = false});

  final String text;
  final double size;
  final bool green;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    return Text(
      text,
      style: TextStyle(
        color: green ? p.green : p.ink,
        fontSize: size,
        fontWeight: FontWeight.w700,
        height: 1.2,
      ),
    );
  }
}

class Body extends StatelessWidget {
  const Body(this.text, {super.key, this.faint = false, this.size = 16});

  final String text;
  final bool faint;
  final double size;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    return Text(
      text,
      style: TextStyle(
        color: faint ? p.faint : p.dim,
        fontSize: size,
        height: 1.45,
      ),
    );
  }
}

class Label extends StatelessWidget {
  const Label(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: p.green,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.3,
        ),
      ),
    );
  }
}

class Line extends StatelessWidget {
  const Line({
    super.key,
    required this.title,
    this.detail,
    this.icon,
    this.onTap,
    this.trailing,
    this.danger = false,
    this.lit = false,
  });

  final bool lit;
  final String title;
  final String? detail;
  final IconData? icon;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final Color c = danger ? p.danger : (lit ? p.green : p.ink);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      highlightColor: p.green.withValues(alpha: 0.12),
      splashColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Row(
          children: <Widget>[
            if (icon != null) Icon(icon, color: c, size: 24),
            if (icon != null) const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c, fontSize: 16),
                  ),
                  if (detail != null)
                    Text(
                      detail!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.faint, fontSize: 13),
                    ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class Screen extends StatelessWidget {
  const Screen({
    super.key,
    required this.title,
    required this.children,
    this.onBack,
    this.trailing,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
              child: Row(
                children: <Widget>[
                  Glyph(
                    icon: Icons.arrow_back,
                    tip: 'Back',
                    onTap: onBack ?? () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 4),
                  Expanded(child: Heading(title, size: 22)),
                  ?trailing,
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    children: children,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String body, {
  String yes = 'Delete',
}) async {
  final Palette p = Hue.of(context);
  final bool? ok = await showDialog<bool>(
    context: context,
    builder: (BuildContext c) => Hue(
      palette: p,
      child: AlertDialog(
        backgroundColor: p.panel,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title, style: TextStyle(color: p.ink)),
        content: Text(body, style: TextStyle(color: p.dim)),
        actions: <Widget>[
          Pill(label: 'Cancel', onTap: () => Navigator.of(c).pop(false)),
          Pill(
            label: yes,
            danger: true,
            onTap: () => Navigator.of(c).pop(true),
          ),
        ],
      ),
    ),
  );
  return ok ?? false;
}
