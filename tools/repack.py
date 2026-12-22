"""Copy an APK, replacing or adding the files of a folder and dropping the old signature.
usage: python3 -I repack.py IN.apk FOLDER OUT.apk"""
import os, re, sys, zipfile

src, folder, out = sys.argv[1:4]
new = {}
for root, _, names in os.walk(folder):
    for n in names:
        p = os.path.join(root, n)
        new[os.path.relpath(p, folder).replace(os.sep, '/')] = p
signature = re.compile(r'META-INF/([^/]+\.(SF|RSA|DSA|EC)|MANIFEST\.MF)$')
with zipfile.ZipFile(src) as a, zipfile.ZipFile(out, 'w') as b:
    for info in a.infolist():
        if signature.match(info.filename) or info.is_dir():
            continue
        data = open(new.pop(info.filename), 'rb').read() if info.filename in new else a.read(info)
        entry = zipfile.ZipInfo(info.filename, (1981, 1, 1, 1, 1, 2))
        entry.compress_type = info.compress_type
        b.writestr(entry, data)
    for name in sorted(new):
        entry = zipfile.ZipInfo(name, (1981, 1, 1, 1, 1, 2))
        entry.compress_type = zipfile.ZIP_DEFLATED
        b.writestr(entry, open(new[name], 'rb').read())
