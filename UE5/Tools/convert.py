"""Convert classroom definitions from the working tree or the bootstrap revision."""
import argparse
import json
from pathlib import Path
import re
import subprocess

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--check', action='store_true', help='compare without writing')
parser.add_argument('--legacy', action='store_true', help='use the c50e9e0 definitions')
args = parser.parse_args()


def convert(name, count):
    rel = 'content/' + name + '_defs.gd'
    if args.legacy:
        source = subprocess.check_output(
            ['git', 'show', 'c50e9e0df344c300d67f59702b293c9127083303:' + rel],
            cwd=root.parent, encoding='utf8')
    else:
        source = (root.parent/rel).read_text(encoding='utf8')
    data = source.split('return [', 1)[1].split('\n\t]', 1)[0]
    data = re.sub(r'(Vector2|Color)\(([^()]+)\)', r'[\2]', data)
    data = json.loads(re.sub(r',\s*([}\]])', r'\1', '[' + data + ']'))
    if len(data) != count or len({r['id'] for r in data}) != count:
        raise ValueError('Invalid or duplicate definitions in ' + rel)
    return {'version': 1, 'items': data}


definitions = {name: convert(name, count) for name, count in [('round', 4), ('equipment', 6)]}
for name, data in definitions.items():
    path = root/'Content/Cablefield/Data'/(name + '.json')
    if args.check:
        if json.loads(path.read_text(encoding='utf8')) != data:
            raise SystemExit('Outdated definitions: ' + str(path))
    else:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf8')
    print('Checked' if args.check else 'Converted', name, len(data['items']))
