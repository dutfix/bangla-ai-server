#!/usr/bin/env python3
"""Generates lib/theme/hero_icons_data.dart from Lucide (ISC licence).

The app's icon names (HeroIcons.*) stay, so no call site changes; every
glyph is now the Lucide shape, drawn at the design system's 1.75 stroke.
The class Lu holds the spec's icon map by its Lucide names.

Usage: npm pack lucide-static && tar xzf lucide-static-*.tgz
       python3 tool/gen_lucide.py /path/to/package/icons
"""
import re
import sys
import xml.etree.ElementTree as ET

SRC = sys.argv[1]

# App name -> (lucide file, solid)
HERO = {
    'adjustmentsHorizontal': 'sliders-horizontal', 'archiveBoxXMark': 'archive-x',
    'arrowDownTray': 'download', 'arrowDown': 'arrow-down', 'arrowLeft': 'chevron-left',
    'arrowPath': 'refresh-cw', 'arrowTopRightOnSquare': 'external-link', 'arrowUp': 'arrow-up',
    'arrowUturnLeft': 'undo-2', 'bars3': 'menu', 'bolt': 'zap',
    'chatBubbleLeftRight': 'messages-square', 'chatBubbleOvalLeft': 'message-circle',
    'checkCircle': 'circle-check', 'check': 'check', 'chevronDown': 'chevron-down',
    'chevronRight': 'chevron-right', 'chevronUp': 'chevron-up',
    'clipboardDocumentCheck': 'check', 'clipboardDocument': 'copy', 'clock': 'clock',
    'codeBracket': 'code-xml', 'cog6Tooth': 'settings', 'commandLine': 'terminal',
    'computerDesktop': 'monitor', 'cpuChip': 'cpu', 'devicePhoneMobile': 'smartphone',
    'documentText': 'file-text', 'ellipsisHorizontal': 'ellipsis',
    'ellipsisVertical': 'ellipsis-vertical', 'exclamationTriangle': 'triangle-alert',
    'eyeSlash': 'eye-off', 'eye': 'eye', 'funnel': 'funnel', 'globeAlt': 'globe',
    'handRaised': 'hand', 'informationCircle': 'info', 'key': 'key', 'language': 'languages',
    'lightBulb': 'lightbulb', 'link': 'link', 'magnifyingGlass': 'search', 'microphone': 'mic',
    'moon': 'moon', 'musicalNote': 'music', 'pause': 'pause', 'pencilSquare': 'square-pen',
    'pencil': 'pencil', 'phoneXMark': 'phone-off', 'phone': 'phone', 'play': 'play',
    'plus': 'plus', 'rectangleStack': 'layers', 'serverStack': 'server', 'signal': 'signal',
    'sparkles': 'sparkles', 'speakerWave': 'volume-2', 'speakerXMark': 'volume-x',
    'squares2x2': 'layout-grid', 'stop': 'square', 'sun': 'sun', 'swatch': 'palette',
    'trash': 'trash-2', 'userCircle': 'circle-user', 'xCircle': 'circle-x', 'xMark': 'x',
    'envelope': 'mail', 'lockClosed': 'lock', 'camera': 'camera', 'photo': 'image',
    'arrowRightStartOnRectangle': 'log-out', 'user': 'user',
}
SOLID = {'pauseSolid': 'pause', 'playSolid': 'play', 'stopSolid': 'square'}

# The spec's icon map (Part 1.3) plus a few the screens use.
LU = ['menu', 'square-pen', 'search', 'plus', 'camera', 'image', 'paperclip', 'mic',
      'mic-off', 'arrow-up', 'arrow-down', 'square', 'copy', 'check', 'refresh-cw', 'pencil',
      'thumbs-up', 'thumbs-down', 'volume-2', 'share-2', 'star', 'trash-2', 'folder',
      'folder-plus', 'brain', 'globe', 'sparkles', 'settings', 'chevron-down',
      'chevron-right', 'chevron-left', 'x', 'ellipsis', 'download', 'code-xml', 'eye',
      'history', 'file-text', 'wifi-off', 'circle-alert', 'user', 'moon', 'sun', 'log-out',
      'lock', 'mail', 'book-open', 'heart', 'phone', 'phone-off', 'audio-lines',
      'panel-left', 'smartphone', 'tablet', 'maximize-2', 'link', 'circle-check', 'info',
      'shapes', 'message-circle', 'languages', 'monitor', 'eye-off', 'arrow-left']


def num(v):
    f = float(v)
    return ('%g' % f)


def to_paths(name):
    root = ET.parse(f'{SRC}/{name}.svg').getroot()
    out = []
    for el in root.iter():
        tag = el.tag.split('}')[-1]
        a = el.attrib
        if tag == 'path':
            out.append(a['d'])
        elif tag == 'circle':
            cx, cy, r = float(a['cx']), float(a['cy']), float(a['r'])
            out.append(f'M{num(cx - r)} {num(cy)}a{num(r)} {num(r)} 0 1 0 {num(2 * r)} 0a{num(r)} {num(r)} 0 1 0 {num(-2 * r)} 0Z')
        elif tag == 'ellipse':
            cx, cy, rx, ry = (float(a[k]) for k in ('cx', 'cy', 'rx', 'ry'))
            out.append(f'M{num(cx - rx)} {num(cy)}a{num(rx)} {num(ry)} 0 1 0 {num(2 * rx)} 0a{num(rx)} {num(ry)} 0 1 0 {num(-2 * rx)} 0Z')
        elif tag == 'line':
            out.append(f"M{a['x1']} {a['y1']}L{a['x2']} {a['y2']}")
        elif tag in ('polyline', 'polygon'):
            pts = re.split(r'[\s,]+', a['points'].strip())
            pairs = [f'{pts[i]} {pts[i + 1]}' for i in range(0, len(pts), 2)]
            out.append('M' + 'L'.join(pairs) + ('Z' if tag == 'polygon' else ''))
        elif tag == 'rect':
            x, y = float(a.get('x', 0)), float(a.get('y', 0))
            w, h = float(a['width']), float(a['height'])
            rx = float(a.get('rx', a.get('ry', 0)))
            if rx:
                out.append(
                    f'M{num(x + rx)} {num(y)}h{num(w - 2 * rx)}a{num(rx)} {num(rx)} 0 0 1 {num(rx)} {num(rx)}'
                    f'v{num(h - 2 * rx)}a{num(rx)} {num(rx)} 0 0 1 {num(-rx)} {num(rx)}h{num(-(w - 2 * rx))}'
                    f'a{num(rx)} {num(rx)} 0 0 1 {num(-rx)} {num(-rx)}v{num(-(h - 2 * rx))}a{num(rx)} {num(rx)} 0 0 1 {num(rx)} {num(-rx)}Z')
            else:
                out.append(f'M{num(x)} {num(y)}h{num(w)}v{num(h)}h{num(-w)}Z')
    return out


def camel(n):
    p = n.split('-')
    s = p[0] + ''.join(x.capitalize() for x in p[1:])
    return {'x': 'x', 'square': 'square'}.get(s, s)


def entry(dart, svg, solid=False):
    ps = ',\n    '.join("'" + p + "'" for p in to_paths(svg))
    extra = ', solid: true' if solid else ''
    return f'  static const {dart} = HeroIconData([\n    {ps},\n  ]{extra});\n'


lines = [
    '// GENERATED by tool/gen_lucide.py from Lucide (https://lucide.dev, ISC licence).',
    '// Do not edit by hand. 24px grid, stroke 1.75 (Strokes.icon), round caps and joins.',
    '// ignore_for_file: constant_identifier_names',
    '',
    "part of 'hero_icons.dart';",
    '',
    '/// The app\'s icon names, drawn with the matching Lucide glyph.',
    'abstract final class HeroIcons {',
]
for k, v in HERO.items():
    lines.append(entry(k, v))
for k, v in SOLID.items():
    lines.append(entry(k, v, True))
lines.append('}\n')
lines.append('/// The design spec\'s icon map, by Lucide name.')
lines.append('abstract final class Lu {')
for n in LU:
    lines.append(entry(camel(n), n))
lines.append('}')
open('lib/theme/hero_icons_data.dart', 'w').write('\n'.join(lines) + '\n')
print('ok', len(HERO) + len(SOLID), len(LU))
