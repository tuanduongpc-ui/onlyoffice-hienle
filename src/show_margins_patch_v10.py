# -*- coding: utf-8 -*-
"""Them nut "Hien le" (Show margins) vao man hinh In cua ONLYOFFICE Spreadsheet (Desktop 10.0.x).
Cach dung: python show_margins_patch.py "<thu muc cai dat>\\editors\\web-apps\\apps\\spreadsheeteditor\\main"
"""
import os, sys, shutil, json, io

MARK = '/*sse-show-margins*/'

CONTROLLER_METHODS = r'''scheduleMarginsOverlay:function(){var me=this;if(me._pmTimer)clearTimeout(me._pmTimer);me._pmTimer=setTimeout(function(){me._pmTimer=null;me.updateMarginsOverlay();},0);},
removeMarginsOverlay:function(){this._pmDrag=null;$('#print-margins-overlay').remove();},
getEditablePageProps:function(){var panel=this.printSettings,sheet=panel.cmbSheet.getValue();if(sheet===undefined||sheet===null||!this._changedProps)return null;if(!this._changedProps[sheet]){this._changedProps[sheet]=this.getPageOptions(panel,sheet);}return this._changedProps[sheet];},
getPreviewPaperSize:function(props,canvas){var setup=props.asc_getPageSetup(),w=setup.asc_getWidth(),h=setup.asc_getHeight();if(!w||!h)return null;var landscapeCanvas=canvas.clientWidth>canvas.clientHeight;if((w>h)!==landscapeCanvas){var t=w;w=h;h=t;}return{w:w,h:h};},
updateMarginsOverlay:function(){if(this._pmDrag)return;var panel=this.printSettings;
if(!panel||!this._isPreviewVisible||!panel.btnShowMargins||!panel.btnShowMargins.pressed||panel.$previewBox.hasClass('hidden')){this.removeMarginsOverlay();return;}
var canvas=document.getElementById('print-preview-canvas'),props=this.getEditablePageProps();
if(!canvas||!props||!canvas.clientWidth||!canvas.clientHeight){this.removeMarginsOverlay();return;}
var paper=this.getPreviewPaperSize(props,canvas),m=props.asc_getPageMargins();if(!paper||!m){this.removeMarginsOverlay();return;}
var $preview=$('#print-preview'),$ov=$('#print-margins-overlay');
if(!$ov.length){$ov=$('<div id="print-margins-overlay"></div>');var keys=['left','right','top','bottom','header','footer'];
for(var i=0;i<keys.length;i++){var k=keys[i],cls=(k==='left'||k==='right')?'pm-v':'pm-h';if(k==='header'||k==='footer')cls+=' pm-hf';$ov.append('<div class="pm-line '+cls+'" data-key="'+k+'"><div class="pm-handle"></div></div>');}
$ov.append('<div class="pm-tip" style="display:none;"></div>');$preview.append($ov);
$ov.on('mousedown','.pm-line',_.bind(this.onMarginDragStart,this));
$ov.on('mouseenter','.pm-line',_.bind(function(e){if(!this._pmDrag)this.showMarginTip($(e.currentTarget).attr('data-key'));},this));
$ov.on('mouseleave','.pm-line',_.bind(function(){if(!this._pmDrag)$('#print-margins-overlay .pm-tip').hide();},this));}
$ov.css({left:canvas.offsetLeft+canvas.clientLeft,top:canvas.offsetTop+canvas.clientTop,width:canvas.clientWidth,height:canvas.clientHeight});
this._pmGeom={pxPerMmX:canvas.clientWidth/paper.w,pxPerMmY:canvas.clientHeight/paper.h,paper:paper,width:canvas.clientWidth,height:canvas.clientHeight};
var hf=typeof m.asc_getHeader==='function'&&typeof m.asc_setHeader==='function'&&typeof m.asc_getFooter==='function'&&typeof m.asc_setFooter==='function';$ov.find('.pm-hf').toggle(hf);this._pmHF=hf;this._pmValues={left:m.asc_getLeft()||0,right:m.asc_getRight()||0,top:m.asc_getTop()||0,bottom:m.asc_getBottom()||0,header:hf?(m.asc_getHeader()||0):0,footer:hf?(m.asc_getFooter()||0):0};
this.positionMarginLines();},
positionMarginLines:function(){var g=this._pmGeom,v=this._pmValues;if(!g||!v)return;var $ov=$('#print-margins-overlay');
$ov.find('[data-key=left]').css('left',Math.round(v.left*g.pxPerMmX));$ov.find('[data-key=right]').css('left',Math.round(g.width-v.right*g.pxPerMmX));
$ov.find('[data-key=top]').css('top',Math.round(v.top*g.pxPerMmY));$ov.find('[data-key=bottom]').css('top',Math.round(g.height-v.bottom*g.pxPerMmY));
$ov.find('[data-key=header]').css('top',Math.round(v.header*g.pxPerMmY));$ov.find('[data-key=footer]').css('top',Math.round(g.height-v.footer*g.pxPerMmY));},
showMarginTip:function(key){var g=this._pmGeom,v=this._pmValues;if(!g||!v)return;
var names={left:this.txtMarginLeft,right:this.txtMarginRight,top:this.txtMarginTop,bottom:this.txtMarginBottom,header:this.txtMarginHeader,footer:this.txtMarginFooter};
var metric=Common.Utils.Metric,val=parseFloat(metric.fnRecalcFromMM(v[key]).toFixed(2))+' '+metric.getCurrentMetricName();
var $tip=$('#print-margins-overlay .pm-tip').text(names[key]+': '+val).show(),x,y;
if(key==='left'||key==='right'){x=(key==='left'?v.left*g.pxPerMmX:g.width-v.right*g.pxPerMmX)+8;y=g.height/2;if(x+$tip.outerWidth()>g.width)x-=$tip.outerWidth()+16;}
else{var pos={top:v.top*g.pxPerMmY,header:v.header*g.pxPerMmY,bottom:g.height-v.bottom*g.pxPerMmY,footer:g.height-v.footer*g.pxPerMmY}[key];x=g.width/2-$tip.outerWidth()/2;y=pos+8;if(y+$tip.outerHeight()>g.height)y=pos-$tip.outerHeight()-8;}
$tip.css({left:Math.round(x),top:Math.round(y)});},
onMarginDragStart:function(e){if(e.which!==1||!this._pmGeom)return;e.preventDefault();e.stopPropagation();var key=$(e.currentTarget).attr('data-key');
this._pmDrag={key:key,startX:e.pageX,startY:e.pageY,startVal:this._pmValues[key],moved:false};$(e.currentTarget).addClass('active');this.showMarginTip(key);
this._pmMove=_.bind(this.onMarginDragMove,this);this._pmUp=_.bind(this.onMarginDragEnd,this);$(document).on('mousemove',this._pmMove).on('mouseup',this._pmUp);},
onMarginDragMove:function(e){var d=this._pmDrag,g=this._pmGeom,v=this._pmValues;if(!d||!g)return;var key=d.key,val;
switch(key){case'left':val=d.startVal+(e.pageX-d.startX)/g.pxPerMmX;break;case'right':val=d.startVal-(e.pageX-d.startX)/g.pxPerMmX;break;case'top':case'header':val=d.startVal+(e.pageY-d.startY)/g.pxPerMmY;break;default:val=d.startVal-(e.pageY-d.startY)/g.pxPerMmY;}
var maxVal;if(key==='left')maxVal=g.paper.w-v.right-10;else if(key==='right')maxVal=g.paper.w-v.left-10;else if(key==='top')maxVal=g.paper.h-v.bottom-10;else if(key==='bottom')maxVal=g.paper.h-v.top-10;else maxVal=g.paper.h/2-5;
val=Math.max(0,Math.min(maxVal,val));val=Math.round(val*10)/10;if(val!==v[key]){d.moved=true;v[key]=val;this.positionMarginLines();this.showMarginTip(key);}},
onMarginDragEnd:function(){$(document).off('mousemove',this._pmMove).off('mouseup',this._pmUp);var d=this._pmDrag;this._pmDrag=null;
$('#print-margins-overlay .pm-line').removeClass('active');$('#print-margins-overlay .pm-tip').hide();if(d&&d.moved){this.applyOverlayMargins();}},
applyOverlayMargins:function(){var panel=this.printSettings,props=this.getEditablePageProps(),v=this._pmValues;if(!props||!v)return;
var sheet=panel.cmbSheet.getValue(),m=props.asc_getPageMargins();if(!m){m=new Asc.asc_CPageMargins();props.asc_setPageMargins(m);}
m.asc_setLeft(v.left);m.asc_setRight(v.right);m.asc_setTop(v.top);m.asc_setBottom(v.bottom);if(this._pmHF){m.asc_setHeader(v.header);m.asc_setFooter(v.footer);}
this._margins[sheet]=m;Common.localStorage.setItem("sse-pgmargins-top",v.top);Common.localStorage.setItem("sse-pgmargins-left",v.left);
Common.localStorage.setItem("sse-pgmargins-bottom",v.bottom);Common.localStorage.setItem("sse-pgmargins-right",v.right);
Common.NotificationCenter.trigger('margins:update',m,panel);this.setMargins(panel,m);this.updatePreview();},
'''.replace('\n', '')

CSS = MARK + '''
#panel-print #print-navigation #print-show-margins{margin-left:auto;margin-right:6px}
#panel-print #print-navigation #print-zoom-to-page{margin-left:0}
#panel-print #print-preview{position:relative}
#print-margins-overlay{position:absolute;pointer-events:none;z-index:2}
#print-margins-overlay .pm-line{position:absolute;pointer-events:auto}
#print-margins-overlay .pm-line:after{content:'';position:absolute;border:0 dashed #4a4a4a}
#print-margins-overlay .pm-line.pm-v{top:0;bottom:0;width:9px;margin-left:-4px;cursor:col-resize}
#print-margins-overlay .pm-line.pm-v:after{left:4px;top:0;bottom:0;border-left-width:1px}
#print-margins-overlay .pm-line.pm-h{left:0;right:0;height:9px;margin-top:-4px;cursor:row-resize}
#print-margins-overlay .pm-line.pm-h:after{top:4px;left:0;right:0;border-top-width:1px}
#print-margins-overlay .pm-line.pm-hf:after{border-color:#9a9a9a}
#print-margins-overlay .pm-line:hover:after,#print-margins-overlay .pm-line.active:after{border-color:#1e6fd9;border-style:solid}
#print-margins-overlay .pm-handle{position:absolute;width:7px;height:7px;background:#3a3a3a}
#print-margins-overlay .pm-v .pm-handle{left:1px;top:-9px}
#print-margins-overlay .pm-h .pm-handle{top:1px;right:-9px}
#print-margins-overlay .pm-hf .pm-handle{background:#8a8a8a}
#print-margins-overlay .pm-tip{position:absolute;padding:2px 6px;font-size:11px;white-space:nowrap;color:#fff;background:rgba(0,0,0,.75);border-radius:2px;pointer-events:none}
'''

STRINGS = {
    'en': {"SSE.Views.PrintWithPreview.txtShowMargins": "Show margins", "SSE.Controllers.Print.txtMarginLeft": "Left",
           "SSE.Controllers.Print.txtMarginRight": "Right", "SSE.Controllers.Print.txtMarginTop": "Top",
           "SSE.Controllers.Print.txtMarginBottom": "Bottom", "SSE.Controllers.Print.txtMarginHeader": "Header",
           "SSE.Controllers.Print.txtMarginFooter": "Footer"},
    'vi': {"SSE.Views.PrintWithPreview.txtShowMargins": "Hiện lề", "SSE.Controllers.Print.txtMarginLeft": "Lề trái",
           "SSE.Controllers.Print.txtMarginRight": "Lề phải", "SSE.Controllers.Print.txtMarginTop": "Lề trên",
           "SSE.Controllers.Print.txtMarginBottom": "Lề dưới", "SSE.Controllers.Print.txtMarginHeader": "Đầu trang",
           "SSE.Controllers.Print.txtMarginFooter": "Chân trang"},
}

# (file, old, new) - moi chuoi 'old' phai xuat hien dung 1 lan
VIEW_EDITS = lambda f: [
    (f, '\'<div id="print-zoom-to-page"></div>\',',
     '\'<div id="print-show-margins"></div>\', \'<div id="print-zoom-to-page"></div>\','),
    (f, "this.countOfPages = $markup.findById('#print-count-page');",
     "this.btnShowMargins = new Common.UI.Button({parentEl: $markup.findById('#print-show-margins'), cls: 'btn-toolbar', "
     "caption: this.txtShowMargins, dataHint: '2', dataHintDirection: 'top', enableToggle: true, "
     "pressed: Common.localStorage.getBool('sse-print-show-margins', true)}); "
     "this.countOfPages = $markup.findById('#print-count-page');"),
    (f, "txtEmptyTable: 'There is nothing to print because the table is empty',",
     "txtEmptyTable: 'There is nothing to print because the table is empty', txtShowMargins: 'Show margins',"),
]
EDITS = [
    ('app/controller/Print.js', 'onHidePrintMenu: function () {',
     MARK + CONTROLLER_METHODS + 'onHidePrintMenu: function () { this.removeMarginsOverlay();'),
    ('app/controller/Print.js', "this.api.asc_registerCallback('asc_onPrintPreviewPageChanged', _.bind(this.onApiChangePreviewPage, this));",
     "this.api.asc_registerCallback('asc_onPrintPreviewPageChanged', _.bind(this.onApiChangePreviewPage, this)); "
     "this.api.asc_registerCallback('asc_onPrintPreviewPageChanged', _.bind(this.scheduleMarginsOverlay, this));"),
    ('app/controller/Print.js', 'this.printSettings.btnZoomToPage.updateHint(this.txtZoomToPage);',
     'this.printSettings.btnZoomToPage.updateHint(this.txtZoomToPage); '
     'this.printSettings.btnShowMargins && this.printSettings.btnShowMargins.on("click", _.bind(function(b){'
     'Common.localStorage.setBool("sse-print-show-margins", b.pressed); this.updateMarginsOverlay();}, this));'),
    ('app/controller/Print.js', "txtZoomToPage: 'Zoom to page',",
     "txtZoomToPage: 'Zoom to page', txtMarginLeft: 'Left', txtMarginRight: 'Right', txtMarginTop: 'Top', "
     "txtMarginBottom: 'Bottom', txtMarginHeader: 'Header', txtMarginFooter: 'Footer',"),
] + VIEW_EDITS('code.js') + VIEW_EDITS('app/view/FileMenuPanels.js')


def main(main_dir):
    if not os.path.isfile(os.path.join(main_dir, 'app', 'controller', 'Print.js')):
        sys.exit('Khong tim thay app\\controller\\Print.js trong: ' + main_dir + ' (can ban ONLYOFFICE 10.x)')
    with io.open(os.path.join(main_dir, 'app/controller/Print.js'), encoding='utf-8') as f:
        if MARK in f.read():
            sys.exit('Da cai roi (da co ban va). Khong lam gi them.')

    contents = {}
    for fname, old, new in EDITS:
        if fname not in contents:
            with io.open(os.path.join(main_dir, fname), encoding='utf-8') as f:
                contents[fname] = f.read()
        n = contents[fname].count(old)
        if n != 1:
            sys.exit('Phien ban khong khop (%s: tim thay %d lan "%s..."). Chua sua gi.' % (fname, n, old[:50]))
        contents[fname] = contents[fname].replace(old, new)

    for fname in list(contents) + ['resources/css/app.css', 'locale/en.json', 'locale/vi.json']:
        src = os.path.join(main_dir, fname)
        if os.path.isfile(src) and not os.path.isfile(src + '.orig'):
            shutil.copy2(src, src + '.orig')

    for fname, text in contents.items():
        with io.open(os.path.join(main_dir, fname), 'w', encoding='utf-8', newline='') as f:
            f.write(text)
    with io.open(os.path.join(main_dir, 'resources/css/app.css'), 'a', encoding='utf-8', newline='') as f:
        f.write(CSS.replace('\n', ''))
    for lang, strings in STRINGS.items():
        p = os.path.join(main_dir, 'locale', lang + '.json')
        if not os.path.isfile(p):
            continue
        with io.open(p, encoding='utf-8-sig') as f:
            data = json.load(f)
        data.update(strings)
        with io.open(p, 'w', encoding='utf-8', newline='') as f:
            json.dump(data, f, ensure_ascii=False, separators=(',', ':'))
    print('Xong. Khoi dong lai ONLYOFFICE de dung nut "Hien le" trong man hinh In.')


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else '.')
