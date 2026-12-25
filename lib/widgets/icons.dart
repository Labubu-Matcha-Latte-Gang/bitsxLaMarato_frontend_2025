// The design's icons and the logo mark.
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/tokens.dart';

/// The symbols of the design, each on a 24 x 24 grid with a 1.9 stroke.
enum NsIcon {
  mic('<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5.500 11a6.500 6.500 0 0 0 13 0M12 17.500V21"/>'),
  micOff(
      '<path d="M9 9.500V11a3 3 0 0 0 4.600 2.500M15 11V6a3 3 0 0 0-5.700-1.300M5.500 11a6.500 6.500 0 0 0 10 5.500M18.500 11a6.500 6.500 0 0 1-.6 2.700M12 17.500V21M4 4l16 16"/>'),
  stop('<rect x="6.500" y="6.500" width="11" height="11" rx="2" fill="#000"/>'),
  dots('<path d="M6 12h.01M12 12h.01M18 12h.01" stroke-width="3.500"/>'),
  book(
      '<path d="M12 6.500C10 5 7 4.500 3.500 4.500v14c3.500 0 6.500.5 8.500 2 2-1.500 5-2 8.500-2v-14C17 4.500 14 5 12 6.500zM12 6.500v14"/>'),
  cards(
      '<rect x="8.500" y="4" width="11" height="15" rx="2"/><path d="M5.500 7.500l-1 .3a1.500 1.500 0 0 0-1 1.900l3 10"/>'),
  qr('<rect x="4" y="4" width="6" height="6" rx="1"/><rect x="14" y="4" width="6" height="6" rx="1"/><rect x="4" y="14" width="6" height="6" rx="1"/><path d="M14 14h2.500v2.500M20 14v2.500M14 20h2.500M20 20h-.01"/>'),
  chev('<path d="M9.500 6l6 6-6 6"/>'),
  back('<path d="M20 12H5M11 6l-6 6 6 6"/>'),
  steth(
      '<path d="M6 4H4.500v5a4.500 4.500 0 0 0 9 0V4H12M9 13.500V16a5 5 0 0 0 10 0v-2"/><circle cx="19" cy="11.500" r="2.300"/>'),
  globe(
      '<circle cx="12" cy="12" r="8.500"/><path d="M3.500 12h17M12 3.500c5 5 5 12 0 17-5-5-5-12 0-17z"/>'),
  sun('<circle cx="12" cy="12" r="4"/><path d="M12 2.500v2M12 19.500v2M2.500 12h2M19.500 12h2M5.300 5.300l1.400 1.400M17.300 17.300l1.400 1.400M18.700 5.300l-1.400 1.400M6.700 17.300l-1.400 1.400"/>'),
  moon(
      '<path d="M20 14.500A8.500 8.500 0 0 1 9.500 4a8.500 8.500 0 1 0 10.500 10.500z"/>'),
  flask(
      '<path d="M9.500 3.500h5M10.500 3.500v6L5 18.500a1.500 1.500 0 0 0 1.300 2h11.400a1.500 1.500 0 0 0 1.300-2l-5.500-9v-6M7.500 15h9"/>'),
  star(
      '<path d="M12 4l2.400 5 5.600.8-4 3.900.9 5.500-4.900-2.600-4.900 2.600.9-5.500-4-3.900 5.600-.8z"/>'),
  up('<path d="M4 18l5.500-6 4 3.500L20 8M15 8h5v5"/>'),
  clip(
      '<rect x="5" y="5" width="14" height="16" rx="2"/><path d="M9 5V3.500h6V5M8.500 13l2.500 2.500 4.500-5"/>'),
  out('<path d="M10 4H6a1.500 1.500 0 0 0-1.500 1.500v13A1.500 1.500 0 0 0 6 20h4M10 12h10M16 8l4 4-4 4"/>'),
  redo(
      '<path d="M19.500 12a7.500 7.500 0 1 1-2.500-5.600M19.500 3.500v4.500H15"/>'),
  find('<circle cx="11" cy="11" r="6.500"/><path d="M16 16l4.500 4.500"/>'),
  eye('<path d="M2.500 12S6 5.500 12 5.500 21.500 12 21.500 12 18 18.500 12 18.500 2.500 12 2.500 12z"/><circle cx="12" cy="12" r="2.800"/>'),
  eyeOff(
      '<path d="M2.500 12S6 5.500 12 5.500 21.500 12 21.500 12 18 18.500 12 18.500 2.500 12 2.500 12zM4 20L20 4"/>'),
  check(
      '<circle cx="12" cy="12" r="9"/><path d="M8 12.300l2.800 2.800L16 9.500"/>'),
  tick('<path d="M6 12.500l4 4 8-9"/>'),
  warn('<path d="M12 4L2.800 20h18.400zM12 10v4.500M12 17.300h.01"/>'),
  flag('<path d="M6 21V4M6 4.500h11.500l-2.500 4 2.500 4H6"/>'),
  clock('<circle cx="12" cy="12" r="8.500"/><path d="M12 7v5l3.500 2"/>'),
  sort('<path d="M4 7h16M4 12h11M4 17h6"/>'),
  grid(
      '<rect x="4" y="4" width="16" height="16" rx="2"/><path d="M9.300 4v16M14.700 4v16M4 9.300h16M4 14.700h16"/>'),
  drop(
      '<path d="M12 3.500s6 6 6 10.500a6 6 0 0 1-12 0c0-4.500 6-10.500 6-10.500z"/><path d="M12 3.500V20a6 6 0 0 0 6-6c0-4.500-6-10.500-6-10.500z" fill="#000"/>'),
  down('<path d="M5 7l14 10M19 10.500V17h-6.500"/>'),
  upr('<path d="M5 17L19 7M12.500 7H19v6.500"/>'),
  flat('<path d="M4 12h16M15 7.500l5 4.500-5 4.500"/>'),
  erase(
      '<path d="M8.500 5.500H20v13H8.500L3 12zM11.500 9.500l5 5M16.500 9.500l-5 5"/>'),
  pause('<path d="M8.500 5v14M15.500 5v14" stroke-width="3"/>'),
  help(
      '<circle cx="12" cy="12" r="9"/><path d="M9.300 9.500a2.700 2.700 0 1 1 3.900 2.400c-.8.4-1.200.9-1.200 1.800M12 16.800h.01"/>'),
  close('<path d="M6 6l12 12M18 6L6 18"/>'),
  doc('<path d="M6 3.500h8l4.500 4.500v12.500H6zM14 3.500V8h4.500M9 12.500h6M9 16h6"/>');

  const NsIcon(this._body);
  final String _body;

  String get svg =>
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" '
      'fill="none" stroke="#000" stroke-width="1.9" stroke-linecap="round" '
      'stroke-linejoin="round">$_body</svg>';
}

/// An icon in one colour. Silent for screen readers: its control names it.
class NsIconView extends StatelessWidget {
  const NsIconView(this.icon, {super.key, this.size = 24, this.color});

  final NsIcon icon;
  final double size;

  /// Without it the icon follows the [IconTheme] around it.
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
        icon.svg,
        width: size,
        height: size,
        excludeFromSemantics: true,
        colorFilter: ColorFilter.mode(
            color ?? IconTheme.of(context).color ?? NsColors.of(context).ink,
            BlendMode.srcIn),
      );
}

/// The logo mark, tinted through its alpha.
class NsMark extends StatelessWidget {
  const NsMark({super.key, this.width = 36});

  final double width;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/logos/mark.webp',
        width: width,
        height: width * 37 / 36,
        color: NsColors.of(context).mark,
        colorBlendMode: BlendMode.srcIn,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
      );
}
