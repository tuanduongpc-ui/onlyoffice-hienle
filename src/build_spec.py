# Tao spec.json: danh sach cac lan chen ma, dung regex de chay duoc tren nhieu phien ban
import importlib.util, json, os
HERE=os.path.dirname(os.path.abspath(__file__))
OUT=os.path.join(HERE,'..','package','spec.json')
spec = importlib.util.spec_from_file_location('p', os.path.join(HERE,'show_margins_patch_v10.py'))
p = importlib.util.module_from_spec(spec); spec.loader.exec_module(p)

MARK = '/*sse-show-margins:v5*/'  # doi khi nang cap; ban cu dung '/*sse-show-margins*/'
METHODS = p.CONTROLLER_METHODS + (
 "applyAutoCenter:function(force){var panel=this.printSettings;if(!panel||!panel.btnCenterH)return false;"
 "var props=this.getEditablePageProps();if(!props||typeof props.asc_setHorizontalCentered!=='function')return false;"
 "var h=!!panel.btnCenterH.pressed,v=!!panel.btnCenterV.pressed,ch=false;"
 "if((force||h)&&!!props.asc_getHorizontalCentered()!==h){props.asc_setHorizontalCentered(h);ch=true;}"
 "if((force||v)&&!!props.asc_getVerticalCentered()!==v){props.asc_setVerticalCentered(v);ch=true;}"
 "if(ch)this.updatePreview();return ch;},"
 "onCenterClick:function(key,btn){Common.localStorage.setBool(key,btn.pressed);this.applyAutoCenter(true);},")

METHODS = METHODS.replace("me._pmTimer=null;me.updateMarginsOverlay();", "me._pmTimer=null;if(!me.applyAutoCenter(false))me.updateMarginsOverlay();")
assert "applyAutoCenter(false)" in METHODS
VND_CODE = open(os.path.join(HERE,'VND_custom_function.js'), encoding='utf-8').read()
METHODS += ("installVndLibrary:function(){try{var KEY='cell-custom-functions-library',NAME='VND (HienLe)',CODE=" + json.dumps(VND_CODE, ensure_ascii=False) + ";"
 "var raw=window.localStorage.getItem(KEY),obj=null;try{obj=raw?JSON.parse(raw):null}catch(e){obj=null}"
 "if(!obj||!obj.macrosArray)obj={macrosArray:[]};var arr=obj.macrosArray,found=false;"
 "for(var i=0;i<arr.length;i++){if(arr[i]&&arr[i].name===NAME){if(found){arr.splice(i,1);i--;continue;}found=true;if(arr[i].value===CODE)continue;arr[i].value=CODE;}}"
 "if(!found)arr.push({name:NAME,value:CODE});window.localStorage.setItem(KEY,JSON.stringify(obj));}catch(e){}},"
 "installViewModeButtons:function(){var me=this,tries=0;(function t(){var $z=$('#status-zoom-box');"
 "if(!$z.length||!me.api){if(++tries<60)setTimeout(t,500);return;}if($('#hl-viewmode-box').length)return;"
 "if(typeof me.api.asc_SetSheetViewType!=='function')return;"
 "var vi=(Common.Locale&&Common.Locale.getCurrentLanguage&&Common.Locale.getCurrentLanguage()||'').indexOf('vi')===0;"
 "var E=Asc.c_oAscESheetViewType||{normal:0,pageBreakPreview:1};"
 "var ic={n:'<svg width=\"18\" height=\"18\" viewBox=\"0 0 18 18\"><rect x=\"2.5\" y=\"3.5\" width=\"13\" height=\"11\" fill=\"none\" stroke=\"currentColor\"/><path d=\"M2.5 7.5h13M2.5 11h13M7 3.5v11M11.5 3.5v11\" stroke=\"currentColor\" fill=\"none\"/></svg>',"
 "l:'<svg width=\"18\" height=\"18\" viewBox=\"0 0 18 18\"><rect x=\"3.5\" y=\"2.5\" width=\"11\" height=\"13\" fill=\"none\" stroke=\"currentColor\"/><path d=\"M5.5 5.5h7M5.5 8h7M5.5 10.5h7M5.5 13h4\" stroke=\"currentColor\" fill=\"none\"/></svg>',"
 "b:'<svg width=\"18\" height=\"18\" viewBox=\"0 0 18 18\"><rect x=\"2.5\" y=\"2.5\" width=\"13\" height=\"13\" fill=\"none\" stroke=\"currentColor\"/><path d=\"M9 2.5v13M2.5 9h13\" stroke=\"#2e75d6\" stroke-width=\"1.6\" stroke-dasharray=\"2 1.5\" fill=\"none\"/></svg>'};"
 "var T=vi?['Bình thường','Bố cục trang (xem trang in)','Xem trước ngắt trang']:['Normal','Page Layout (print preview)','Page Break Preview'];"
 "var $b=$('<div id=\"hl-viewmode-box\" style=\"display:inline-flex;align-items:center;margin:0 8px 0 4px\">"
 "<button type=\"button\" class=\"btn small btn-toolbar hl-vm\" data-vm=\"n\" title=\"'+T[0]+'\">'+ic.n+'</button>"
 "<button type=\"button\" class=\"btn small btn-toolbar hl-vm\" data-vm=\"l\" title=\"'+T[1]+'\">'+ic.l+'</button>"
 "<button type=\"button\" class=\"btn small btn-toolbar hl-vm\" data-vm=\"b\" title=\"'+T[2]+'\">'+ic.b+'</button></div>');"
 "var $sep=$z.children('.separator').first();if($sep.length)$sep.after($b);else $z.prepend($b);"
 "try{var sb=SSE.getController('Statusbar');sb&&sb.statusbar&&sb.statusbar.onTabInvisible&&0;}catch(e){}"
 "setTimeout(function(){try{$(window).trigger('resize');Common.NotificationCenter.trigger('layout:changed','status');}catch(e){}},0);"
 "$b.on('click','.hl-vm',function(){var k=$(this).attr('data-vm');"
 "if(k==='l'){SSE.getController('LeftMenu').leftMenu.showMenu('file:printpreview');return;}"
 "me.api.asc_SetSheetViewType(k==='b'?E.pageBreakPreview:E.normal);setTimeout(_.bind(me.updateViewModeButtons,me),50);});"
 "me.updateViewModeButtons();})();},"
 "updateViewModeButtons:function(){try{if(!this.api||typeof this.api.asc_GetSheetViewType!=='function')return;var E=Asc.c_oAscESheetViewType||{normal:0,pageBreakPreview:1};"
 "var v=this.api.asc_GetSheetViewType(this.api.asc_getActiveWorksheetIndex());"
 "$('#hl-viewmode-box .hl-vm[data-vm=n]').toggleClass('active',v===E.normal);"
 "$('#hl-viewmode-box .hl-vm[data-vm=b]').toggleClass('active',v===E.pageBreakPreview);}catch(e){}},"
 "refreshVndLibrary:function(){var me=this;setTimeout(function(){try{var v=window.localStorage.getItem('cell-custom-functions-library');"
 "if(v&&me.api&&typeof me.api.pluginMethod_SetCustomFunctions==='function')me.api.pluginMethod_SetCustomFunctions(v);}catch(e){}},300);},")
# Moi rule: role (controller|view), pattern (regex, phai khop dung 1 lan trong file),
# template (thay the toan bo doan khop; {{0}} = doan khop, {{1}}.. = nhom)
RULES = [
    # --- controller ---
    {"role": "controller", "id": "methods",
     "pattern": r"onHidePrintMenu\s*:\s*function\s*\(\s*\)\s*\{",
     "template": MARK + METHODS + "onHidePrintMenu:function(){this.removeMarginsOverlay();"},
    {"role": "controller", "id": "callback",
     "pattern": r"(this\.api\.asc_registerCallback\(\s*['\"]asc_onPrintPreviewPageChanged['\"]\s*,\s*_\.bind\(\s*this\.onApiChangePreviewPage\s*,\s*this\s*\)\s*\))(\s*[;,])",
     "template": "{{1}}{{2}}this.api.asc_registerCallback('asc_onPrintPreviewPageChanged',_.bind(this.scheduleMarginsOverlay,this)){{2}}this.installVndLibrary(){{2}}this.api.asc_registerCallback('asc_onDocumentContentReady',_.bind(this.refreshVndLibrary,this)){{2}}"
                 "this.api.asc_registerCallback('asc_onDocumentContentReady',_.bind(this.installViewModeButtons,this)){{2}}"
                 "this.api.asc_registerCallback('asc_updateSheetViewType',_.bind(this.updateViewModeButtons,this)){{2}}"
                 "this.api.asc_registerCallback('asc_onActiveSheetChanged',_.bind(this.updateViewModeButtons,this)){{2}}"},
    {"role": "controller", "id": "click",
     "pattern": r"(this\.printSettings\.btnZoomToPage\.updateHint\(\s*this\.txtZoomToPage\s*\))(\s*[;,])",
     "template": "{{1}}{{2}}this.printSettings.btnShowMargins&&this.printSettings.btnShowMargins.on('click',_.bind(function(b){"
                 "Common.localStorage.setBool('sse-print-show-margins',b.pressed);this.updateMarginsOverlay()},this)){{2}}"
                 "this.printSettings.btnCenterH&&this.printSettings.btnCenterH.on('click',_.bind(this.onCenterClick,this,'sse-print-center-h')){{2}}"
                 "this.printSettings.btnCenterV&&this.printSettings.btnCenterV.on('click',_.bind(this.onCenterClick,this,'sse-print-center-v')){{2}}"},
    {"role": "controller", "id": "strings",
     "pattern": r"txtZoomToPage\s*:",
     "template": "txtMarginLeft:'Left',txtMarginRight:'Right',txtMarginTop:'Top',txtMarginBottom:'Bottom',"
                 "txtMarginHeader:'Header',txtMarginFooter:'Footer',{{0}}"},
    # --- view ---
    {"role": "view", "id": "template",
     "pattern": r"(['\"])<div id=\"print-zoom-to-page\"></div>\1\s*,",
     "template": "{{1}}<div id=\"print-center-h\" class=\"print-center-btn\"></div>{{1}},{{1}}<div id=\"print-center-v\" class=\"print-center-btn\"></div>{{1}},{{1}}<div id=\"print-show-margins\"></div>{{1}},{{0}}"},
    {"role": "view", "id": "button",
     "pattern": r"this\.countOfPages\s*=\s*([\w$]+)\.findById\(",
     "template": "this.btnShowMargins=new Common.UI.Button({parentEl:{{1}}.findById('#print-show-margins'),cls:'btn-toolbar',"
                 "caption:this.txtShowMargins,dataHint:'2',dataHintDirection:'top',enableToggle:true,"
                 "pressed:Common.localStorage.getBool('sse-print-show-margins',true)}),"
                 "this.btnCenterH=new Common.UI.Button({parentEl:{{1}}.findById('#print-center-h'),cls:'btn-toolbar',"
                 "caption:this.txtCenterH,enableToggle:true,pressed:Common.localStorage.getBool('sse-print-center-h',true)}),"
                 "this.btnCenterV=new Common.UI.Button({parentEl:{{1}}.findById('#print-center-v'),cls:'btn-toolbar',"
                 "caption:this.txtCenterV,enableToggle:true,pressed:Common.localStorage.getBool('sse-print-center-v',false)}),{{0}}"},
    {"role": "view", "id": "vstrings",
     "pattern": r"txtEmptyTable\s*:",
     "template": "txtShowMargins:'Show margins',txtCenterH:'Center horizontally',txtCenterV:'Center vertically',{{0}}"},
]

SPEC = {
    "mark": MARK,
    "locale_version": "3",
    "legacy_marks": ["/*sse-show-margins*/", "/*sse-show-margins:v2*/", "/*sse-show-margins:v3*/", "/*sse-show-margins:v4*/"],
    "backup_files": ["app.js", "code.js", "app/controller/Print.js", "app/view/FileMenuPanels.js",
                     "resources/css/app.css", "locale/en.json", "locale/vi.json"],
    "candidates": {"controller": ["app/controller/Print.js", "app.js", "code.js"],
                   "view": ["app/view/FileMenuPanels.js", "code.js", "app.js"]},
    "rules": RULES,
    "css": p.CSS.replace('\n', '') + "#hl-viewmode-box .hl-vm{display:inline-flex;align-items:center;justify-content:center;width:26px;height:22px;padding:0;color:inherit}#hl-viewmode-box .hl-vm svg{display:block}#hl-viewmode-box .hl-vm.active{background-color:rgba(0,0,0,.12)}" + "#panel-print #print-navigation #print-center-h{margin-left:auto;margin-right:4px}#panel-print #print-navigation #print-center-v{margin-right:4px}#panel-print #print-navigation #print-show-margins{margin-left:0}",
    "strings": {l: ','.join(json.dumps(k, ensure_ascii=False) + ':' + json.dumps(v, ensure_ascii=False)
                            for k, v in d.items()) for l, d in p.STRINGS.items()},
}
json.dump(SPEC, open(OUT, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('rules', len(RULES))

# Ban dich: dang {khoa: gia tri}; ghi de neu khoa da co, them moi neu chua co
import sys; sys.path.insert(0, HERE)
from vi_strings import VI, EN
S = json.load(open(OUT, encoding='utf-8'))
vi = dict(p.STRINGS['vi']); vi.update(VI)
en = dict(p.STRINGS['en']); en.update(EN)
S['strings'] = {'vi': vi, 'en': en}
json.dump(S, open(OUT, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
# Cap san cho PowerShell: [khoa dang JSON, "khoa":"gia tri"]
S['strings_kv'] = {l: [[json.dumps(k, ensure_ascii=False), json.dumps(k, ensure_ascii=False) + ':' + json.dumps(v, ensure_ascii=False)]
                       for k, v in d.items()] for l, d in S['strings'].items()}
json.dump(S, open(OUT, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
