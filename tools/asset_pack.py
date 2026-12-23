"""Use the asset pack of Idle Survivors with the app of Plague Invader.

Both games run on the same engine code, and the pack holds everything the merged client shows. Android only installs
the pack beside the app when both carry the same package name and version, and the game only looks in the pack for the
bundles its own list names. So the pack gets a new AndroidManifest.xml and the app a new list; no bundle is changed.

usage: python3 -I asset_pack.py extract  PACK.apk WORK_DIR          scripts, tables and texts, for merge_client.lua
       python3 -I asset_pack.py manifest PACK.apk BASE.apk FOLDER   writes FOLDER/AndroidManifest.xml, for the pack
       python3 -I asset_pack.py list     PACK.apk BASE.apk FOLDER   writes FOLDER/assets/bin/Data/..., for the app
       python3 -I asset_pack.py override CLIENT WORK_DIR PACK.apk FOLDER   the client files that differ from the pack's
needs: pip install UnityPy (extract only)
"""
import os, struct, sys, zipfile

BUNDLES = 'assets/Bundles/'
MANIFEST = 'AndroidManifest.xml'
SCRIPTS = 'Assets/Code/LuaFramework/Lua/'
LIST_START = struct.pack('<i14s2x', 14, b'PlayerSettings')


# ------------------------------------------------------------------ AndroidManifest.xml in its binary form
def chunks(d):
    """Position and size of the chunks inside the outer one."""
    kind, head, size = struct.unpack_from('<HHI', d, 0)
    assert kind == 3 and size == len(d), 'not a binary manifest'
    at = head
    while at < size:
        length, = struct.unpack_from('<I', d, at + 4)
        yield at, length
        at += length
    assert at == size


def read_pool(d, at):
    """The strings of the pool as bytes, and whether they are UTF-8."""
    kind, head, size, count, styles, flags, start, _ = struct.unpack_from('<HHIIIIII', d, at)
    assert kind == 1 and styles == 0, 'unexpected string pool'
    utf8, out = bool(flags & 0x100), []
    for i in range(count):
        p = at + start + struct.unpack_from('<I', d, at + head + 4 * i)[0]
        if utf8:
            p += 2 if d[p] & 0x80 else 1
            n = d[p]
            if n & 0x80:
                n = (n & 0x7f) << 8 | d[p + 1]
                p += 1
            out.append(d[p + 1:p + 1 + n].decode('utf-8'))
        else:
            n, = struct.unpack_from('<H', d, p)
            assert n < 0x8000, 'string too long'
            out.append(d[p + 2:p + 2 + 2 * n].decode('utf-16-le'))
    return out, utf8, flags


def make_pool(strings, utf8, flags):
    body, places = b'', []
    for s in strings:
        places.append(len(body))
        raw = s.encode('utf-8' if utf8 else 'utf-16-le')
        assert s.isascii() and len(s) < 0x80, 'string not supported'
        body += bytes([len(s), len(raw)]) + raw + b'\0' if utf8 else struct.pack('<H', len(s)) + raw + b'\0\0'
    body += b'\0' * (-len(body) % 4)
    start = 28 + 4 * len(strings)
    # the strings may no longer be in order, so the "sorted" flag goes
    head = struct.pack('<HHIIIIII', 1, 28, start + len(body), len(strings), 0, flags & ~1, start, 0)
    return head + struct.pack('<%dI' % len(places), *places) + body


def tag_values(d, strings, at):
    """{attribute name: (position of the attribute, its number, its text)} of a start tag."""
    first, size, count = struct.unpack_from('<HHH', d, at + 16 + 8)
    out = {}
    for i in range(count):
        p = at + 16 + first + i * size
        _, name, text, _, _, kind, value = struct.unpack_from('<IIIHBBI', d, p)
        out[strings[name]] = (p, value if kind in (0x10, 0x11) else None, strings[text] if text != 0xffffffff else None)
    return out


def root_tag(d):
    pool = next(at for at, _ in chunks(d))
    strings, utf8, flags = read_pool(d, pool)
    for at, _ in chunks(d):
        if struct.unpack_from('<H', d, at)[0] == 0x102:
            assert strings[struct.unpack_from('<I', d, at + 20)[0]] == 'manifest'
            return strings, utf8, flags, at, tag_values(d, strings, at)
    raise AssertionError('no manifest tag')


def package_of(d):
    values = root_tag(d)[4]
    return values['package'][2], values['versionCode'][1]


def join_app(pack, app):
    """The pack's manifest with the package name and version code of the app."""
    name, code = package_of(app)
    strings, utf8, flags, at, values = root_tag(pack)
    assert values.get('split', (0, 0, None))[2] == 'install_time_pack', 'not the asset pack'
    out = bytearray(pack)
    struct.pack_into('<I', out, values['versionCode'][0] + 16, code)
    old = values['package'][2]
    assert strings.count(old) == 1
    strings[strings.index(old)] = name
    pool, size = next(chunks(pack))
    out[pool:pool + size] = make_pool(strings, utf8, flags)
    struct.pack_into('<I', out, 4, len(out))
    out = bytes(out)
    assert package_of(out) == (name, code)
    return out


# ------------------------------------------------------------------ the app's list of bundles
def text(s):
    s = s.encode()
    return struct.pack('<i', len(s)) + s + b'\0' * (-len(s) % 4)


def bundle_list(raw, names):
    """The PlayerSettings object of the asset engine: a name, the bundles inside the app, the manifests."""
    def read(at):
        n, = struct.unpack_from('<i', raw, at)
        end = at + 4 + n
        return raw[at + 4:end].decode(), end + (-end % 4)

    def read_all(at):
        n, = struct.unpack_from('<i', raw, at)
        at, out = at + 4, []
        for _ in range(n):
            s, at = read(at)
            out.append(s)
        return out, at
    name, at = read(28)
    assert name == 'PlayerSettings'
    old, end = read_all(at)
    manifests, last = read_all(end)
    assert manifests == ['PW'] and last == len(raw), 'unexpected list'
    return raw[:at] + struct.pack('<i', len(names)) + b''.join(map(text, names)) + raw[end:], old


def replace_list(data, names):
    """A serialized file with that one object, rebuilt with other names; everything else stays as it was."""
    size, start = struct.unpack_from('>qq', data, 0x18)
    raw = data[start:]
    assert size == len(data), 'unexpected file'
    new, old = bundle_list(raw, names)
    entry = struct.pack('<qqI', 1, 0, len(raw))         # object 1, at the start of the data, that long
    assert data[:start].count(entry) == 1, 'unexpected object table'
    head = bytearray(data[:start].replace(entry, struct.pack('<qqI', 1, 0, len(new))))
    struct.pack_into('>q', head, 0x18, start + len(new))
    return bytes(head) + new, old


def new_list(pack, base):
    """(file name inside the app, new content)"""
    with zipfile.ZipFile(pack) as z:
        names = [n[len(BUNDLES):] for n in z.namelist() if n.startswith(BUNDLES)]
    assert len(names) > 5000 and 'pw' in names and 'pw.version' in names, 'not the asset pack'
    with zipfile.ZipFile(base) as z:
        # the other hit, globalgamemanagers.assets, only holds the class of that name
        found = [n for n in z.namelist() if n.startswith('assets/bin/Data/') and '.' not in n and LIST_START in z.read(n)]
        assert len(found) == 1, found
        data = z.read(found[0])
    out, old = replace_list(data, names)
    assert replace_list(out, old) == (data, names), 'the list cannot be read back'
    return found[0], out


# ------------------------------------------------------------------ scripts, tables, texts
def texts(pack, wanted):
    """(path with its original case, content) of every text in the bundles whose name has one of the words."""
    import UnityPy
    with zipfile.ZipFile(pack) as z:
        for n in z.namelist():
            if not n.endswith('.bundle') or not any(w in n for w in wanted):
                continue
            for path, item in UnityPy.load(z.read(n)).container.items():
                if item.type.name == 'TextAsset':
                    s = item.read().m_Script
                    yield path, s if isinstance(s, bytes) else s.encode('utf-8', 'surrogateescape')


def place(path):
    """Where a text goes in the work folder, or None."""
    low = path.lower()
    assert not low.startswith('/') and '..' not in low.split('/')
    if low.startswith('assets/code/luaframework/lua/configs/'):
        return 'cfg/' + low
    if low.startswith('assets/code/luaframework/'):
        return 'lua/' + low[len('assets/code/luaframework/'):]
    if low.startswith('assets/ressource/language/en/'):
        return 'cfg/assets/code/luaframework/lua/language/en/' + low[len('assets/ressource/language/en/'):]


def overrides(client, work, pack):
    """(name for the game's loader, content) of the client's scripts and tables that are not the pack's own."""
    with zipfile.ZipFile(pack) as z:
        parts = z.read(BUNDLES + 'pw').decode('utf-8').replace('\r', '').split('\n[')
    rows = {p.split(']', 1)[0].lstrip('['): p.split('\n')[1:] for p in parts}
    folders = dict(r.split(',', 1) for r in rows['Directories'] if r)
    names = {}
    for r in filter(None, rows['Paths']):
        _, folder, name = r.split(',', 2)
        path = folders[folder] + '/' + name
        if path.startswith(SCRIPTS):
            names[place(path)] = path[len(SCRIPTS):]
    for part in ('lua', 'cfg'):
        for root, _, files in os.walk(os.path.join(client, part)):
            for f in files:
                path = os.path.relpath(os.path.join(root, f), client).replace(os.sep, '/')
                old = os.path.join(work, path)
                with open(os.path.join(root, f), 'rb') as new:
                    data = new.read()
                if os.path.isfile(old):
                    with open(old, 'rb') as g:
                        if g.read() == data:
                            continue
                # the game asks for the exact name, so one the pack does not know could never be loaded
                assert path in names and names[path].endswith('.lua.txt'), 'unknown file ' + path
                yield names[path][:-4], data


def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'wb') as f:
        f.write(data)


def main(what, *args):
    if what == 'extract':
        pack, work = args
        count = 0
        for path, data in texts(pack, ('luaframework', 'pw_config', '_language_en_')):
            if place(path):
                write(os.path.join(work, place(path)), data)
                count += 1
        print('files', count)
    elif what == 'manifest':
        pack, base, out = args
        with zipfile.ZipFile(pack) as a, zipfile.ZipFile(base) as b:
            write(os.path.join(out, MANIFEST), join_app(a.read(MANIFEST), b.read(MANIFEST)))
    elif what == 'list':
        pack, base, out = args
        name, data = new_list(pack, base)
        write(os.path.join(out, name), data)
        print('written', name)
    elif what == 'override':
        client, work, pack, out = args
        count = 0
        for name, data in overrides(client, work, pack):
            write(os.path.join(out, name), data)
            count += 1
        assert count, 'the client is not merged'
        print('changed client files', count)
    else:
        raise SystemExit(__doc__)


if __name__ == '__main__':
    main(*sys.argv[1:])
