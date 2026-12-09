using Toybox.Test;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Math;
using Toybox.WatchUi;

// Independent requirement oracle; do not read Catalog.HEADERS_WITH_UNITS here.
(:testSupport)
function expectedUnitHeader(index,unit,hideUnits) {
    if(hideUnits || unit.length()==0) { return Catalog.LABELS[index]; }
    var headers=["speed | {unit}","avg | {unit}","cad | rpm","avg cad | rpm","hr | {unit}","avg hr | bpm",null,
        "watts","3s watts","avg watts",null,"distance | {unit}","elevation | {unit}","ascent | {unit}",
        "descent | {unit}","slope | %",null,null,null,"kcal","temp | {unit}","battery | {unit}",
        "heading | {unit}","next | {unit}",null,"3s hr | {unit}","lap dist | {unit}",null,"lap | {unit}",
        "lap hr | bpm","lap watts","lap cad | rpm"];
    var text=headers[index];
    if(text==null || text.length()==0) { return Catalog.LABELS[index]+" | "+unit; }
    var marker=text.find("{unit}");
    return marker==null?text:text.substring(0,marker)+unit+text.substring(marker+6,text.length());
}

(:testSupport)
function profileDrawWidth() {
    if("edge550".equals(DeviceProfile.ID) || "edge850".equals(DeviceProfile.ID)) { return 420; }
    if("edge1050".equals(DeviceProfile.ID) || "edge1060".equals(DeviceProfile.ID)) { return 480; }
    return "edge1030".equals(DeviceProfile.ID) || "edge1040".equals(DeviceProfile.ID)?282:246;
}
(:testSupport)
function profileDrawHeight() {
    if("edge550".equals(DeviceProfile.ID) || "edge850".equals(DeviceProfile.ID)) { return 600; }
    if("edge1050".equals(DeviceProfile.ID) || "edge1060".equals(DeviceProfile.ID)) { return 800; }
    return "edge1030".equals(DeviceProfile.ID) || "edge1040".equals(DeviceProfile.ID)?470:322;
}

(:testSupport)
class PresentationDevice {
    var distanceUnits;
    var elevationUnits;
    var temperatureUnits;
    var is24Hour;
    var isNightModeEnabled;
    function initialize(statute,clock24,night) {
        distanceUnits=statute?System.UNIT_STATUTE:System.UNIT_METRIC;
        elevationUnits=distanceUnits; temperatureUnits=distanceUnits;
        is24Hour=clock24; isNightModeEnabled=night;
    }
}
(:testSupport)
class PresentationClock {
    var hour=13;
    var min=5;
}


// Record actual production drawing calls, with deterministic measurements and
// real loaded font heights. No bitmap allocation or duplicated renderer logic.
(:testSupport)
class PresentationDrawDc {
    var records=[];
    var lines=[];
    var clearBackground;var rectangleCalls=0;
    var _color;
    var _background;
    var _record;
    var _width;
    var _height;
    var _measurement;
    var _bitmap;
    var paintEffects=[];var wholeEffects=[];
    var _drawCount=0;
    var _cellIndex=-1;
    var _clip=null;
    function initialize(width,height) {
        _width=width; _height=height;
        if(Graphics has :createBufferedBitmap) {
            _bitmap=Graphics.createBufferedBitmap({:width=>1,:height=>1});
            _measurement=_bitmap.get().getDc();
            return;
        }
        _bitmap=new Graphics.BufferedBitmap({:width=>1,:height=>1});
        _measurement=_bitmap.getDc();
    }
    function getWidth() { return _width; }
    function getHeight() { return _height; }
    function getTextWidthInPixels(text,font) {
        return _measurement.getTextWidthInPixels(text,font);
    }
    function setColor(color,background) { _color=color; _background=background; }
    function clear() { clearBackground=_background; }
    function setClip(x,y,w,h) {
        if(_record==null) {
            _cellIndex+=1; _drawCount=0;
            _record={Cell.X=>x,Cell.Y=>y,Cell.W=>w,Cell.H=>h,:background=>clearBackground,:texts=>[],:halos=>[],:rectangles=>[[x,y,w,h]],:fills=>[clearBackground],:polygons=>[]};records.add(_record);
        }
        _clip=[x,y,w,h];
    }
    function clearClip() { _record=null;_clip=null; }
    function fillRectangle(x,y,w,h) {
        rectangleCalls+=1;
        // Record the logical base supplied by clear(), whether or not it needs a fill.
        if(x==_record[Cell.X] && y==_record[Cell.Y] && w==_record[Cell.W] && h==_record[Cell.H]) {
            _record[:background]=_color;_record[:fills][0]=_color;
        } else { _record[:rectangles].add([x,y,w,h]);_record[:fills].add(_color); }
    }
    function fillPolygon(points) { _record[:polygons].add({:color=>_color,:points=>points}); }
    function drawLine(x1,y1,x2,y2) { lines.add(_color); }
    function drawText(x,y,font,text,flags) {
        if(_record!=null) {
            Test.assertEqual(Graphics.COLOR_TRANSPARENT,_background);
            var effect=_cellIndex<paintEffects.size() && paintEffects[_cellIndex];
            var grade=_record[:polygons].size()>0;
            var whole=(_cellIndex<wholeEffects.size() && wholeEffects[_cellIndex]) || (effect && !grade && _record[:rectangles].size()==1);
            var draws=haloDraws();
            var count=effect && (grade || whole || _drawCount<draws)?draws:1;
            var logical=grade || whole?_drawCount/count:(effect?(_drawCount<draws?0:_drawCount-draws+1):_drawCount);
            var height=Graphics.getFontHeight(font);
            var metrics=logical==1?FontMetrics.numeric(height):FontMetrics.label(height);
            var ink=FontMetrics.bounds(text,metrics);
            var drawing={:inkTop=>y+ink[0],:inkBottom=>y+ink[1],Cell.X=>x,Cell.Y=>y,:width=>getTextWidthInPixels(text,font),:height=>height,:drawnText=>text,:color=>_color,:group=>logical,:flags=>flags,:clip=>_clip};
            if(_drawCount%count==count-1) { _record[:texts].add(drawing); }
            else { _record[:halos].add(drawing); }
            _drawCount+=1;
        }
    }
}

// Smaller helpers retain the same matrix and assertions on constrained VM stacks.
(:testSupport)
function assertGridDrawingEqual(expected,actual) {
    if(expected instanceof Toybox.Lang.Array) {
        Test.assertEqual(expected.size(),actual.size());
        for(var i=0;i<expected.size();i+=1) { assertGridDrawingEqual(expected[i],actual[i]); }
    } else if(expected instanceof Toybox.Lang.Dictionary) {
        Test.assertEqual(expected.size(),actual.size());var keys=expected.keys();
        for(var k=0;k<keys.size();k+=1) { Test.assert(actual.hasKey(keys[k]));assertGridDrawingEqual(expected[keys[k]],actual[keys[k]]); }
    } else { Test.assertEqual(expected,actual); }
}

(:testSupport)
class GridTypeDrawDc extends PresentationDrawDc {
    var segments=[];
    function initialize(width,height) { PresentationDrawDc.initialize(width,height); }
    function drawLine(x1,y1,x2,y2) {
        PresentationDrawDc.drawLine(x1,y1,x2,y2);segments.add([x1,y1,x2,y2,_color]);
    }
}

(:testSupport)
class GridTypeScenario {
    var props;var settings;var snapshot;var renderer;var baseline;var dc;
    var layouts;var loads;var fits;var geometry;
    function initialize(index) {
        props={"a_align"=>index%2,"a_big"=>(index/2)%3,
            "a_theme"=>(index/6)%2==1?2:1,"a_inv"=>(index/12)%2==1,
            "a1"=>"grade","a1_bg"=>1,
            "a2"=>"current_heart_rate","a2_bg"=>1};
        settings=new DisplaySettings();settings.apply(props);
        snapshot=new SnapshotEngine().prepareWithPreferences({"grade"=>3.4,"current_heart_rate"=>160,
            "current_speed"=>10,"distance"=>12345,"activity_timer"=>65000,"elevation"=>123},
            settings,true,new PresentationDevice(false,true,(index/6)%2==1),new PresentationClock());
        renderer=new FieldRenderer();renderer.prepare(snapshot);
    }
    function drawing() {
        dc=new GridTypeDrawDc(profileDrawWidth(),profileDrawHeight());
        for(var i=0;i<snapshot[:values].size();i+=1) {
            dc.paintEffects.add(snapshot[:values][i][ValueRecord.BAND]!=null || snapshot[:values][i][ValueRecord.ANGLE]!=null);
        }
        renderer.draw(dc,snapshot,settings);
    }
    function checkSegments(type) {
        var expected=0;
        for(var i=0;i<renderer._cells.size();i+=1) {
            var c=renderer._cells[i];if(c[Cell.ENLARGED] || type==0) { continue; }
            if(type==1 || c[Cell.Y]+c[Cell.H]<profileDrawHeight()) { expected+=16; }
            if(type==2 && c[Cell.X]>0) { expected+=16; }
        }
        Test.assertEqual(expected,dc.segments.size());
        for(var n=0;n<dc.segments.size();n+=1) {
            var line=dc.segments[n];var horizontal=line[1]==line[3];
            Test.assert(horizontal || type==2);Test.assert(line[0]>=0 && line[2]<profileDrawWidth());
            Test.assert(line[1]>=0 && line[3]<profileDrawHeight());
            var q;
            if(type==1) { q=6*(n%16+1); }
            else {
                if(horizontal) { Test.assert(line[1]<profileDrawHeight()-1); }
                else { Test.assertEqual(profileDrawWidth()/2,line[0]); }
                var p=horizontal?(line[0]+line[2])/2.0:(line[1]+line[3])/2.0;
                var bound=horizontal?profileDrawWidth():profileDrawHeight();
                q=Math.floor(96*(1.0-(p-bound/2.0).abs()/(bound/2.0))).toNumber();
            }
            Test.assertEqual(("night".equals(settings.theme)?q:255-q)*0x010101,line[4]);
        }
    }
    function run() {
        dc=new GridTypeDrawDc(profileDrawWidth(),profileDrawHeight());renderer.layout(dc,settings);
        Test.assertEqual(Grid.capacity(DeviceProfile.DESIGN_ROWS,settings.enlarged),renderer._cells.size());
        drawing();baseline=dc.records;
        layouts=renderer.layoutCount;loads=renderer.fontLoads;fits=renderer.fitCount;geometry=renderer.geometryBuilds;
        var types=[1,0,2,0,1,2];
        for(var pass=0;pass<types.size();pass+=1) {
            props["a_grid"]=types[pass];settings.apply(props);renderer.configure(settings);renderer.prepare(snapshot);drawing();
            checkSegments(types[pass]);assertGridDrawingEqual(baseline,dc.records);
            Test.assertEqual(layouts,renderer.layoutCount);Test.assertEqual(loads,renderer.fontLoads);
            Test.assertEqual(fits,renderer.fitCount);Test.assertEqual(geometry,renderer.geometryBuilds);
        }
    }
}

(:testSupport)
function verifyPresentationDraw(mode,baseNight,inverse,big,align,requireComplete) {
    var engine=new SnapshotEngine(); var clock=new PresentationClock();
    var settings=new DisplaySettings();
    settings.apply({"a1"=>"current_speed","a2"=>"current_speed",
        "a3"=>"temperature","a4"=>"heading","a5"=>"activity_timer",
        "a6"=>"time_of_day","a7"=>"current_cadence", "a8"=>"battery",
        "use_units_as_labels"=>mode%2==1,"a_hideu"=>mode/2==1,
        "a_theme"=>baseNight==1?2:1,"a_inv"=>inverse==1,
        "a_big"=>big,"a_align"=>align});
    var snapshot=engine.prepareWithPreferences({"current_speed"=>0,"average_speed"=>0,"temperature"=>10,
        "heading"=>0,"activity_timer"=>36000000,"battery"=>0},settings,true,new PresentationDevice(false,false,baseNight==1),clock);
    var dc=new PresentationDrawDc(profileDrawWidth(),profileDrawHeight());
    for(var n=0;n<snapshot[:values].size();n+=1) { dc.paintEffects.add(snapshot[:values][n][ValueRecord.BAND]!=null || snapshot[:values][n][ValueRecord.ANGLE]!=null); }
    var renderer=new FieldRenderer();renderer.prepare(snapshot);renderer.layout(dc,settings);renderer.prepare(snapshot);renderer.draw(dc,snapshot,settings);
    // Complete headers at fixed sizes can require compact fallback when units are shown.
    if(renderer._cells.size()==0) {
        Test.assert(!requireComplete);
        Test.assert(!settings.hideValueUnits);
        Test.assertEqual(0,dc.records.size());
        var message="";
        for(var line=0;line<renderer._compactLines.size();line+=1) {message+=(line>0?" ":"")+renderer._compactLines[line];}
        Test.assertEqual("full grid needs larger area",message);
        Test.assertEqual(baseNight==1?Graphics.COLOR_BLACK:Graphics.COLOR_WHITE,dc.clearBackground);
        return;
    }
    var rows=renderer._cells.size()==Grid.capacity(DeviceProfile.DESIGN_ROWS,big)?DeviceProfile.DESIGN_ROWS:4;
    var cells=Grid.plan(dc.getWidth(),dc.getHeight(),rows,big);
    if(requireComplete) {
        Test.assertEqual(Grid.capacity(DeviceProfile.DESIGN_ROWS,big),renderer._runs.size());
        for(var field=0;field<renderer._runs.size();field+=1) {
            Test.assertEqual(renderer.displayText(snapshot[:values][field]),renderer._runs[field].text);
            Test.assert(!PresentationPolicy.OVERFLOW.equals(renderer._runs[field].text));
        }
    }
    verifyDrawRecords(dc,renderer,snapshot,cells,baseNight,inverse,align);
}

(:testSupport)
function verifyDrawRecords(dc,renderer,snapshot,cells,baseNight,inverse,align) {
    Test.assertEqual(cells.size(),dc.records.size());
    Test.assertEqual(baseNight==1?Graphics.COLOR_BLACK:Graphics.COLOR_WHITE,dc.clearBackground);
    for(var i=0;i<dc.records.size();i+=1) {
        var record=dc.records[i];var value=snapshot[:values][i];
        var night=(baseNight==1)!=(cells[i][Cell.ENLARGED] && inverse==1);
        var radius=value[ValueRecord.BAND]!=null || value[ValueRecord.ANGLE]!=null?1:0;
        var whole=value[ValueRecord.BAND]!=null && value[ValueRecord.ANGLE]==null && renderer.coverage(value)==2;
        var labelEffect=value[ValueRecord.BAND]!=null && value[ValueRecord.ANGLE]==null && !whole;
        var expectedBackground=whole?renderer.color(value[ValueRecord.BAND]):(night?Graphics.COLOR_BLACK:Graphics.COLOR_WHITE);
        var ordinaryForeground=night?Graphics.COLOR_WHITE:Graphics.COLOR_BLACK;
        Test.assertEqual(expectedBackground,record[:background]);
        Test.assertEqual(labelEffect?2:1,record[:rectangles].size()); // Cell plus optional label band; no text panels.
        Test.assertEqual(record[Cell.X],record[:rectangles][0][0]);
        Test.assertEqual(record[Cell.Y],record[:rectangles][0][1]);
        Test.assertEqual(record[Cell.W],record[:rectangles][0][2]);
        Test.assertEqual(record[Cell.H],record[:rectangles][0][3]);
        if(labelEffect) {
            var band=record[:rectangles][1];
            Test.assertEqual(record[Cell.X],band[0]);Test.assertEqual(record[Cell.Y],band[1]);
            Test.assertEqual(record[Cell.W],band[2]);
            Test.assertEqual(DeviceProfile.LABEL_SIZE==21?30:46,band[3]);
            Test.assertEqual(renderer.color(value[ValueRecord.BAND]),record[:fills][1]);
        }
        if(value[ValueRecord.ANGLE]!=null) {
            Test.assertEqual(1,record[:polygons].size());
            Test.assertEqual(renderer.color(value[ValueRecord.BAND]),record[:polygons][0][:color]);
        } else { Test.assertEqual(0,record[:polygons].size()); }
        var texts=record[:texts];
        Test.assertEqual(renderer._runs[i].unit.length()>0?3:2,texts.size());
        Test.assertEqual(value[ValueRecord.LABEL],texts[0][:drawnText]);
        Test.assertEqual(record[Cell.Y]+3,texts[0][Cell.Y]);
        Test.assertEqual(renderer._runs[i].text,texts[1][:drawnText]);
        var headerBackground=labelEffect || whole?renderer.color(value[ValueRecord.BAND]):expectedBackground;
        Test.assert(texts[0][:color]!=headerBackground);
        var headerDark=labelEffect || whole?("yellow".equals(value[ValueRecord.BAND]) || "cyan".equals(value[ValueRecord.BAND]) ||
            "white".equals(value[ValueRecord.BAND]) || "green".equals(value[ValueRecord.BAND]) || "light_gray".equals(value[ValueRecord.BAND]) || "magenta".equals(value[ValueRecord.BAND])):!night;
        Test.assertEqual(headerDark?Graphics.COLOR_BLACK:Graphics.COLOR_WHITE,texts[0][:color]);
        var expectedValue=whole?(headerDark?Graphics.COLOR_BLACK:Graphics.COLOR_WHITE):ordinaryForeground;
        Test.assertEqual(expectedValue,texts[1][:color]);
        if(texts.size()==3) { Test.assertEqual(expectedValue,texts[2][:color]); }
        Test.assertEqual(record[Cell.H],texts[1][:clip][3]);
        if(labelEffect) {
            Test.assertEqual(record[:rectangles][1][3],texts[0][:clip][3]);
            Test.assert(record[:rectangles][1][3]>=texts[0][:inkBottom]-record[Cell.Y]+radius);
            Test.assert(texts[0][:inkTop]-radius>=record[Cell.Y]);
            Test.assert(texts[0][:inkBottom]+radius<=record[Cell.Y]+record[:rectangles][1][3]);
            Test.assert(texts[1][:inkTop]>=record[Cell.Y]+record[:rectangles][1][3]);
            if(texts.size()==3) { Test.assert(texts[2][:inkTop]>=record[Cell.Y]+record[:rectangles][1][3]); }
        }
        verifyGlyphHalo(record,radius,value[ValueRecord.ANGLE]!=null || whole);
        var inset=DeviceProfile.LABEL_SIZE==21?30:46;
        Test.assertEqual(inset,renderer._headerHeight);
        var center=record[Cell.Y]+inset+(record[Cell.H]-inset)/2.0;
        Test.assert(((texts[1][:inkTop]+texts[1][:inkBottom])/2.0-center).abs()<=1);
        Test.assert(texts[1][:inkTop]-radius>=texts[0][:inkBottom]+radius+2);
        Test.assert(texts[1][:inkTop]-radius>=record[Cell.Y]+inset);
        Test.assert(texts[1][:inkBottom]+radius<=record[Cell.Y]+record[Cell.H]);
        var total=texts[1][:width];
        if(texts.size()==3) {
            Test.assertEqual(renderer._runs[i].unit,texts[2][:drawnText]);
            Test.assertEqual(texts[1][Cell.X]+texts[1][:width]+2,texts[2][Cell.X]);
            Test.assertEqual(texts[1][:inkTop],texts[2][:inkTop]);
            total+=texts[2][:width]+2;
        }
        var expectedX=align==1?record[Cell.X]+record[Cell.W]-4-radius-total:record[Cell.X]+(record[Cell.W]-total)/2;
        if(expectedX!=texts[1][Cell.X]) {
            System.println("DRAW_ALIGN field="+i+" header="+value[ValueRecord.LABEL]+" band="+value[ValueRecord.BAND]+" align="+align+
                " expected="+expectedX+" actual="+texts[1][Cell.X]+" margin="+renderer._runs[i].margin);
        }
        Test.assertEqual(expectedX,texts[1][Cell.X]);
        Test.assert(texts[1][Cell.X]-radius>=record[Cell.X]+4 && texts[1][Cell.X]+total+radius<=record[Cell.X]+record[Cell.W]-4);
    }
}

// DVS-6: API 4+ profiles draw one outline-font halo; API 3 profiles draw eight shifted copies.
(:testSupport)
function haloDraws() { return FontSelection.info(DeviceProfile.LABEL_SIZE,true).size()>2?2:9; }

(:testSupport)
function verifyGlyphHalo(record,radius,grade) {
    var groups=grade?record[:texts].size():1;
    Test.assertEqual(radius==1?groups*(haloDraws()-1):0,record[:halos].size());
    for(var group=0;group<groups && radius==1;group+=1) {
        var main=record[:texts][group]; var offsets=[];
        for(var i=0;i<record[:halos].size();i+=1) {
            var halo=record[:halos][i]; if(halo[:group]!=group) { continue; }
            Test.assertEqual(main[:drawnText],halo[:drawnText]); Test.assertEqual(main[:height],halo[:height]);
            Test.assertEqual(main[:flags],halo[:flags]);
            Test.assertEqual(main[:clip][3],halo[:clip][3]);
            Test.assertEqual(main[:color]==Graphics.COLOR_BLACK?Graphics.COLOR_WHITE:Graphics.COLOR_BLACK,halo[:color]);
            var dx=halo[Cell.X]-main[Cell.X];var dy=halo[Cell.Y]-main[Cell.Y];
            if(haloDraws()==2) { Test.assert(dx==0 && dy==0);offsets.add(0);continue; }
            Test.assert(dx.abs()<=1 && dy.abs()<=1 && (dx!=0 || dy!=0));
            var key=(dx+1)*3+dy+1;
            for(var j=0;j<offsets.size();j+=1) { Test.assert(offsets[j]!=key); }
            offsets.add(key);
        }
        Test.assertEqual(haloDraws()-1,offsets.size());
    }
}

// Synthetic effect snapshots verify rendering, not personal-zone/sensor qualification.
(:testSupport)
class ColoredFieldScenario {
    var settings;var properties;var raw;var engine;var device;var clock;var snapshot;var dc;var renderer;var cells;
    var night;var align;var big;var inverse;
    function initialize(caseIndex) {
        var hideUnits=caseIndex%2;caseIndex/=2;
        inverse=caseIndex%2;caseIndex/=2;
        big=caseIndex%3;caseIndex/=3;
        align=caseIndex%2;caseIndex/=2;
        night=caseIndex%2;caseIndex/=2;
        var field=caseIndex;
        var ids=["grade","current_power","power_3s","average_power","current_heart_rate","heart_rate_3s","average_heart_rate","temperature"];
        var id=ids[field];
        settings=new DisplaySettings();
        properties={"a1"=>id,"a2"=>id,"a1_bg"=>"grade".equals(id)?2:1,"a2_bg"=>0,
            "a_big"=>big,"a_align"=>align,"a_theme"=>night==1?2:1,
            "a_inv"=>inverse==1,"a_hideu"=>hideUnits==1};
        settings.apply(properties);
        raw={};raw[id]=10;
        engine=new SnapshotEngine();device=new PresentationDevice(false,true,night==1);clock=new PresentationClock();
        snapshot=engine.prepareWithPreferences(raw,settings,true,device,clock);
        var colors=["green","yellow","cyan","white","blue","orange","red","dark_red","black","magenta","dark_magenta","dark_green"];
        if(field>0) { fixtureBand(snapshot,0,colors[(field+night+align+inverse+hideUnits)%colors.size()]); }
    }
    function run() {
        Test.assert(snapshot[:values][0][ValueRecord.BAND]!=null);
        Test.assert(snapshot[:values][1][ValueRecord.BAND]==null && snapshot[:values][1][ValueRecord.ANGLE]==null);
        dc=new PresentationDrawDc(profileDrawWidth()*2,profileDrawHeight());
        for(var n=0;n<snapshot[:values].size();n+=1) { dc.paintEffects.add(snapshot[:values][n][ValueRecord.BAND]!=null || snapshot[:values][n][ValueRecord.ANGLE]!=null); }
        renderer=new FieldRenderer();renderer.prepare(snapshot);renderer.layout(dc,settings);renderer.draw(dc,snapshot,settings);
        cells=Grid.plan(dc.getWidth(),dc.getHeight(),DeviceProfile.DESIGN_ROWS,big);
        Test.assertEqual(cells.size(),renderer._runs.size());
        verifyDrawRecords(dc,renderer,snapshot,cells,night,inverse,align);
        for(var state=0;state<2;state+=1) {
            properties["a1_bg"]=state==1;properties["a1_bg"]=state==1?1:0;settings.apply(properties);
            snapshot=engine.prepareWithPreferences(state==1?{}:raw,settings,true,device,clock);
            Test.assert(snapshot[:values][0][ValueRecord.BAND]==null);
            Test.assert(snapshot[:values][0][ValueRecord.ANGLE]==null);
            renderer.prepare(snapshot);
            dc=new PresentationDrawDc(dc.getWidth(),dc.getHeight());
            for(var p=0;p<snapshot[:values].size();p+=1) { dc.paintEffects.add(snapshot[:values][p][ValueRecord.BAND]!=null || snapshot[:values][p][ValueRecord.ANGLE]!=null); }
            if(renderer.needsLayout()) { renderer.layout(dc,settings); }
            renderer.draw(dc,snapshot,settings);
            verifyDrawRecords(dc,renderer,snapshot,cells,night,inverse,align);
            Test.assertEqual(0,dc.records[0][:halos].size());
            Test.assertEqual(1,dc.records[0][:rectangles].size());
        }
    }
}

(:testSupport)
function verifyWhiteTemperatureContrast() {
    var engine=new SnapshotEngine(); var clock=new PresentationClock();
    // White semantic temperature band must survive both inversion directions.
    for(var night=0;night<2;night+=1) {
        var settings=new DisplaySettings();var props={"a_big"=>0,"a_theme"=>night==1?2:1};
        for(var slot=1;slot<=10;slot+=1) {
            props["a"+slot.toString()]="temperature";
            props["a"+slot.toString()+"_bg"]=1;
        }
        settings.apply(props);
        var snapshot=engine.prepareWithPreferences({"temperature"=>5},settings,true,new PresentationDevice(false,true,night==1),clock);
        var dc=new PresentationDrawDc(profileDrawWidth(),profileDrawHeight());
        for(var n=0;n<snapshot[:values].size();n+=1) { dc.paintEffects.add(snapshot[:values][n][ValueRecord.BAND]!=null || snapshot[:values][n][ValueRecord.ANGLE]!=null); }
        var renderer=new FieldRenderer();renderer.prepare(snapshot);renderer.layout(dc,settings);renderer.prepare(snapshot);renderer.draw(dc,snapshot,settings);
        Test.assertEqual(Grid.capacity(DeviceProfile.DESIGN_ROWS,0),renderer._runs.size());
        for(var f=0;f<renderer._runs.size();f+=1) { Test.assertEqual("5.0",renderer._runs[f].text); }
        Test.assertEqual(night==1?Graphics.COLOR_BLACK:Graphics.COLOR_WHITE,dc.records[0][:background]);
        Test.assertEqual(Graphics.COLOR_WHITE,dc.records[0][:fills][1]);
        Test.assertEqual(Graphics.COLOR_BLACK,dc.records[0][:texts][0][:color]);
        Test.assertEqual(night==1?Graphics.COLOR_WHITE:Graphics.COLOR_BLACK,dc.records[0][:texts][1][:color]);

    }

}



(:testSupport)
function normalDisplayRaw(index,displayed,statute) {
    var unit=Catalog.UNITS[index];
    if("speed".equals(unit)) { return displayed/(statute?2.2369362921:3.6); }
    if("distance".equals(unit)) { return displayed*(statute?1609.344:1000.0); }
    if("elevation".equals(unit)) { return displayed/(statute?3.280839895:1.0); }
    if("temperature".equals(unit)) { return statute?(displayed-32)/1.8:displayed; }
    if("degrees".equals(unit)) { return displayed*Math.PI/180.0; }
    return displayed;
}


// APP-49/DVS-6: classify all fields, then exercise neutral repaint transitions.
(:testSupport)
function verifyNeutralLabelBands() {
    var custom=[2,3,4,5,6,7,8,9,10,15,20,25,29,30,31];
    var engine=new SnapshotEngine();var settings=new DisplaySettings();
    for(var index=0;index<Catalog.IDS.size()-1;index+=1) {
        var expectedCustom=false;
        for(var k=0;k<custom.size();k+=1) { if(index==custom[k]) { expectedCustom=true; } }
        Test.assertEqual(expectedCustom,Effects.hasCustomBackground(Catalog.IDS[index]));
        settings.apply({"a1"=>Catalog.IDS[index],"a1_bg"=>1});
        var missing=engine.prepareWithPreferences({},settings,false,new PresentationDevice(false,true,false),null)[:values][0];
        Test.assert(missing[ValueRecord.BAND]==null && missing[ValueRecord.ANGLE]==null);
    }
    settings.apply({"a1"=>"unknown_field","a1_bg"=>1});
    Test.assert(engine.initial(settings)[:values][0][ValueRecord.BAND]==null);
}

// Actual semantic selection must override gray, including valid zero values.
(:testSupport)
class CustomBackgroundScenario {
    var id;var index;var value;var color;var gray;var night;var big;
    var engine;var settings;var props;var raw;var snapshot;
    function initialize(fieldIndex,mode) {
        index=fieldIndex;
        var ids=["grade","temperature","current_heart_rate","heart_rate_3s","average_heart_rate","current_power","power_3s","average_power"];
        id=ids[index];value=index==0?6.8:(index==1?5:(index<5?160:250));
        color=index==1?"white":(index<5?"orange":"yellow");
        night=mode%2;big=mode/2;
        gray=(night==1)!=(big==1)?"dark_gray":"light_gray";
        props={"a1"=>id,"a2"=>id,"a1_bg"=>"grade".equals(id)?2:1,
            "a2_bg"=>0,"a_theme"=>night==1?2:1,"a_big"=>big,"a_inv"=>true};
        settings=new DisplaySettings();settings.apply(props);engine=new SnapshotEngine();
        qualify();
    }
    function qualify() {
        engine._hrZones=ZoneMetadata.heart([90,110,130,150,170,190]);
        // Synthetic qualified metadata for semantic selection, never production provenance.
        engine._powerZones=ZoneMetadata.power([0,100,200,300,400,500,650,1000],true);
    }
    function sample() {
        snapshot=engine.prepareWithPreferences(raw,settings,true,new PresentationDevice(false,true,night==1),new PresentationClock());
        Test.assert(snapshot[:values][1][ValueRecord.BAND]==null);
    }
    function run() {
        raw={};sample();Test.assert(snapshot[:values][0][ValueRecord.BAND]==null && snapshot[:values][0][ValueRecord.ANGLE]==null);
        raw[id]=value;sample();Test.assertEqual(color,snapshot[:values][0][ValueRecord.BAND]);
        Test.assertEqual(index==0?"6.8":(index==1?"5.0":(index<5?"160":"250")),snapshot[:values][0][ValueRecord.TEXT]);
        if(index==0) { Test.assertEqual(13.6,snapshot[:values][0][ValueRecord.ANGLE]); }
        else { Test.assert(snapshot[:values][0][ValueRecord.ANGLE]==null); }
        raw[id]=0;sample();
        if(index==0) { Test.assertEqual("green",snapshot[:values][0][ValueRecord.BAND]);Test.assertEqual(0.0,snapshot[:values][0][ValueRecord.ANGLE]); }
        else if(index==1) { Test.assertEqual("cyan",snapshot[:values][0][ValueRecord.BAND]); }
        else { Test.assertEqual(index<5?gray:"blue",snapshot[:values][0][ValueRecord.BAND]); }
        if(index==0) {
            raw[id]=-3;sample();
            Test.assertEqual("dark_green",snapshot[:values][0][ValueRecord.BAND]);
            Test.assertEqual(-6.0,snapshot[:values][0][ValueRecord.ANGLE]);
        }
        raw[id]=value;
        if(index>=2) {
            engine._hrZones=null;engine._powerZones=null;sample();
            Test.assertEqual(gray,snapshot[:values][0][ValueRecord.BAND]);Test.assertEqual(index<5?"160":"250",snapshot[:values][0][ValueRecord.TEXT]);
            qualify();
        }
        sample();Test.assertEqual(color,snapshot[:values][0][ValueRecord.BAND]);
        props["a1_bg"]=0;settings.apply(props);sample();Test.assert(snapshot[:values][0][ValueRecord.BAND]==null);
        props["a1_bg"]=1;settings.apply(props);sample();Test.assertEqual(color,snapshot[:values][0][ValueRecord.BAND]);
        raw={};sample();Test.assert(snapshot[:values][0][ValueRecord.BAND]==null && snapshot[:values][0][ValueRecord.ANGLE]==null);
    }
}

// Keep scenario state off the constrained VM stack, as in ColoredFieldScenario.
(:testSupport)
class NeutralBandScenario {
    var night;var inverse;var big;var props;var settings;var renderer;var engine;
    var raw;var snapshot;var gray;var dc;var cells;var fixedBand;
    function initialize(caseIndex) {
        big=caseIndex%3;caseIndex/=3;inverse=caseIndex%2;night=caseIndex/2;
        props={"a_theme"=>night==1?2:1,"a_inv"=>inverse==1,
            "a_big"=>big,"a_align"=>(big+inverse)%2,"a_hideu"=>inverse==0,
            "a1"=>"current_speed","a2"=>"current_speed",
            "a1_bg"=>1,"a2_bg"=>0,
            "a10"=>"current_speed","a10_bg"=>1};
        settings=new DisplaySettings();renderer=new FieldRenderer();engine=new SnapshotEngine();
        fixedBand=renderer._labelBandHeight;
        Test.assertEqual(DeviceProfile.LABEL_SIZE==21?30:46,fixedBand);
        gray=(night==1)!=(big>0 && inverse==1)?"dark_gray":"light_gray";
    }
    function run() {
        for(var state=0;state<7;state+=1) {
            props["a1"]=state>=3?(state==6?"lap_speed":"grade"):"current_speed";
            props["a1_bg"]=state==2?0:(state>=3 && state<=5?2:1);
            settings.apply(props);
            raw=state==1 || state==3?{}:{"current_speed"=>1,"grade"=>1,"lap_speed"=>1};
            if(state==5) { raw["grade"]="invalid"; }
            snapshot=engine.prepareWithPreferences(raw,settings,true,new PresentationDevice(false,true,night==1),new PresentationClock());
            if(state==0 || state==6) { Test.assertEqual(gray,snapshot[:values][0][ValueRecord.BAND]); }
            if(state==1 || state==2 || state==3 || state==5) { Test.assert(snapshot[:values][0][ValueRecord.BAND]==null); }
            Test.assert(snapshot[:values][1][ValueRecord.BAND]==null);
            if(state==1 || state==3) { Test.assert(snapshot[:values][9][ValueRecord.BAND]==null); }
            else { Test.assertEqual(night==1?"dark_gray":"light_gray",snapshot[:values][9][ValueRecord.BAND]); }
            dc=new PresentationDrawDc(profileDrawWidth(),profileDrawHeight());
            for(var n=0;n<snapshot[:values].size();n+=1) { dc.paintEffects.add(snapshot[:values][n][ValueRecord.BAND]!=null || snapshot[:values][n][ValueRecord.ANGLE]!=null); }
            renderer.prepare(snapshot);
            // Like StrukturField.onUpdate: lay out first whenever the renderer requests it.
            if(state==0 || renderer.needsLayout()) { renderer.layout(dc,settings); }
            renderer.draw(dc,snapshot,settings);
            Test.assertEqual(fixedBand,renderer._labelBandHeight);
            cells=Grid.plan(dc.getWidth(),dc.getHeight(),DeviceProfile.DESIGN_ROWS,big);
            Test.assertEqual(cells.size(),renderer._runs.size());
            verifyDrawRecords(dc,renderer,snapshot,cells,night,inverse,(big+inverse)%2);
            if(state==0 || state==6) {
                Test.assertEqual("dark_gray".equals(gray)?0x333333:0xCCCCCC,dc.records[0][:fills][1]);
            }
        }
    }
}

// Supported native assignments exercise real drawing in all layouts/alignments.
// Other fields' narrower ranges and unavailable contexts are tested separately.
(:testSupport)
function verifyGuaranteedNormalDraw(night,big,align) {
    var settings=new DisplaySettings();
    var props={"a_theme"=>night==1?2:1,"a_big"=>big,"a_align"=>align,"a_hideu"=>true};
    var ids=["current_speed","current_heart_rate","activity_timer","battery","current_power","grade"];
    for(var slot=0;slot<10;slot+=1) {
        props["a"+(slot+1).toString()]=ids[slot%ids.size()];
        props["a"+(slot+1).toString()+"_bg"]=1;
    }
    settings.apply(props);
    var snapshot=new SnapshotEngine().prepareWithPreferences({"current_speed"=>1,"current_heart_rate"=>150,"activity_timer"=>65000,
        "battery"=>50,"current_power"=>250,"grade"=>5.1},settings,true,new PresentationDevice(false,true,night==1),new PresentationClock());
    var dc=new PresentationDrawDc(profileDrawWidth(),profileDrawHeight());
    for(var i=0;i<snapshot[:values].size();i+=1) { dc.paintEffects.add(snapshot[:values][i][ValueRecord.BAND]!=null || snapshot[:values][i][ValueRecord.ANGLE]!=null); }
    var renderer=new FieldRenderer();renderer.prepare(snapshot);renderer.layout(dc,settings);renderer.draw(dc,snapshot,settings);
    var cells=Grid.plan(dc.getWidth(),dc.getHeight(),DeviceProfile.DESIGN_ROWS,big);
    Test.assertEqual(cells.size(),renderer._runs.size());
    for(var field=0;field<cells.size();field+=1) {
        Test.assertEqual(snapshot[:values][field][ValueRecord.TEXT],renderer._runs[field].text);
        Test.assert(!PresentationPolicy.OVERFLOW.equals(renderer._runs[field].text));
    }
    verifyDrawRecords(dc,renderer,snapshot,cells,night,1,align);
}

// Synthetic colors own their replacement record; production snapshot records are immutable.
(:testSupport)
function fixtureBand(snapshot,slot,band) {
    var original=snapshot[:values][slot];
    snapshot[:values][slot]={ValueRecord.LABEL=>original[ValueRecord.LABEL],ValueRecord.TEXT=>original[ValueRecord.TEXT],ValueRecord.UNIT=>original[ValueRecord.UNIT],
        ValueRecord.EXPANDEDUNIT=>original[ValueRecord.EXPANDEDUNIT],ValueRecord.BAND=>band,ValueRecord.ANGLE=>original[ValueRecord.ANGLE],ValueRecord.FORMAT=>original[ValueRecord.FORMAT]};
}

// Native text is measured and drawn by the SDK; it bypasses bundled-font ink tables.
(:testSupport)
class TeamDrawDc extends PresentationDrawDc {
    function initialize(width,height) { PresentationDrawDc.initialize(width,height); }
    function drawText(x,y,font,text,flags) {
        if(_record!=null) { _record[:texts].add([x,y,font,text,flags,_color]); }
        _measurement.setColor(_color,Graphics.COLOR_TRANSPARENT);_measurement.drawText(x,y,font,text,flags);
    }
}
(:testSupport)
class TeamScenario {
    var settings;var props;var engine;var renderer;var snapshot;var dc;var device;var fits;var geometry;var measures;var old;var bank;var prefix;var automatic;var watts=null;
    function initialize(index) {
        bank=index%2;prefix=bank==1?"b":"a";
        props={};props[prefix+"_big"]=(index/2)%3;props[prefix+"_align"]=(index/6)%2;
        props[prefix+"1"]="team";props["team"]="Aa 12!";
        for(var slot=2;slot<=10;slot+=1) { props[prefix+slot.toString()]="elevation"; }
        props[prefix+"2"]="team";props[prefix+"10"]="team";
        props["tsrc"]=2;props[prefix+"1_bg"]=1;
        settings=new DisplaySettings();engine=new SnapshotEngine();renderer=new FieldRenderer();device=new PresentationDevice(false,true,false);
        engine._hrZones=ZoneMetadata.heart([0,100,120,140,160,200]);
    }
    function sample(heart) {
        settings.applyBank(props,prefix);snapshot=engine.prepareWithPreferences({"current_heart_rate"=>heart,"current_power"=>watts},settings,true,device,null);
        renderer.prepare(snapshot);dc=new TeamDrawDc(profileDrawWidth(),profileDrawHeight());renderer.layout(dc,settings);renderer.draw(dc,snapshot,settings);
    }
    function check() {
        Test.assert(renderer._cells.size()>0);var cell=renderer._cells[0];var run=renderer._runs[0];var packet=renderer._packets[0];
        Test.assert(run.isNative);if(automatic!=null) { Test.assertEqual(automatic,run.font); } Test.assertEqual(props["team"],run.text);Test.assertEqual("team",snapshot[:values][0][ValueRecord.LABEL]);
        Test.assert(packet.label!=null && packet.unit==null);Test.assert(packet.primary!=null);
        for(var duplicate=1;duplicate<renderer._cells.size();duplicate+=1) {
            if("team".equals(settings.slots[duplicate])) {
                Test.assertEqual(run.text,renderer._runs[duplicate].text);
                Test.assertEqual(engine._descriptors[0][SnapshotDescriptor.ZONECHANNEL],engine._descriptors[duplicate][SnapshotDescriptor.ZONECHANNEL]);
                Test.assertEqual("team",renderer._packets[duplicate].label[3]);
                Test.assert(renderer._packets[duplicate].lines.size()>0);
            }
        }
        Test.assertEqual("team",packet.label[3]);
        Test.assertEqual("right".equals(settings.alignment)?cell[Cell.X]+cell[Cell.W]-4-(packet.band==null?0:1):cell[Cell.X]+cell[Cell.W]/2,packet.label[0]);
        for(var line=0;line<packet.lines.size();line+=1) {
            var command=packet.lines[line];var width=run.lines[1][line];
            Test.assert(command[0]-1>=packet.inner[0]);Test.assert(command[0]+width+1<=packet.inner[0]+packet.inner[2]);
            Test.assert(command[1]-1>=packet.inner[1]);Test.assert(command[1]+run.size+1<=packet.inner[1]+packet.inner[3]);
            if("right".equals(settings.alignment)) { Test.assertEqual(cell[Cell.X]+cell[Cell.W]-run.margin,command[0]+width); }
            else { Test.assert(((command[0]+width/2.0)-(cell[Cell.X]+cell[Cell.W]/2.0)).abs()<=1); }
        }
        Test.assert(((run.top+run.size*packet.lines.size()/2.0)-(run.inner[1]+run.inner[3]/2.0)).abs()<=1);
        Test.assert(packet.inner[1]>cell[Cell.Y]+renderer._headerHeight);
        if(settings.modes[0]==1) {
            Test.assertEqual(renderer._labelBandHeight,run.labelBand);
            Test.assertEqual(2,dc.records[0][:rectangles].size());
            Test.assertEqual(cell[Cell.W],dc.records[0][:rectangles][1][2]);Test.assertEqual(run.labelBand,dc.records[0][:rectangles][1][3]);
            Test.assertEqual(packet.night?Graphics.COLOR_WHITE:Graphics.COLOR_BLACK,packet.primary[5]);
        }
        // The Team header uses the outline font on API 4+; native Team lines keep eight shifted halo draws.
        Test.assertEqual(settings.modes[0]==0?1+packet.lines.size():(settings.modes[0]==1?haloDraws()+packet.lines.size():haloDraws()+9*packet.lines.size()),dc.records[0][:texts].size());
    }
    function run() {
        sample(110);automatic=renderer._runs[0].font;check();Test.assertEqual("green",snapshot[:values][0][ValueRecord.BAND]);old=snapshot;fits=renderer.fitCount;geometry=renderer.geometryBuilds;measures=renderer._nativeFonts.measurements;
        sample(130);check();Test.assertEqual("yellow",snapshot[:values][0][ValueRecord.BAND]);Test.assertEqual("green",old[:values][0][ValueRecord.BAND]);
        Test.assertEqual(fits,renderer.fitCount);Test.assertEqual(measures,renderer._nativeFonts.measurements);
        props[prefix+"1_bg"]=2;sample(130);check();Test.assertEqual(renderer.color("yellow"),dc.records[0][:background]);
        Test.assertEqual(fits,renderer.fitCount);Test.assertEqual(geometry,renderer.geometryBuilds);Test.assertEqual(measures,renderer._nativeFonts.measurements);
        props[prefix+"_theme"]=2;sample(null);check();Test.assertEqual(fits,renderer.fitCount);
        props[prefix+"1_bg"]=0;sample(110);check();Test.assert(snapshot[:values][0][ValueRecord.BAND]==null);Test.assertEqual(fits,renderer.fitCount);
        props["tsrc"]=1;props[prefix+"1_bg"]=2;
        engine._powerZones=ZoneMetadata.power([0,100,200,300,400,500,600,700,800,900,1000],true);watts=650;sample(110);check();
        Test.assertEqual("dark_magenta",snapshot[:values][0][ValueRecord.BAND]);Test.assertEqual(0xAA00AA,dc.records[0][:background]);
        Test.assertEqual(Graphics.COLOR_WHITE,renderer._packets[0].primary[5]);
        props["tsrc"]=0;sample(110);check();Test.assert(!"dark_magenta".equals(snapshot[:values][0][ValueRecord.BAND]));
        old=snapshot;props["team"]="BLUE TEAM";automatic=null;sample(110);check();
        Test.assertEqual("Aa 12!",old[:values][0][ValueRecord.TEXT]);Test.assertEqual("Aa 12!",old[:values][1][ValueRecord.TEXT]);
        props[prefix+"_hideu"]=false;measures=renderer._nativeFonts.measurements;sample(110);check();Test.assertEqual(measures,renderer._nativeFonts.measurements);
        props["team"]="";sample(110);Test.assertEqual("",renderer._runs[0].text);Test.assert(renderer._packets[0].primary==null);Test.assertEqual("team",renderer._packets[0].label[3]);
        Test.assertEqual("",renderer._runs[1].text);Test.assert(renderer._packets[1].primary==null);
        props[prefix+"1"]="current_power";sample(110);Test.assert(!renderer._runs[0].isNative);
        Test.assertEqual(FontSelection.height(renderer._cells[0][Cell.ENLARGED]?DeviceProfile.BIG_SIZE:DeviceProfile.REGULAR_SIZE,false),Graphics.getFontHeight(renderer._runs[0].font));
    }
}

// Independent deterministic widths exercise wrapping without depending on a
// particular device's native font metrics. Production drawing is covered above.
(:testSupport)
class TeamWrapDc {
    function getTextWidthInPixels(text,font) { return text.length()*10; }
}
(:testSupport)
function verifyTeamWrapping() {
    var cache=new NativeTextCache();cache.candidates=[[Graphics.FONT_TINY,10]];cache.headerHeight=20;cache.setContext(new TeamWrapDc());
    var cell={Cell.W=>100,Cell.H=>80};var value={ValueRecord.TEXT=>"BLUE  TRAIN"};var run=cache.fit(cell,value);
    Test.assertEqual("BLUE  TRAIN",run.text);Test.assertEqual(2,run.lines[0].size());
    Test.assertEqual("BLUE",run.lines[0][0]);Test.assertEqual("TRAIN",run.lines[0][1]);
    Test.assertEqual(10,run.size);Test.assertEqual(2,run.lines[1].size());
    Test.assertEqual(20+4+(52-20)/2,run.top);
    cell[Cell.W]=200;run=cache.fit(cell,value);Test.assertEqual(1,run.lines[0].size());Test.assertEqual("BLUE  TRAIN",run.lines[0][0]);
    value[ValueRecord.TEXT]="";run=cache.fit(cell,value);Test.assertEqual(0,run.lines[0].size());
}

// Selection regression only: no memory sampling or deliberately insufficient bounds.
(:testSupport)
function verifyUnknownOutlineResources() {
    var settings=new DisplaySettings();settings.apply({"a1"=>"future_metric","a1_bg"=>2});
    var engine=new SnapshotEngine();var renderer=new FieldRenderer();
    var snapshot=engine.prepareWithPreferences({},settings,true,new PresentationDevice(false,true,false),new PresentationClock());
    renderer.prepare(snapshot);
    var dc=new PresentationDrawDc(profileDrawWidth(),profileDrawHeight());renderer.layout(dc,settings);
    Test.assertEqual("field",snapshot[:values][0][ValueRecord.LABEL]);Test.assert(snapshot[:values][0][ValueRecord.BAND]==null);
    Test.assert(renderer._labelOutline==null && renderer._runs[0].outline==null);
    var keys=renderer._fonts.keys();
    for(var i=0;i<keys.size();i+=1) { Test.assert(keys[i].find("o")!=0); }
    settings.apply({"a1"=>0,"a1_bg"=>2});
    snapshot=engine.prepareWithPreferences({"current_speed"=>3.0},settings,true,new PresentationDevice(false,true,false),new PresentationClock());
    renderer.prepare(snapshot);renderer.layout(dc,settings);
    Test.assert(snapshot[:values][0][ValueRecord.BAND]!=null);
    if(haloDraws()==2) { Test.assert(renderer._labelOutline!=null && renderer._runs[0].outline!=null); }
    Test.assert(!renderer.needsLayout());
}
