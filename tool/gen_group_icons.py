"""Writes the table of group icons from tool/group_icons.txt.

Each line is `material_icon_name | english, keywords | german, keywords`,
grouped under `## section | English title | German title` lines. The first
keyword of each language is the icon's name there. Run from the repository
root with `python tool/gen_group_icons.py`, then `dart format lib`.
"""

import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
SPEC = ROOT / 'tool' / 'group_icons.txt'
CORE = ROOT / 'lib' / 'core' / 'group_icon_table.dart'
UI = ROOT / 'lib' / 'ui' / 'group_icon_data.dart'

HEADER = '// Written by tool/gen_group_icons.py from tool/group_icons.txt.\n' \
         '// Change that file and run the script again instead of editing this one.\n\n'


def words(s):
    return [w.strip() for w in s.split(',') if w.strip()]


def dart(s):
    return "'" + s.replace('\\', '\\\\').replace("'", "\\'") + "'"


sections = []
icons = []
for raw in SPEC.read_text(encoding='utf-8').splitlines():
    line = raw.strip()
    if not line:
        continue
    if line.startswith('##'):
        key = line[2:].split('|')[0].strip()
        sections.append(key)
        continue
    name, en, de = [p.strip() for p in line.split('|')]
    if not re.fullmatch(r'[a-z0-9_]+', name):
        raise SystemExit(f'bad icon name {name!r}')
    if name.endswith(('_outlined', '_rounded', '_sharp')):
        raise SystemExit(f'{name} is not in the filled style of the others')
    icons.append((name, sections[-1], words(en), words(de)))

ids = [i[0] for i in icons]
dupes = {i for i in ids if ids.count(i) > 1}
if dupes:
    raise SystemExit(f'icons listed twice: {sorted(dupes)}')
for name, _, en, de in icons:
    if not en or not de:
        raise SystemExit(f'{name} needs keywords in English and German')

core = [HEADER, "import 'group_icons.dart';\n\n",
        '/// The sections of the icon picker, in this order.\n',
        'enum IconSection { ' + ', '.join(sections) + ' }\n\n',
        '/// Every icon a group can have, by section, in the order the picker\n',
        '/// shows them. An earlier icon wins a keyword it shares with a later one.\n',
        'const groupIcons = <GroupIconInfo>[\n']
for name, section, en, de in icons:
    core.append(f'  GroupIconInfo({dart(name)}, IconSection.{section}, '
                f'[{", ".join(dart(w) for w in en)}], '
                f'[{", ".join(dart(w) for w in de)}]),\n')
core.append('];\n')
CORE.write_text(''.join(core), encoding='utf-8', newline='\n')

ui = [HEADER, "import 'package:material_ui/material_ui.dart';\n\n",
      '/// The Material icon of each group icon id. Constant, so release builds\n',
      '/// keep exactly these glyphs of the icon font.\n',
      'const groupIconData = <String, IconData>{\n']
for name, *_ in icons:
    ui.append(f'  {dart(name)}: Icons.{name},\n')
ui.append('};\n')
UI.write_text(''.join(ui), encoding='utf-8', newline='\n')

print(f'{len(icons)} icons in {len(sections)} sections')
