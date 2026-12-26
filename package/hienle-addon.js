/* OnlyOffice HienLe addon: tuy chon dan kieu MS Office trong menu chuot phai.
   May tinh Tuan Duong - https://github.com/tuanduongpc-ui/onlyoffice-hienle */
(function () {
    if (window.__hlAddon) return;
    window.__hlAddon = 1;

    var path = location.pathname;
    var kind = /spreadsheeteditor/.test(path) ? 'cell' : /presentationeditor/.test(path) ? 'slide' : /documenteditor/.test(path) ? 'word' : '';
    if (!kind) return;


    // Ngon ngu theo giao dien ONLYOFFICE: tieng Viet -> giu nguyen, ngon ngu khac -> tieng Anh
    var EN = {"Dán (P)": "Paste (P)", "Chỉ giá trị (V)": "Values (V)", "Công thức (F)": "Formulas (F)", "Hoán đổi hàng/cột (T)": "Transpose (T)", "Chỉ định dạng (R)": "Formatting (R)", "Dán liên kết (N)": "Paste Link (N)", "Giữ định dạng nguồn (K)": "Keep Source Formatting (K)", "Dán dạng ảnh (U)": "Picture (U)", "Chỉ giữ chữ (T)": "Keep Text Only (T)", "Dùng chủ đề đích (H)": "Use Destination Theme (H)", "Công thức và định dạng số": "Formulas & Number Formatting", "Giữ định dạng nguồn": "Keep Source Formatting", "Không viền": "No Borders", "Giữ độ rộng cột nguồn": "Keep Source Column Widths", "Giá trị và định dạng số": "Values & Number Formatting", "Giá trị và định dạng nguồn": "Values & Source Formatting", "Dán dạng ảnh": "Picture", "Ảnh liên kết": "Linked Picture", "Dữ liệu vừa dán không hỗ trợ kiểu dán này – đã dán bình thường.": "This paste option is not available for the copied data – pasted normally.", "Không áp dụng được kiểu dán này – đã dán bình thường.": "Could not apply this paste option – pasted normally.", "Không truy cập được bộ nhớ tạm. Hãy dùng Ctrl+V.": "Cannot access the clipboard. Please use Ctrl+V.", "Dán đặc biệt…": "Paste Special…", "Tùy chọn dán:": "Paste Options:", "Dán đặc biệt": "Paste Special"};
    function isVi() {
        var l = '';
        try { l = (window.Common && Common.Locale && Common.Locale.getCurrentLanguage && Common.Locale.getCurrentLanguage()) || ''; } catch (e) {}
        if (!l) { try { l = new URLSearchParams(location.search).get('lang') || ''; } catch (e) {} }
        return /^vi/i.test(l);
    }
    function tr(s) { return isVi() ? s : (EN[s] || s); }

    var CB = '<path d="M7 3h6v2H7z" fill="currentColor"/><path d="M5 4h2v2h6V4h2a1 1 0 0 1 1 1v4h-1V5h-1v2H6V5H5v12h4v1H5a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1z" fill="currentColor"/>';
    function ico(badge) {
        return '<svg viewBox="3.5 2.5 20 19" width="26" height="24" xmlns="http://www.w3.org/2000/svg">' + CB +
            '<g transform="translate(10 9)">' + badge + '</g></svg>';
    }
    function txt(t, sz) {
        return '<rect x="0" y="0" width="13" height="12" rx="1.5" fill="#fff" stroke="currentColor" stroke-width="1"/>' +
            '<text x="6.5" y="9.3" font-size="' + (sz || 7.5) + '" font-family="Arial,sans-serif" font-weight="bold" text-anchor="middle" fill="#1f6fd1">' + t + '</text>';
    }
    var I = {
        paste: ico('<rect x="0" y="0" width="13" height="12" rx="1.5" fill="#fff" stroke="currentColor"/><path d="M3 4h7M3 6.5h7M3 9h5" stroke="currentColor"/>'),
        values: ico(txt('123', 6.5)),
        formula: ico(txt('fx', 8)),
        transpose: ico('<rect x="0" y="0" width="13" height="12" rx="1.5" fill="#fff" stroke="currentColor"/><path d="M3 3v6h6" fill="none" stroke="#1f6fd1" stroke-width="1.3"/><path d="M7.5 7.5L9.5 9 7.5 10.5" fill="none" stroke="#1f6fd1" stroke-width="1.3"/>'),
        format: ico('<rect x="0" y="0" width="13" height="12" rx="1.5" fill="#fff" stroke="currentColor"/><path d="M3 3h7v3H3z" fill="#e0a030"/><path d="M6.5 6v4" stroke="currentColor" stroke-width="1.6"/>'),
        link: ico('<rect x="0" y="0" width="13" height="12" rx="1.5" fill="#fff" stroke="currentColor"/><path d="M5 7.5l3-3M4.2 6.3L3.4 7.1a1.5 1.5 0 0 0 2.1 2.1l.8-.8M8.8 5.7l.8-.8a1.5 1.5 0 0 0-2.1-2.1l-.8.8" fill="none" stroke="#1f6fd1" stroke-width="1.2"/>'),
        keepsrc: ico('<rect x="0" y="0" width="13" height="12" rx="1.5" fill="#fff" stroke="currentColor"/><path d="M2.5 9.5l4-6.5 4 6.5" fill="none" stroke="#1f6fd1" stroke-width="1.3"/><path d="M5 9.5h3" stroke="#e0a030" stroke-width="1.6"/>'),
        dest: ico('<rect x="0" y="0" width="13" height="12" rx="1.5" fill="#fff" stroke="currentColor"/><path d="M3 4h7M3 6.5h7M3 9h7" stroke="#1f6fd1" stroke-width="1.1"/>'),
        picture: ico('<rect x="0" y="0" width="13" height="12" rx="1.5" fill="#fff" stroke="currentColor"/><path d="M2 10l3.2-4 2.3 2.7L9 7l2.5 3z" fill="#2e9e5b"/><circle cx="9.5" cy="3.8" r="1.2" fill="#e0a030"/>'),
        text: ico(txt('A', 9))
    };

    // [ten bien Asc.c_oSpecialPasteProps, bieu tuong, chu goi y]
    var ROWS = {
        cell: [
            ['paste', 'paste', 'Dán (P)'],
            ['pasteOnlyValues', 'values', 'Chỉ giá trị (V)'],
            ['pasteOnlyFormula', 'formula', 'Công thức (F)'],
            ['transpose', 'transpose', 'Hoán đổi hàng/cột (T)'],
            ['pasteOnlyFormating', 'format', 'Chỉ định dạng (R)'],
            ['link', 'link', 'Dán liên kết (N)']
        ],
        word: [
            ['sourceformatting', 'keepsrc', 'Giữ định dạng nguồn (K)'],
            ['picture', 'picture', 'Dán dạng ảnh (U)'],
            ['keepTextOnly', 'text', 'Chỉ giữ chữ (T)']
        ],
        slide: [
            ['destinationFormatting', 'dest', 'Dùng chủ đề đích (H)'],
            ['sourceformatting', 'keepsrc', 'Giữ định dạng nguồn (K)'],
            ['picture', 'picture', 'Dán dạng ảnh (U)'],
            ['keepTextOnly', 'text', 'Chỉ giữ chữ (T)']
        ]
    };
    var MORE = [
        ['formulaNumberFormat', 'Công thức và định dạng số'],
        ['formulaAllFormatting', 'Giữ định dạng nguồn'],
        ['formulaWithoutBorders', 'Không viền'],
        ['formulaColumnWidth', 'Giữ độ rộng cột nguồn'],
        ['valueNumberFormat', 'Giá trị và định dạng số'],
        ['valueAllFormating', 'Giá trị và định dạng nguồn'],
        ['picture', 'Dán dạng ảnh'],
        ['linkedPicture', 'Ảnh liên kết']
    ];

    var css = '' +
        '.hl-paste-row{padding:2px 0 4px 0;cursor:default}' +
        '.hl-paste-row .hl-pl{padding:2px 12px 2px 28px;font-weight:bold;white-space:nowrap}' +
        '.hl-paste-row .hl-pb{display:flex;gap:2px;padding:0 10px 0 26px}' +
        '.hl-paste-row .hl-pi{width:32px;height:30px;padding:0;display:flex;align-items:center;justify-content:center;border:1px solid transparent;border-radius:3px;cursor:pointer;color:var(--text-normal,#444);background:none}' +
        '.hl-paste-row .hl-pi svg{width:26px!important;height:24px!important;display:block}' +
        '.hl-paste-row .hl-pi:hover{background:var(--highlight-button-hover,#e0e0e0);border-color:var(--border-regular-control,#c0c0c0)}' +
        '.hl-paste-more>a{position:relative}' +
        '.hl-paste-more>a:after{content:"";position:absolute;right:10px;top:50%;margin-top:-4px;border:4px solid transparent;border-left-color:currentColor}' +
        '#hl-paste-sub{position:fixed;z-index:10000;min-width:220px;padding:4px 0;background:var(--background-normal,#fff);border:1px solid var(--border-regular-control,#c0c0c0);border-radius:4px;box-shadow:0 2px 8px rgba(0,0,0,.2);display:none;list-style:none;margin:0}' +
        '#hl-paste-sub li{padding:5px 20px;cursor:pointer;white-space:nowrap;color:var(--text-normal,#444)}' +
        '#hl-paste-sub li.dis{opacity:.45;cursor:default}' +
        '#hl-paste-sub li:not(.dis):hover{background:var(--highlight-button-hover,#e0e0e0)}' +
        '#hl-paste-sub li.sep{padding:0;margin:4px 0;height:1px;background:var(--border-divider,#ddd)}' +
        '#hl-toast{position:fixed;left:50%;bottom:60px;transform:translateX(-50%);background:#333;color:#fff;padding:8px 14px;border-radius:4px;z-index:10001;font-size:12px;display:none}';

    function api() {
        return (window.Asc && Asc.editor) || window.editor || (window.g_asc_plugins && window.g_asc_plugins.api) || null;
    }

    var pending = null, pendingTimer = 0, hooked = null;

    function toast(msg) {
        var t = document.getElementById('hl-toast');
        if (!t) { t = document.createElement('div'); t.id = 'hl-toast'; document.body.appendChild(t); }
        t.textContent = msg; t.style.display = 'block';
        clearTimeout(t._h); t._h = setTimeout(function () { t.style.display = 'none'; }, 2500);
    }

    function hideMenus() {
        try { Common.UI.Menu.Manager.hideAll(); } catch (e) {}
        $('.open > .dropdown-menu').each(function () { $(this).parent().removeClass('open'); });
        hideSub();
    }

    function applyPending(opts, info) {
        var want = pending;
        pending = null; clearTimeout(pendingTimer);
        if (!want) return;
        var a = api(), P = window.Asc && Asc.c_oSpecialPasteProps;
        if (!a || !P) return;
        if (want === 'dialog') {
            openDialog(opts, info);
            return;
        }
        var v = P[want];
        if (v === undefined) return;
        if (want === 'paste') return;
        var list = opts || [];
        if (list.indexOf(v) < 0) {
            if (want === 'sourceformatting' && list.indexOf(P.paste) >= 0) return;
            // Bang tinh: du lieu tu web/Word khong duoc ONLYOFFICE "moi" Chi gia tri / Chi dinh dang,
            // nhung lenh van chay dung (bo dinh dang / chi lay dinh dang) -> van thu ap dung.
            var forceOk = kind === 'cell' && /^(pasteOnlyValues|pasteOnlyFormula|pasteOnlyFormating|valueNumberFormat|formulaNumberFormat|formulaWithoutBorders)$/.test(want);
            if (!forceOk) {
                toast(tr('Dữ liệu vừa dán không hỗ trợ kiểu dán này – đã dán bình thường.'));
                return;
            }
        }
        // Bang tinh nhan doi tuong SpecialPasteProps; Van ban/Trinh chieu chi nhan so (nhu nut (Ctrl) cua ONLYOFFICE).
        // Truyen nham doi tuong cho Van ban se lam ONLYOFFICE bao loi va khoa tai lieu.
        try {
            if (kind === 'cell') {
                var pr = new Asc.SpecialPasteProps();
                pr.asc_setProps(v);
                a.asc_SpecialPaste(pr);
            } else {
                a.asc_SpecialPaste(v);
            }
        } catch (e) { toast(tr('Không áp dụng được kiểu dán này – đã dán bình thường.')); }
    }

    function openDialog(opts, info) {
        var a = api();
        if (kind === 'cell' && window.SSE && SSE.Views && SSE.Views.SpecialPasteDialog && opts) {
            (new SSE.Views.SpecialPasteDialog({
                props: opts,
                isTable: !!(info && info.asc_getContainTables && info.asc_getContainTables()),
                handler: function (result, settings) {
                    if (result == 'ok' && a) a.asc_SpecialPaste(settings);
                }
            })).show();
        }
    }

    function hookApi() {
        var a = api();
        if (!a || hooked === a || !a.asc_registerCallback) return !!a;
        hooked = a;
        a.asc_registerCallback('asc_onShowSpecialPasteOptions', function (info) {
            if (!pending) return;
            var opts = null;
            try { opts = info && info.asc_getOptions ? info.asc_getOptions() : null; } catch (e) {}
            setTimeout(function () { applyPending(opts, info); }, 0);
        });
        return true;
    }

    function doPaste(which) {
        hideMenus();
        var a = api();
        if (!a) return;
        hookApi();
        pending = which;
        clearTimeout(pendingTimer);
        pendingTimer = setTimeout(function () {
            if (pending && pending !== 'paste') toast(tr('Dữ liệu vừa dán không hỗ trợ kiểu dán này – đã dán bình thường.'));
            pending = null;
        }, 4000);
        // dua con tro ve vung soan thao de lenh Dan nhan dung cho
        try { Common.NotificationCenter.trigger('edit:complete'); } catch (e) {}
        try { a.asc_enableKeyEvents && a.asc_enableKeyEvents(true); } catch (e) {}
        // Bang tinh dung asc_Paste, Van ban/Trinh chieu dung Paste
        var fn = (kind === 'cell' ? (a.asc_Paste || a.Paste) : (a.Paste || a.asc_Paste));
        var ok = false;
        try { ok = fn ? fn.call(a) : false; } catch (e) { ok = false; }
        if (ok === false) {
            pending = null;
            toast(tr('Không truy cập được bộ nhớ tạm. Hãy dùng Ctrl+V.'));
        }
    }

    // ---- menu con "Dan dac biet" (chi Bang tinh) ----
    function sub() {
        var s = document.getElementById('hl-paste-sub');
        if (s) return s;
        s = document.createElement('ul');
        s.id = 'hl-paste-sub';
        var h = '';
        MORE.forEach(function (m) { h += '<li data-v="' + m[0] + '">' + tr(m[1]) + '</li>'; });
        h += '<li class="sep"></li><li data-v="dialog">' + tr('Dán đặc biệt…') + '</li>';
        s.innerHTML = h;
        document.body.appendChild(s);
        s.addEventListener('mousedown', function (e) { e.stopPropagation(); e.preventDefault(); });
        s.addEventListener('click', function (e) {
            var li = e.target.closest('li[data-v]');
            if (!li || li.classList.contains('dis')) return;
            e.stopPropagation();
            doPaste(li.getAttribute('data-v'));
        });
        s.addEventListener('mouseleave', function (e) {
            if (!e.relatedTarget || !e.relatedTarget.closest || !e.relatedTarget.closest('.hl-paste-more')) hideSub();
        });
        return s;
    }
    function showSub(li) {
        var s = sub(), r = li.getBoundingClientRect();
        s.style.display = 'block';
        var w = s.offsetWidth, hgt = s.offsetHeight;
        var x = r.right - 2, y = r.top - 4;
        if (x + w > window.innerWidth) x = r.left - w + 2;
        if (y + hgt > window.innerHeight) y = Math.max(0, window.innerHeight - hgt - 4);
        s.style.left = x + 'px'; s.style.top = y + 'px';
    }
    function hideSub() {
        var s = document.getElementById('hl-paste-sub');
        if (s) s.style.display = 'none';
    }

    function buildRow(pasteLi) {
        var rows = ROWS[kind];
        var li = document.createElement('li');
        li.className = 'hl-paste-row';
        var h = '<div class="hl-pl">' + tr('Tùy chọn dán:') + '</div><div class="hl-pb">';
        rows.forEach(function (r) {
            h += '<button type="button" class="hl-pi" data-v="' + r[0] + '" title="' + tr(r[2]) + '">' + I[r[1]] + '</button>';
        });
        h += '</div>';
        li.innerHTML = h;
        li.addEventListener('mousedown', function (e) { e.stopPropagation(); e.preventDefault(); });
        li.addEventListener('click', function (e) {
            e.stopPropagation(); e.preventDefault();
            var b = e.target.closest('.hl-pi');
            if (b) doPaste(b.getAttribute('data-v'));
        });
        li.addEventListener('mouseenter', hideSub);
        pasteLi.parentNode.insertBefore(li, pasteLi.nextSibling);

        if (kind === 'cell') {
            var more = document.createElement('li');
            more.className = 'hl-paste-more';
            more.innerHTML = '<a tabindex="-1" type="menuitem" style="padding-left:28px">' + tr('Dán đặc biệt') + '</a>';
            more.addEventListener('mousedown', function (e) { e.stopPropagation(); e.preventDefault(); });
            more.addEventListener('mouseenter', function () { showSub(more); });
            more.addEventListener('mouseleave', function (e) {
                if (!e.relatedTarget || !e.relatedTarget.closest || !e.relatedTarget.closest('#hl-paste-sub')) hideSub();
            });
            more.addEventListener('click', function (e) { e.stopPropagation(); e.preventDefault(); showSub(more); });
            li.parentNode.insertBefore(more, li.nextSibling);
        }
    }

    function scan() {
        hookApi();
        $('.dropdown-menu:visible').each(function () {
            var ul = this;
            if (ul.id === 'hl-paste-sub') return;
            $(ul).children('li').each(function () {
                var li = this;
                if (li.style.display === 'none' || li.classList.contains('hl-paste-row')) return;
                if (!$(li).children('a').find('.btn-paste').length) return;
                var nx = li.nextElementSibling;
                if (nx && nx.classList.contains('hl-paste-row')) return;
                buildRow(li);
            });
        });
        // nut Dan bi an (vd. vung pivot) -> an luon hang tuy chon
        $('.hl-paste-row').each(function () {
            var p = this.previousElementSibling;
            var hidden = !p || p.style.display === 'none' || $(p).hasClass('disabled');
            this.style.display = hidden ? 'none' : '';
            var m = this.nextElementSibling;
            if (m && m.classList.contains('hl-paste-more')) m.style.display = hidden ? 'none' : '';
        });
    }

    // ===================== Bang tinh: so thap phan + tuy chon keo dien =====================
    function JS() {
        try { var p = window.g_asc_plugins && g_asc_plugins.api; return p && p.getJsApi ? p.getJsApi() : null; } catch (e) { return null; }
    }
    var MAXR = 1048576, MAXC = 16384;
    function colNum(s) { var n = 0; for (var i = 0; i < s.length; i++) n = n * 26 + (s.charCodeAt(i) - 64); return n; }
    function colStr(n) { var s = ''; while (n > 0) { var m = (n - 1) % 26; s = String.fromCharCode(65 + m) + s; n = Math.floor((n - 1) / 26); } return s; }
    function parseRef(ref) {
        // "$A$1:$C$5", "$A:$A", "$3:$5", "B2"
        ref = String(ref || '').replace(/\$/g, '').split('!').pop();
        var parts = ref.split(':'); if (parts.length === 1) parts.push(parts[0]);
        function one(p) { var m = /^([A-Z]*)(\d*)$/i.exec(p); return m ? { c: m[1] ? colNum(m[1].toUpperCase()) : 0, r: m[2] ? parseInt(m[2], 10) : 0 } : null; }
        var a = one(parts[0]), b = one(parts[1]); if (!a || !b) return null;
        var c1 = a.c || 1, c2 = b.c || MAXC, r1 = a.r || 1, r2 = b.r || MAXR;
        if (!a.c && !b.c) { c1 = 1; c2 = MAXC; }
        if (!a.r && !b.r) { r1 = 1; r2 = MAXR; }
        return { c1: Math.min(c1, c2), c2: Math.max(c1, c2), r1: Math.min(r1, r2), r2: Math.max(r1, r2) };
    }
    function refStr(b) { return colStr(b.c1) + b.r1 + (b.c1 === b.c2 && b.r1 === b.r2 ? '' : ':' + colStr(b.c2) + b.r2); }
    function isNum(v) { return v !== '' && v !== null && v !== undefined && !/^\s*$/.test(v) && isFinite(Number(v)); }

    // --- 1. Tang/giam so thap phan khong phu thuoc o dau ---
    function splitSections(fmt) {
        var out = [], cur = '', q = false;
        for (var i = 0; i < fmt.length; i++) {
            var ch = fmt[i];
            if (ch === '"') q = !q;
            if (ch === '\\' && !q) { cur += ch + (fmt[i + 1] || ''); i++; continue; }
            if (ch === ';' && !q) { out.push(cur); cur = ''; continue; }
            cur += ch;
        }
        out.push(cur); return out;
    }
    function adjSection(sec, d) {
        // tim cum so dau tien ngoai ngoac kep / ngoac vuong
        var q = false, br = false, i, start = -1, end = -1;
        for (i = 0; i < sec.length; i++) {
            var ch = sec[i];
            if (ch === '"' ) { q = !q; continue; }
            if (q) continue;
            if (ch === '[') { br = true; continue; }
            if (ch === ']') { br = false; continue; }
            if (br) continue;
            if (ch === '\\' || ch === '_' || ch === '*') { i++; continue; }
            if ('#0?,.'.indexOf(ch) >= 0) { if (start < 0) start = i; end = i; }
            else if (start >= 0) break;
        }
        if (start < 0 || sec.slice(start, end + 1).indexOf('0') < 0 && sec.slice(start, end + 1).indexOf('#') < 0) return sec;
        var num = sec.slice(start, end + 1), dot = num.indexOf('.');
        if (d > 0) num = dot >= 0 ? num + '0' : num + '.0';
        else {
            if (dot < 0) return sec;
            num = num.slice(0, -1);
            if (num[num.length - 1] === '.') num = num.slice(0, -1);
        }
        return sec.slice(0, start) + num + sec.slice(end + 1);
    }
    function adjustFormat(fmt, d, value) {
        if (!fmt || /^general$/i.test(fmt)) {
            var dec = (String(Number(value)).split('.')[1] || '').length;
            dec += d;
            if (dec < 0) return null;
            return dec === 0 ? '0' : '0.' + new Array(dec + 1).join('0');
        }
        return splitSections(fmt).map(function (s, i) { return i < 3 ? adjSection(s, d) : s; }).join(';');
    }
    function findNumeric(sh, sel) {
        var used = parseRef(sh.GetUsedRange().GetAddress()); if (!used) return null;
        var b = { c1: Math.max(sel.c1, used.c1), c2: Math.min(sel.c2, used.c2), r1: Math.max(sel.r1, used.r1), r2: Math.min(sel.r2, used.r2) };
        if (b.c1 > b.c2 || b.r1 > b.r2) return null;
        var n = 0;
        for (var c = b.c1; c <= b.c2; c++) for (var r = b.r1; r <= b.r2; r++) {
            if (++n > 20000) return null;
            var cell = sh.GetRange(colStr(c) + r);
            if (isNum(cell.GetValue())) return cell;
        }
        return null;
    }
    function fixDigits(a, d) {
        var J = JS(); if (!J) return false;
        var sh = J.GetActiveSheet(), sel = parseRef(J.GetSelection().GetAddress());
        if (!sel || (sel.c1 === sel.c2 && sel.r1 === sel.r2)) return false;
        var act = sh.GetActiveCell && sh.GetActiveCell();
        if (act && isNum(act.GetValue())) return false;          // o dang chon la so -> de ONLYOFFICE tu xu ly
        var cell = findNumeric(sh, sel); if (!cell) return false;
        var nf = adjustFormat(cell.GetNumberFormat(), d, cell.GetValue());
        if (nf === null) return true;
        a.asc_setCellFormat(nf);
        return true;
    }
    function hookDigits(a) {
        if (a.__hlDigits) return; a.__hlDigits = 1;
        ['asc_increaseCellDigitNumbers', 'asc_decreaseCellDigitNumbers'].forEach(function (name, idx) {
            var orig = a[name]; if (typeof orig !== 'function') return;
            a[name] = function () {
                try { if (fixDigits(a, idx === 0 ? 1 : -1)) return; } catch (e) {}
                return orig.apply(a, arguments);
            };
        });
    }

    // --- 2. Nut "Tuy chon keo dien" sau khi keo o vuong goc (giong Excel) ---
    var fill = null;   // {S, T, dir, D, x, y, applied}
    function fillCss() {
        return '#hl-fill-btn{position:fixed;z-index:9999;width:26px;height:20px;border:1px solid var(--border-regular-control,#bbb);border-radius:3px;background:var(--background-normal,#fff);cursor:pointer;display:none;padding:0;box-shadow:0 1px 3px rgba(0,0,0,.2)}' +
            '#hl-fill-btn svg{width:22px;height:16px;display:block;margin:auto}' +
            '#hl-fill-menu{position:fixed;z-index:10000;min-width:210px;padding:4px 0;margin:0;list-style:none;background:var(--background-normal,#fff);border:1px solid var(--border-regular-control,#c0c0c0);border-radius:4px;box-shadow:0 2px 8px rgba(0,0,0,.2);display:none}' +
            '#hl-fill-menu li{padding:5px 14px 5px 28px;cursor:pointer;white-space:nowrap;color:var(--text-normal,#444);position:relative}' +
            '#hl-fill-menu li:hover{background:var(--highlight-button-hover,#e0e0e0)}' +
            '#hl-fill-menu li.on:before{content:"";position:absolute;left:11px;top:50%;margin-top:-4px;width:8px;height:8px;border-radius:50%;background:#1f6fd1}';
    }
    var FILL_OPTS = [
        ['copy', 'Sao chép ô', 'Copy Cells'],
        ['series', 'Điền chuỗi', 'Fill Series'],
        ['format', 'Chỉ điền định dạng', 'Fill Formatting Only'],
        ['noformat', 'Điền không định dạng', 'Fill Without Formatting']
    ];
    function fillUI() {
        var b = document.getElementById('hl-fill-btn');
        if (b) return b;
        b = document.createElement('button'); b.id = 'hl-fill-btn'; b.type = 'button';
        b.title = isVi() ? 'Tùy chọn kéo điền' : 'Auto Fill Options';
        b.innerHTML = '<svg viewBox="0 0 22 16"><rect x="2" y="2" width="9" height="12" fill="#fff" stroke="#666"/><path d="M4 5h5M4 8h5M4 11h5" stroke="#1f6fd1"/><path d="M14 6l3 3 3-3" fill="none" stroke="#444" stroke-width="1.4"/></svg>';
        document.body.appendChild(b);
        var m = document.createElement('ul'); m.id = 'hl-fill-menu'; document.body.appendChild(m);
        b.addEventListener('mousedown', function (e) { e.stopPropagation(); e.preventDefault(); });
        b.addEventListener('click', function (e) {
            e.stopPropagation();
            if (m.style.display === 'block') { m.style.display = 'none'; return; }
            m.innerHTML = FILL_OPTS.map(function (o) {
                return '<li data-v="' + o[0] + '" class="' + (fill && fill.applied === o[0] ? 'on' : '') + '">' + (isVi() ? o[1] : o[2]) + '</li>';
            }).join('');
            var r = b.getBoundingClientRect();
            m.style.display = 'block';
            var x = r.left, y = r.bottom + 2;
            if (x + m.offsetWidth > innerWidth) x = innerWidth - m.offsetWidth - 4;
            if (y + m.offsetHeight > innerHeight) y = r.top - m.offsetHeight - 2;
            m.style.left = x + 'px'; m.style.top = y + 'px';
        });
        m.addEventListener('mousedown', function (e) { e.stopPropagation(); e.preventDefault(); });
        m.addEventListener('click', function (e) {
            var li = e.target.closest('li[data-v]'); if (!li) return;
            e.stopPropagation(); m.style.display = 'none';
            try { applyFill(li.getAttribute('data-v')); } catch (err) { toast((isVi() ? 'Không áp dụng được: ' : 'Could not apply: ') + err.message); }
        });
        return b;
    }
    function hideFill() {
        var b = document.getElementById('hl-fill-btn'), m = document.getElementById('hl-fill-menu');
        if (b) b.style.display = 'none'; if (m) m.style.display = 'none';
        fill = null;
    }
    function showFill(x, y) {
        var b = fillUI();
        b.title = isVi() ? 'Tùy chọn kéo điền' : 'Auto Fill Options';
        b.style.left = Math.min(x + 6, innerWidth - 30) + 'px';
        b.style.top = Math.min(y + 6, innerHeight - 24) + 'px';
        b.style.display = 'block';
    }
    function tiles(S, T, dir) {
        // cap [nguon, dich] de chep lap lai nguon vao phan moi keo
        var out = [], h = S.r2 - S.r1 + 1, w = S.c2 - S.c1 + 1, k, a, z;
        if (dir === 'down') for (a = S.r2 + 1; a <= T.r2; a += h) { z = Math.min(a + h - 1, T.r2); out.push([{ c1: S.c1, c2: S.c2, r1: S.r1, r2: S.r1 + (z - a) }, { c1: S.c1, c2: S.c2, r1: a, r2: z }]); }
        if (dir === 'right') for (a = S.c2 + 1; a <= T.c2; a += w) { z = Math.min(a + w - 1, T.c2); out.push([{ c1: S.c1, c2: S.c1 + (z - a), r1: S.r1, r2: S.r2 }, { c1: a, c2: z, r1: S.r1, r2: S.r2 }]); }
        if (dir === 'up') for (z = S.r1 - 1; z >= T.r1; z -= h) { a = Math.max(z - h + 1, T.r1); out.push([{ c1: S.c1, c2: S.c2, r1: S.r2 - (z - a), r2: S.r2 }, { c1: S.c1, c2: S.c2, r1: a, r2: z }]); }
        if (dir === 'left') for (z = S.c1 - 1; z >= T.c1; z -= w) { a = Math.max(z - w + 1, T.c1); out.push([{ c1: S.c2 - (z - a), c2: S.c2, r1: S.r1, r2: S.r2 }, { c1: a, c2: z, r1: S.r1, r2: S.r2 }]); }
        return out;
    }
    function eachCell(b, fn) { for (var r = b.r1; r <= b.r2; r++) for (var c = b.c1; c <= b.c2; c++) fn(colStr(c) + r, r, c); }
    function snapshot(sh, b) { var o = {}; eachCell(b, function (a) { o[a] = sh.GetRange(a).GetFormula(); }); return o; }
    function runOps(a, ops) {
        // gom moi thay doi vao 1 buoc Hoan tac bang callCommand cua ONLYOFFICE
        window.Asc = window.Asc || {}; Asc.scope = Asc.scope || {};
        Asc.scope.hlOps = ops;
        a.callCommand(function () {
            var sh = Api.GetActiveSheet(), ops = Asc.scope.hlOps;
            for (var i = 0; i < ops.length; i++) {
                var o = ops[i];
                if (o[0] === 'copy') sh.GetRange(o[1]).Copy(sh.GetRange(o[2]));
                else if (o[0] === 'set') sh.GetRange(o[1]).SetValue(o[2]);
                else if (o[0] === 'clear') sh.GetRange(o[1]).ClearContents();
                else if (o[0] === 'sel') sh.GetRange(o[1]).Select();
            }
        }, true);
    }
    function restoreOps(snap, ops) { for (var k in snap) { var v = snap[k]; ops.push(v === '' || v === null || v === undefined ? ['clear', k] : ['set', k, v]); } }
    function applyFill(kind) {
        var a = api(), J = JS(); if (!a || !J || !fill || fill.busy) return;
        var sh = J.GetActiveSheet(), S = fill.S, T = fill.T, D = fill.D, dir = fill.dir;
        if ((D.r2 - D.r1 + 1) * (D.c2 - D.c1 + 1) > 20000) throw new Error(isVi() ? 'vùng quá lớn' : 'range too large');
        // lan dau: hoan tac lenh keo cua ONLYOFFICE; lan sau: hoan tac lua chon truoc (da gop thanh 1 buoc)
        if (!fill.applied) fill.filledSnap = snapshot(sh, D);
        a.asc_Undo();
        var orig = snapshot(sh, D), ops = [];
        if (kind === 'noformat') restoreOps(fill.filledSnap, ops);
        else {
            tiles(S, T, dir).forEach(function (p) { ops.push(['copy', refStr(p[0]), refStr(p[1])]); });
            if (kind === 'format') restoreOps(orig, ops);
            if (kind === 'series') seriesOps(sh, S, D, dir, ops);
        }
        ops.push(['sel', refStr(T)]);
        fill.busy = true;
        var f = fill, t0 = Date.now();
        try { sh.GetRange(refStr(S)).Select(); } catch (e) {}   // lenh cuoi chon lai T -> dau hieu da chay xong
        runOps(a, ops);
        (function wait() {   // callCommand chay bat dong bo
            var done = false;
            try { var cur = parseRef(J.GetSelection().GetAddress()); done = cur && cur.r1 === T.r1 && cur.r2 === T.r2 && cur.c1 === T.c1 && cur.c2 === T.c2; } catch (e) {}
            if (done || Date.now() - t0 > 5000) { f.busy = false; return; }
            setTimeout(wait, 50);
        })();
        fill.applied = kind;
    }
    function seriesOps(sh, S, D, dir, ops) {
        var vert = dir === 'down' || dir === 'up';
        var lines = vert ? [S.c1, S.c2] : [S.r1, S.r2];
        for (var L = lines[0]; L <= lines[1]; L++) {
            var vals = [], i;
            if (vert) for (i = S.r1; i <= S.r2; i++) vals.push(sh.GetRange(colStr(L) + i).GetFormula());
            else for (i = S.c1; i <= S.c2; i++) vals.push(sh.GetRange(colStr(i) + L).GetFormula());
            if (vals.some(function (v) { return /^=/.test(v); })) continue;
            var nums = vals.every(isNum), step = 1;
            var txt = !nums && vals.length === 1 ? /^(.*?)(\d+)$/.exec(vals[0]) : null;
            if (!nums && !txt) continue;
            if (nums && vals.length > 1) { var n = vals.map(Number); step = (n[n.length - 1] - n[0]) / (n.length - 1); }
            var targets = [];
            if (dir === 'down') for (i = D.r1; i <= D.r2; i++) targets.push([colStr(L) + i, i - S.r2]);
            if (dir === 'up') for (i = D.r2; i >= D.r1; i--) targets.push([colStr(L) + i, i - S.r1]);
            if (dir === 'right') for (i = D.c1; i <= D.c2; i++) targets.push([colStr(i) + L, i - S.c2]);
            if (dir === 'left') for (i = D.c2; i >= D.c1; i--) targets.push([colStr(i) + L, i - S.c1]);
            targets.forEach(function (t) {
                var k = t[1], v;
                if (nums) { var base = k > 0 ? Number(vals[vals.length - 1]) : Number(vals[0]); v = Math.round((base + step * k) * 1e10) / 1e10; }
                else { var num = Math.max(0, parseInt(txt[2], 10) + k), s2 = String(num); while (s2.length < txt[2].length) s2 = '0' + s2; v = txt[1] + s2; }
                ops.push(['set', t[0], String(v)]);
            });
        }
    }
    function dirOf(S, T) {
        if (T.c1 === S.c1 && T.c2 === S.c2) { if (T.r1 === S.r1 && T.r2 > S.r2) return 'down'; if (T.r2 === S.r2 && T.r1 < S.r1) return 'up'; }
        if (T.r1 === S.r1 && T.r2 === S.r2) { if (T.c1 === S.c1 && T.c2 > S.c2) return 'right'; if (T.c2 === S.c2 && T.c1 < S.c1) return 'left'; }
        return null;
    }
    function newPart(S, T, dir) {
        if (dir === 'down') return { c1: S.c1, c2: S.c2, r1: S.r2 + 1, r2: T.r2 };
        if (dir === 'up') return { c1: S.c1, c2: S.c2, r1: T.r1, r2: S.r1 - 1 };
        if (dir === 'right') return { c1: S.c2 + 1, c2: T.c2, r1: S.r1, r2: S.r2 };
        return { c1: T.c1, c2: S.c1 - 1, r1: S.r1, r2: S.r2 };
    }
    function hookFill() {
        var down = null;
        function onDown(e) {
            if (e.target.closest && e.target.closest('#hl-fill-btn,#hl-fill-menu')) return;
            hideFill();
            down = null;
            if (e.button !== 0 || !e.target || e.target.tagName !== 'CANVAS' || !e.target.closest('#ws-canvas-outer')) return;
            var cur = '';
            try { cur = getComputedStyle(e.target).cursor || ''; } catch (er) {}
            if (!/crosshair/.test(cur)) return;           // con tro chu thap = o vuong keo dien
            try { var J = JS(); down = { S: parseRef(J.GetSelection().GetAddress()) }; } catch (er) { down = null; }
        }
        function onUp(e) {
            if (!down || e.button !== 0) return;
            var d0 = down; down = null;
            var x = e.clientX, y = e.clientY;
            setTimeout(function () {
                try {
                    var J = JS(), T = parseRef(J.GetSelection().GetAddress()), S = d0.S;
                    if (!S || !T) return;
                    var dir = dirOf(S, T); if (!dir) return;
                    fill = { S: S, T: T, dir: dir, D: newPart(S, T, dir), applied: null, filledSnap: null };
                    showFill(x, y);
                } catch (er) {}
            }, 120);
        }
        // ONLYOFFICE dung pointer events nen lang nghe ca pointer lan mouse
        var last = 0;
        document.addEventListener('pointerdown', function (e) { last = Date.now(); onDown(e); }, true);
        document.addEventListener('mousedown', function (e) { if (Date.now() - last > 300) onDown(e); }, true);
        document.addEventListener('pointerup', function (e) { last = Date.now(); onUp(e); }, true);
        document.addEventListener('mouseup', function (e) { if (Date.now() - last > 300) onUp(e); }, true);
        document.addEventListener('keydown', function (e) { if (fill && !/^(Shift|Control|Alt)$/.test(e.key)) hideFill(); }, true);
    }
    // --- 3. Nut "Kieu dau phan cach" -> dinh dang So 1.000 (sat le phai), khong dung kieu Ke toan ---
    var COMMA_FMT = '#,##0';
    function hookCommaButton() {
        if (window.__hlComma) return true;
        window.__hlComma = 1;
        // chan cu bam vao nut truoc khi ONLYOFFICE nhan (pha capture), roi tu dat dinh dang so
        document.addEventListener('click', function (e) {
            var el = e.target && e.target.closest && e.target.closest('#id-toolbar-btn-comma-style');
            if (!el) return;
            if (el.classList.contains('disabled') || el.disabled || (el.querySelector('button') && el.querySelector('button').disabled)) return;
            e.stopPropagation(); e.preventDefault();
            var a = api();
            if (a && a.asc_setCellFormat) a.asc_setCellFormat(COMMA_FMT);
            try { Common.NotificationCenter.trigger('edit:complete'); } catch (er) {}
        }, true);
        return true;
    }
    // --- 4. O moi nhap trong cot/hang da dinh dang: giu dinh dang cua cot (ONLYOFFICE tu dat ve Tong quat) ---
    function hookColFormat(a) {
        if (a.__hlColFmt) return; a.__hlColFmt = 1;
        var st = (window.Asc && Asc.c_oAscCellEditorState) || { editEnd: 0, editStart: 1 };
        a.asc_registerCallback('asc_onEditCell', function (state) {
            if (state !== st.editStart) return;
            try {
                var J = JS(); if (!J) return;
                var c = J.GetActiveSheet().GetActiveCell();
                if (!c || c.GetValue() !== '' || c.GetFormula && c.GetFormula().charAt(0) === '=') return;
                var nf = c.GetNumberFormat();
                if (!nf || nf === 'General' || nf === '@') return;
                c.SetNumberFormat(nf); // ghi dinh dang rieng cho o, de khi nhap so khong bi doi ve Tong quat
            } catch (e) {}
        });
    }
    function cellExtras() {
        var st = document.createElement('style'); st.textContent = fillCss(); document.head.appendChild(st);
        hookFill();
        var n = 0, t = setInterval(function () { var a = api(); if (a && a.asc_decreaseCellDigitNumbers) { hookDigits(a); hookColFormat(a); clearInterval(t); } else if (++n > 240) clearInterval(t); }, 500);
        var n2 = 0, t2 = setInterval(function () { if (hookCommaButton() || ++n2 > 240) clearInterval(t2); }, 500);
    }

    function start() {
        if (!window.$ || !document.body) { setTimeout(start, 300); return; }
        var st = document.createElement('style');
        st.textContent = css;
        document.head.appendChild(st);
        $(document).on('shown.bs.dropdown', function () { setTimeout(scan, 0); });
        document.addEventListener('contextmenu', function () { setTimeout(scan, 30); setTimeout(scan, 150); }, true);
        document.addEventListener('mousedown', function (e) {
            if (!e.target.closest || !e.target.closest('#hl-paste-sub')) hideSub();
        }, true);
        var tries = 0, t = setInterval(function () { if (hookApi() || ++tries > 120) clearInterval(t); }, 500);
        if (kind === 'cell') cellExtras();
    }
    start();
})();
