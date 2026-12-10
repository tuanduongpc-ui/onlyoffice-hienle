# Ban tham chieu (Python) cua buoc Viet hoa trong install.ps1
import json, os, sys, shutil

EDITORS = ['documenteditor', 'presentationeditor', 'spreadsheeteditor', 'pdfeditor']


def esc(s):
    out = []
    for ch in s:
        o = ord(ch)
        if ch == '\\': out.append('\\\\')
        elif ch == '"': out.append('\\"')
        elif ch == '\n': out.append('\\n')
        elif ch == '\r': out.append('\\r')
        elif ch == '\t': out.append('\\t')
        elif o < 0x20: out.append('\\u%04x' % o)
        else: out.append(ch)
    return ''.join(out)


def dump(d):
    return '{' + ','.join('"%s":"%s"' % (esc(k), esc(v)) for k, v in d.items()) + '}'


SENT = 'HienLe.Locale.Version'


def merge_file(path, en, overrides, dictionary, ver):
    if not os.path.isfile(path):
        return 'skip'
    cur = json.loads(open(path, encoding='utf-8-sig').read())
    if cur.get(SENT) == ver:
        return 'same'
    if SENT not in cur:
        shutil.copy2(path, path + '.orig')   # ban goc (chua Viet hoa) -> sao luu
    new = dict(cur)
    if dictionary is not None:
        for k, v in en.items():
            if isinstance(v, str) and (k not in new or new[k] == v) and v in dictionary:
                new[k] = dictionary[v]
    for k, v in overrides.items():
        new[k] = v
    new[SENT] = ver
    open(path, 'w', encoding='utf-8', newline='').write(dump(new))
    return 'ok'


def apply(apps_dir, spec, dictionary):
    res = {}
    for ed in EDITORS:
        loc = os.path.join(apps_dir, ed, 'main', 'locale')
        enp = os.path.join(loc, 'en.json')
        if not os.path.isfile(enp):
            continue
        en = json.load(open(enp, encoding='utf-8-sig'))
        ov_vi = spec['strings']['vi'] if ed == 'spreadsheeteditor' else {}
        ov_en = spec['strings']['en'] if ed == 'spreadsheeteditor' else {}
        res[ed] = (merge_file(os.path.join(loc, 'vi.json'), en, ov_vi, dictionary, spec['locale_version']),
                   merge_file(enp, en, ov_en, None, spec['locale_version']) if ov_en else 'skip')
    return res


if __name__ == '__main__':
    spec = json.load(open(sys.argv[2], encoding='utf-8'))
    dic = json.load(open(sys.argv[3], encoding='utf-8'))
    print(apply(sys.argv[1], spec, dic))
