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
    }
    start();
})();
