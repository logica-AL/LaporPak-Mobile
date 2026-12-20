import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Original icon paths used by the Lapor Pak web application.
const brandPaths = <String, String>{
  'map': 'm3 6 6-3 6 3 6-3v15l-6 3-6-3-6 3V6Zm6-3v15m6-12v15',
  'road': 'M7 3 3 21m14-18 4 18M12 3v3m0 4v4m0 4v3',
  'building': 'M3 21h18M6 21V8l6-4 6 4v13M10 21v-5h4v5m-4-10h.01m4 0h.01',
  'list': 'M8 6h13M8 12h13M8 18h13M3 6h1m-1 6h1m-1 6h1',
  'news': 'M6 3h12a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2Zm2 5h8m-8 4h8m-8 4h5',
  'account': 'M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2M16 7a4 4 0 1 1-8 0 4 4 0 0 1 8 0Z',
  'search': 'm20 20-4.5-4.5m1.5-4.5a6 6 0 1 1-12 0 6 6 0 0 1 12 0Z',
  'filter': 'M3 7h4m4 0h10M3 17h10m4 0h4M7 5h4v4H7zm6 10h4v4h-4z',
  'locate': 'M12 2v3m0 14v3M2 12h3m14 0h3m-3 0a7 7 0 1 1-14 0 7 7 0 0 1 14 0Zm-5 0a2 2 0 1 1-4 0 2 2 0 0 1 4 0Z',
  'close': 'm6 6 12 12M6 18 18 6',
  'camera': 'M4 6h4l2-3h4l2 3h4a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2Zm12 7a4 4 0 1 1-8 0 4 4 0 0 1 8 0Z',
  'photo': 'M4 3h16a1 1 0 0 1 1 1v16a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1Zm-1 14 6-6 4 4 3-3 5 5m-8-9h.01',
  'plus': 'M12 5v14M5 12h14',
  'arrow': 'M5 12h14m-6-6 6 6-6 6',
  'chevron': 'm9 6 6 6-6 6',
  'help': 'M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0ZM9.1 9a3 3 0 0 1 5.8 1c0 2-3 2.6-3 4m.1 3h.01',
  'logout': 'M11 4H5v16h6m-1-8h11m-4-4 4 4-4 4',
  'userPlus': 'M15 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2m10-14a4 4 0 1 1-8 0 4 4 0 0 1 8 0Zm7 1v6m-3-3h6',
  'clock': 'M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0ZM12 6v6l4 2',
  'progress': 'M12 2a10 10 0 1 1-10 10m0 0h.01M3.2 7.2h.01M7.2 3.2h.01m4.79 3.8v5h5',
  'check': 'M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0ZM8 12l2.5 2.5L16 9',
  'pin': 'M20 10c0 5.3-8 11-8 11s-8-5.7-8-11a8 8 0 1 1 16 0Zm-5 0a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z',
};

class BrandIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color? color;
  const BrandIcon(this.name, {super.key, this.size = 22, this.color});
  @override
  Widget build(BuildContext context) {
    final path = brandPaths[name] ?? brandPaths['pin']!;
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="black" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="$path"/></svg>',
      width: size, height: size,
      colorFilter: ColorFilter.mode(color ?? IconTheme.of(context).color ?? const Color(0xff640219), BlendMode.srcIn),
    );
  }
}
