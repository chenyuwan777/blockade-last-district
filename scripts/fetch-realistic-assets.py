"""Fetch the exact CC0 source data used for the v0.7 head, hands and skin.

Existing matching files are reused. --verify-only checks without network access.
Source code from MakeHuman is not downloaded or embedded.
"""
import argparse
import hashlib
import json
from pathlib import Path
import urllib.request
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
manifest = json.loads((ROOT / 'scripts/realistic-assets.json').read_text())
parser = argparse.ArgumentParser()
parser.add_argument('--verify-only', action='store_true')
args = parser.parse_args()


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else ''


for record in manifest['downloads']:
    path = ROOT / record['path']
    if digest(path) != record['sha256']:
        if args.verify_only:
            raise SystemExit('Missing or changed source: ' + str(path))
        path.parent.mkdir(parents=True, exist_ok=True)
        temp = path.with_suffix(path.suffix + '.part')
        try:
            request = urllib.request.Request(record['url'], headers={'User-Agent': 'Blockade-asset-build/0.7'})
            with urllib.request.urlopen(request, timeout=120) as response, temp.open('wb') as output:
                while chunk := response.read(1024 * 1024):
                    output.write(chunk)
            if digest(temp) != record['sha256']:
                raise SystemExit('Source has changed; hash mismatch: ' + record['url'])
            temp.replace(path)
        finally:
            temp.unlink(missing_ok=True)

for record in manifest['extracted']:
    path = ROOT / record['path']
    if digest(path) != record['sha256']:
        if args.verify_only:
            raise SystemExit('Missing or changed extracted map: ' + str(path))
        with ZipFile(ROOT / record['archive']) as archive:
            content = archive.read(record['member'])
        if hashlib.sha256(content).hexdigest() != record['sha256']:
            raise SystemExit('Archive member does not match the pinned map')
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)

print('Verified %d CC0 downloads and %d extracted skin maps.' %
      (len(manifest['downloads']), len(manifest['extracted'])))
