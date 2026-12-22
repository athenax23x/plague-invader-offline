"""Unpack the user's own game archives into the work folder.

usage: python3 -I extract.py LUA_ARCHIVE.7z CONFIG_ARCHIVE.7z WORK_DIR
needs: pip install py7zr UnityPy
"""
import collections, os, sys, tempfile
import py7zr, UnityPy


def unpack(archive, out):
    with py7zr.SevenZipFile(archive) as z:
        names = z.getnames()
        assert not any(n.startswith('/') or '..' in n.split('/') for n in names), 'unsafe archive'
        z.extractall(out)


def dump(folder, out, strip):
    count, errors = 0, collections.Counter()
    for root, _, files in os.walk(folder):
        for name in files:
            try:
                env = UnityPy.load(os.path.join(root, name))
                for path, obj in env.container.items():
                    if obj.type.name != 'TextAsset':
                        continue
                    text = obj.read().m_Script
                    data = text.encode('utf-8', 'surrogateescape') if isinstance(text, str) else bytes(text)
                    rel = os.path.normpath(path.lower().replace(strip, ''))
                    if rel.startswith(('..', '/')):
                        continue
                    target = os.path.join(out, rel)
                    os.makedirs(os.path.dirname(target), exist_ok=True)
                    with open(target, 'wb') as f:
                        f.write(data)
                    count += 1
            except Exception as error:
                errors[repr(error)] += 1
    print(out, 'files', count, 'errors', sum(errors.values()), list(errors)[:2])


if __name__ == '__main__':
    scripts, configs, work = sys.argv[1:4]
    with tempfile.TemporaryDirectory() as tmp:
        unpack(scripts, os.path.join(tmp, 'scripts'))
        dump(os.path.join(tmp, 'scripts'), os.path.join(work, 'lua'), 'assets/code/luaframework/')
        unpack(configs, os.path.join(tmp, 'configs'))
        dump(os.path.join(tmp, 'configs'), os.path.join(work, 'cfg'), '')
