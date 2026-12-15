import json
import re
import sys
import tarfile
from pathlib import Path
from pypinyin import lazy_pinyin, Style

with tarfile.open(sys.argv[1]) as archive:
    items = json.load(archive.extractfile('package/dist/data.json'))['items']
titles = {}
for item in reversed(items):
    subject = next((site['id'] for site in item.get('sites', []) if site['site'] == 'bangumi'), '')
    for title in item['titleTranslate'].get('zh-Hans', []):
        titles.setdefault(title.strip(), subject)
rows = []
for title in titles:
    initials = ''.join(lazy_pinyin(title, style=Style.FIRST_LETTER)).upper()
    code = re.sub('[^A-Z0-9]', '', initials)
    if code:
        rows.append(f'{code}\t{titles[title]}\t' + ' '.join(title.split()))
Path('assets/tv_titles.txt').write_text('\n'.join(rows), encoding='utf8')
print(len(rows))
