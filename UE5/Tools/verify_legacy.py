"""Verify the frozen bootstrap manifest against original Git blobs, not newer edits."""
import hashlib
from pathlib import Path
import subprocess

project = Path(__file__).resolve().parents[1]
repo = project.parent
ref = 'c50e9e0df344c300d67f59702b293c9127083303'
manifest = (project/'docs/migration/GODOT_TREE.txt').read_text(encoding='utf8').splitlines()
paths = ['assets', 'content', 'simulation', 'presentation', 'systems', 'tests', 'project.godot']
tree = subprocess.check_output(['git', 'ls-tree', '-r', ref, '--', *paths], cwd=repo)
if tree.decode('utf8').splitlines() != manifest:
    raise ValueError('Bootstrap manifest differs from the original Git tree')

oids = [line.split()[2] for line in manifest]
request = ''.join(oid + '\n' for oid in oids).encode('ascii')
blobs = subprocess.check_output(['git', 'cat-file', '--batch'], input=request, cwd=repo)
offset = 0
for oid in oids:
    end = blobs.index(b'\n', offset)
    actual, kind, size = blobs[offset:end].split()
    if actual.decode() != oid or kind != b'blob':
        raise ValueError('Unexpected object ' + oid)
    offset = end + 1
    data = blobs[offset:offset+int(size)]
    if hashlib.sha1(b'blob ' + size + b'\0' + data).hexdigest() != oid:
        raise ValueError('Damaged blob ' + oid)
    offset += int(size) + 1
print(len(oids), 'historical source blobs verified against', ref)
