"""Patch libil2cpp.so so the game's Lua loader looks on disk first.

LuaFramework.LuaLoader.ReadFile only reads from disk when the script name ends with "#A".
After the patch every name is looked up in the search folders first and falls back to the bundles.
LuaManager.StartMain also registers the override folder; the original only does that on a restart.
Only works on version 1.0.38 (56), arm64; anything else is refused.
usage: python3 -I patch_loader.py libil2cpp.so OUT.so
"""
import hashlib, struct, sys

SHA = '922437d9e43bcfa7045d8ec5ba89b554ed6ff21fe82aaf762923ad11009ccc07'
BUNDLE = 0x2f3a050      # where the original goes for names without "#A"


def to_offset(d, va):
    phoff, = struct.unpack_from('<Q', d, 0x20)
    size, count = struct.unpack_from('<HH', d, 0x36)
    for i in range(count):
        kind, _, off, addr, _, filesz = struct.unpack_from('<IIQQQQ', d, phoff + i * size)
        if kind == 1 and addr <= va < addr + filesz:
            return va - addr + off
    raise SystemExit('address not mapped')


def branch(word, at, target):
    """Same tbz/tbnz instruction, new target."""
    return word & ~(0x3fff << 5) | ((target - at) // 4 & 0x3fff) << 5


def main(src, out):
    d = bytearray(open(src, 'rb').read())
    if hashlib.sha256(d).hexdigest() != SHA:
        raise SystemExit('unknown libil2cpp.so, not patched')
    word = lambda va: struct.unpack_from('<I', d, to_offset(d, va))[0]
    MOV = lambda rd, rm: 0xaa0003e0 | rm << 16 | rd
    changes = {
        0x2f39fe4: (None, 0xd503201f),              # do not skip the disk lookup
        0x2f3a014: (MOV(19, 0), MOV(22, 0)),        # keep the found path in x22, x19 stays "this"
        0x2f3a01c: (None, branch(word(0x2f3a01c), 0x2f3a01c, BUNDLE)),
        0x2f3a020: (MOV(0, 19), MOV(0, 22)),
        0x2f3a02c: (None, branch(word(0x2f3a02c), 0x2f3a02c, BUNDLE)),
        0x2f3a030: (MOV(0, 19), MOV(0, 22)),
        # StartMain reads the clock only for a log line: call InitLuaPath(this) there instead
        0x2f40d88: (0xaa1f03e0, MOV(0, 19)),
        0x2f40d8c: (None, 0x94000000 | (0x2f4112c - 0x2f40d8c) // 4 & 0x3ffffff),
    }
    for va, (old, new) in changes.items():
        assert old is None or word(va) == old, hex(va)
        struct.pack_into('<I', d, to_offset(d, va), new)
    open(out, 'wb').write(d)
    print('patched', out)


if __name__ == '__main__':
    main(*sys.argv[1:3])
