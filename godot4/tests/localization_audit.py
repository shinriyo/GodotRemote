"""Check catalog completeness and format placeholders, including runtime messages."""
import csv
import re
from pathlib import Path
root = Path(__file__).resolve().parents[1]
with (root / 'localization/ui.csv').open() as f:
    rows = list(csv.reader(f))
assert rows[0] == ['keys', 'en', 'ja', 'zh_CN', 'ko', 'vi']
keys = set()
for row in rows[1:]:
    assert len(row) == 6 and all(row), row
    assert row[0] not in keys, row[0]
    keys.add(row[0])
    formats = re.findall(r'%[sd]', row[0])
    assert all(re.findall(r'%[sd]', text) == formats for text in row[1:]), row[0]
for file, pattern in [
    ('client_ui.gd', r'tr\("([^"\n]+)"\)'),
    ('license_notices.gd', r'translate\("([^"\n]+)"\)'),
    ('addons/godot_remote/discovery.gd', r'_status\("([^"\n]+)"\)'),
    ('addons/godot_remote/client.gd', r'disconnect_from_host\("([^"\n]+)"\)'),
]:
    for key in re.findall(pattern, (root / file).read_text()):
        assert key in keys, (file, key)
print(f'Catalog audit: {len(keys)} messages, 5 languages, no missing entries or placeholder mismatches')
