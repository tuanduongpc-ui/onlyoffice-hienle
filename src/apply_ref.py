# Ban tham chieu (Python) cua thuat toan trong install.ps1 - dung de thu nghiem
import json, re, os, sys, shutil

def apply(main_dir, spec):
    files = {}
    def read(rel):
        if rel not in files:
            p = os.path.join(main_dir, rel)
            files[rel] = open(p, encoding='utf-8-sig', newline='').read() if os.path.isfile(p) else None
        return files[rel]
    js = list(dict.fromkeys(spec['candidates']['controller'] + spec['candidates']['view']))
    for rel in js:
        t = read(rel)
        if t is not None and spec['mark'] in t:
            return 'already'
    # Ban cu (dau cu) -> tra file goc tu .orig roi va lai
    if any(read(rel) is not None and any(lm in read(rel) for lm in spec['legacy_marks']) for rel in js):
        for rel in spec['backup_files']:
            p = os.path.join(main_dir, rel)
            if os.path.isfile(p + '.orig'):
                shutil.copy2(p + '.orig', p)
        files.clear()
        for rel in js:
            t = read(rel)
            if t is not None and any(lm in t for lm in spec['legacy_marks']):
                return 'legacy-no-backup'
    # chon file cho tung vai tro: file chua TAT CA pattern cua vai tro do (moi pattern dung 1 lan)
    out = {}
    for role in ('controller', 'view'):
        rules = [r for r in spec['rules'] if r['role'] == role]
        hit = 0
        for rel in spec['candidates'][role]:
            t = out.get(rel, read(rel))
            if t is None:
                continue
            if not all(len(re.findall(r['pattern'], t)) == 1 for r in rules):
                continue
            for r in rules:
                m = re.search(r['pattern'], t)
                rep = r['template'].replace('{{0}}', m.group(0))
                for i in range(1, (m.lastindex or 0) + 1):
                    rep = rep.replace('{{%d}}' % i, m.group(i) or '')
                t = t[:m.start()] + rep + t[m.end():]
            out[rel] = t
            hit += 1
        if hit == 0:
            return 'nomatch-' + role
    for rel, t in out.items():
        p = os.path.join(main_dir, rel)
        shutil.copy2(p, p + '.orig')
        open(p, 'w', encoding='utf-8', newline='').write(t)
    css = os.path.join(main_dir, 'resources', 'css', 'app.css')
    shutil.copy2(css, css + '.orig')
    open(css, 'a', encoding='utf-8', newline='').write(spec['css'])
    return 'ok ' + ','.join(sorted(out))

if __name__ == '__main__':
    print(apply(sys.argv[1], json.load(open(sys.argv[2], encoding='utf-8'))))
