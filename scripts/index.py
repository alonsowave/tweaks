"""Genera la fuente APT: python3 scripts/index.py <carpeta con debs/>"""
import bz2, email.utils, gzip, hashlib, html, pathlib, subprocess, sys

URL = 'https://alonsoqramos99.github.io/tweaks/'
site = pathlib.Path(sys.argv[1])
root = pathlib.Path(__file__).resolve().parent.parent
stanzas, items, seen = [], [], set()

for deb in sorted((site / 'debs').glob('*.deb')):
    control = subprocess.check_output(['dpkg-deb', '-f', str(deb)], text=True, encoding='utf-8').strip()
    get = lambda f: subprocess.check_output(['dpkg-deb', '-f', str(deb), f], text=True, encoding='utf-8').strip()
    key = (get('Package'), get('Version'), get('Architecture'))
    if key in seen or not all(key):
        sys.exit(f'paquete repetido o incompleto: {deb.name} {key}')
    seen.add(key)
    data = deb.read_bytes()
    stanzas.append(f'{control}\nFilename: debs/{deb.name}\nSize: {len(data)}\n'
                   f'MD5sum: {hashlib.md5(data).hexdigest()}\nSHA256: {hashlib.sha256(data).hexdigest()}\n')
    kind = 'rootless' if key[2] == 'iphoneos-arm64' else 'rootful'
    items.append(f'<li><a href="debs/{html.escape(deb.name)}">{html.escape(get("Name"))} {html.escape(key[1])} ({kind})</a>'
                 f'<br>{html.escape(get("Description"))}</li>')

if not stanzas:
    sys.exit('no hay ningún .deb')
packages = '\n'.join(stanzas).encode()
files = {'Packages': packages, 'Packages.gz': gzip.compress(packages, mtime=0), 'Packages.bz2': bz2.compress(packages)}
for name, data in files.items():
    (site / name).write_bytes(data)
release = ('Origin: Tweaks de alonsoqramos99\nLabel: Tweaks de alonsoqramos99\nSuite: stable\nVersion: 1.0\nCodename: ios\n'
           'Architectures: iphoneos-arm iphoneos-arm64\nComponents: main\nDescription: Tweaks para iOS con jailbreak\n'
           f'Date: {email.utils.formatdate(usegmt=True)}\n')
for title, algorithm in (('MD5Sum', 'md5'), ('SHA256', 'sha256')):
    release += title + ':\n' + ''.join(f' {hashlib.new(algorithm, d).hexdigest()} {len(d)} {n}\n' for n, d in files.items())
(site / 'Release').write_text(release, encoding='utf-8')
page = (root / 'web/index.html').read_text(encoding='utf-8')
(site / 'index.html').write_text(page.replace('{{URL}}', URL).replace('{{ITEMS}}', '\n'.join(items)), encoding='utf-8')
(site / 'CydiaIcon.png').write_bytes((root / 'web/CydiaIcon.png').read_bytes())
