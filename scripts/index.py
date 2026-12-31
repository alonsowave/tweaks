"""Genera la fuente APT a partir de docs/debs/: python scripts/index.py docs"""
import bz2, email.utils, gzip, hashlib, html, io, pathlib, re, sys, tarfile


def read_control(data):
    """Texto de control de un .deb (archivo ar con control.tar.xz o .gz)"""
    if data[:8] != b'!<arch>\n':
        raise ValueError('no es un .deb')
    at = 8
    while at < len(data):
        name, size = data[at:at + 16].decode().strip().rstrip('/'), int(data[at + 48:at + 58])
        if name.startswith('control.tar'):
            with tarfile.open(fileobj=io.BytesIO(data[at + 60:at + 60 + size])) as tar:
                return tar.extractfile(next(m for m in tar if m.name.lstrip('./') == 'control')).read().decode('utf-8').strip()
        at += 60 + size + size % 2
    raise ValueError('sin control.tar')


URL = 'https://alonsowave.github.io/tweaks/'
site = pathlib.Path(sys.argv[1])
root = pathlib.Path(__file__).resolve().parent.parent
stanzas, items, seen = [], [], set()

for deb in sorted((site / 'debs').glob('*.deb')):
    data = deb.read_bytes()
    control = read_control(data)
    fields = dict(re.findall(r'^([\w-]+): (.*)$', control, re.M))
    get = lambda f: fields.get(f, '')
    key = (get('Package'), get('Version'), get('Architecture'))
    if key in seen or not all(key):
        sys.exit(f'paquete repetido o incompleto: {deb.name} {key}')
    seen.add(key)
    stanzas.append(f'{control}\nFilename: debs/{deb.name}\nSize: {len(data)}\n'
                   f'MD5sum: {hashlib.md5(data).hexdigest()}\nSHA256: {hashlib.sha256(data).hexdigest()}\n')
    kind = {'iphoneos-arm64': 'rootless', 'iphoneos-arm64e': 'roothide'}.get(key[2], 'rootful')
    items.append(f'<li><a href="debs/{html.escape(deb.name)}">{html.escape(get("Name"))} {html.escape(key[1])} ({kind})</a>'
                 f'<br>{html.escape(get("Description"))}</li>')

if not stanzas:
    sys.exit('no hay ningún .deb')
packages = '\n'.join(stanzas).encode()
files = {'Packages': packages, 'Packages.gz': gzip.compress(packages, mtime=0), 'Packages.bz2': bz2.compress(packages)}
for name, data in files.items():
    (site / name).write_bytes(data)
release = ('Origin: Tweaks de alonsowave\nLabel: Tweaks de alonsowave\nSuite: stable\nVersion: 1.0\nCodename: ios\n'
           'Architectures: iphoneos-arm iphoneos-arm64 iphoneos-arm64e\nComponents: main\nDescription: Tweaks para iOS con jailbreak\n'
           f'Date: {email.utils.formatdate(usegmt=True)}\n')
for title, algorithm in (('MD5Sum', 'md5'), ('SHA256', 'sha256')):
    release += title + ':\n' + ''.join(f' {hashlib.new(algorithm, d).hexdigest()} {len(d)} {n}\n' for n, d in files.items())
(site / 'Release').write_bytes(release.encode())
page = (root / 'web/index.html').read_text(encoding='utf-8')
(site / 'index.html').write_bytes(page.replace('{{URL}}', URL).replace('{{ITEMS}}', '\n'.join(items)).encode())
(site / 'CydiaIcon.png').write_bytes((root / 'web/CydiaIcon.png').read_bytes())
