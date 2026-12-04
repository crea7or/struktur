using Toybox.Test;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Math;
using Toybox.WatchUi;

(:test)
function presentationSettingsAndUnits(logger) {
    var settings=new DisplaySettings();settings.apply({});
    verifyTeamOptions();
    Test.assert(settings.hideValueUnits && settings.inverseEnlargedTheme);
    Test.assertEqual(76,SettingsCatalogue.keys().size());
    Test.assertEqual("average hr",Catalog.LABELS[5]);Test.assertEqual("hr zone",Catalog.LABELS[6]);
    var metric=["km/h","km/h","rpm","rpm","bpm","bpm","","w","w","w","","km","m","m","m","%","","","","kcal","°c","%","°","km","","bpm","km","","km/h","bpm","w","rpm"];
    var imperial=["mph","mph","rpm","rpm","bpm","bpm","","w","w","w","","mi","ft","ft","ft","%","","","","kcal","°f","%","°","mi","","bpm","mi","","mph","bpm","w","rpm"];
    var engine=new SnapshotEngine();var clock=new PresentationClock();
    for(var statute=0;statute<2;statute+=1) {
        var device=new PresentationDevice(statute==1,false,false);
        for(var retired=0;retired<2;retired+=1) {
            for(var hide=0;hide<2;hide+=1) {
                for(var index=0;index<Catalog.IDS.size()-1;index+=1) {
                    settings.apply({"a1"=>Catalog.IDS[index],"use_units_as_labels"=>retired==1,"a_hideu"=>hide==1});
                    var raw={};raw[Catalog.IDS[index]]=0;
                    var value=engine.prepareWithPreferences(raw,settings,true,device,clock)[:values][0];
                    var physical=statute==1?imperial[index]:metric[index];
                    var label=expectedUnitHeader(index,physical,hide==1);
                    if("clock".equals(Catalog.FORMATS[index])) {label+=" | pm";}
                    Test.assertEqual(label,value[ValueRecord.LABEL]);
                    if("duration".equals(Catalog.FORMATS[index])) {
                        Test.assertEqual("0",value[ValueRecord.TEXT]);Test.assertEqual("",value[ValueRecord.UNIT]);
                        raw[Catalog.IDS[index]]=3661000;
                        var longDuration=engine.prepareWithPreferences(raw,settings,true,device,clock)[:values][0];
                        Test.assertEqual("1:01",longDuration[ValueRecord.TEXT]);Test.assertEqual(".01",longDuration[ValueRecord.UNIT]);
                    } else if("clock".equals(Catalog.FORMATS[index])) {
                        Test.assertEqual("1:05",value[ValueRecord.TEXT]);Test.assertEqual("",value[ValueRecord.UNIT]);
                    } else {Test.assertEqual("",value[ValueRecord.UNIT]);Test.assert(value[ValueRecord.TEXT]!=null);}
                    var unavailable=engine.prepareWithPreferences({},settings,false,device,null)[:values][0];
                    Test.assertEqual(expectedUnitHeader(index,physical,hide==1),unavailable[ValueRecord.LABEL]);
                    Test.assert(unavailable[ValueRecord.TEXT]==null);Test.assertEqual("",unavailable[ValueRecord.UNIT]);
                }
            }
        }
    }
    settings.apply({"a1"=>"time_of_day"});
    var device12=new PresentationDevice(false,false,false);
    clock.hour=0;clock.min=0;
    var midnight=engine.prepareWithPreferences({},settings,true,device12,clock)[:values][0];
    Test.assertEqual("12:00",midnight[ValueRecord.TEXT]);Test.assertEqual("time | am",midnight[ValueRecord.LABEL]);
    clock.hour=12;
    var noon=engine.prepareWithPreferences({},settings,true,device12,clock)[:values][0];
    Test.assertEqual("time | pm",noon[ValueRecord.LABEL]);
    device12.is24Hour=null;
    Test.assertEqual("time",engine.prepareWithPreferences({},settings,true,device12,clock)[:values][0][ValueRecord.LABEL]);
    clock.hour=24;
    var invalid=engine.prepareWithPreferences({},settings,true,device12,clock)[:values][0];
    Test.assert(invalid[ValueRecord.TEXT]==null);Test.assertEqual("time",invalid[ValueRecord.LABEL]);
    settings.apply({"a1"=>"future-metric","a_hideu"=>false});
    var unknown=engine.initial(settings)[:values][0];
    Test.assertEqual("field",unknown[ValueRecord.LABEL]);Test.assertEqual("",unknown[ValueRecord.UNIT]);Test.assert(unknown[ValueRecord.TEXT]==null);
    return true;
}

// Core width audit only: measure real SDK fonts without drawing a rejected grid.
// Physical-unit headers must fit; long unitless/hidden labels stay explicit.
(:test)
function composedHeaderWidthAudit(logger) {
    var metric=["km/h","km/h","rpm","rpm","bpm","bpm","","w","w","w","","km","m","m","m","%","","","","kcal","°c","%","°","km","","bpm","km","","km/h","bpm","w","rpm"];
    var imperial=["mph","mph","rpm","rpm","bpm","bpm","","w","w","w","","mi","ft","ft","ft","%","","","","kcal","°f","%","°","mi","","bpm","mi","","mph","bpm","w","rpm"];
    var dc=new PresentationDrawDc(profileDrawWidth(),profileDrawHeight());
    var info=FontSelection.info(DeviceProfile.LABEL_SIZE,true);
    var font=WatchUi.loadResource(info[0]);var metrics=FontMetrics.label(info[1]);
    logger.debug("HEADER_FONT "+DeviceProfile.ID+" expected_height="+info[1]+" actual_height="+Graphics.getFontHeight(font));
    Test.assertEqual(info[1],Graphics.getFontHeight(font));
    var settings=new DisplaySettings();var engine=new SnapshotEngine();var clock=new PresentationClock();
    var checked=0;var oversized=0;var newlyOversized=0;
    for(var statute=0;statute<2;statute+=1) {
        var device=new PresentationDevice(statute==1,true,false);
        for(var index=0;index<Catalog.IDS.size()-1;index+=1) {
            settings.apply({"a1"=>Catalog.IDS[index],"a_hideu"=>true});
            var plain=engine.prepareWithPreferences({},settings,false,device,clock)[:values][0][ValueRecord.LABEL];
            Test.assertEqual(Catalog.LABELS[index],plain);
            settings.apply({"a1"=>Catalog.IDS[index],"a_hideu"=>false});
            var header=engine.prepareWithPreferences({},settings,false,device,clock)[:values][0][ValueRecord.LABEL];
            var unit=statute==1?imperial[index]:metric[index];
            Test.assertEqual(expectedUnitHeader(index,unit,false),header);
            var plainWidth=dc.getTextWidthInPixels(plain,font);
            var headerWidth=dc.getTextWidthInPixels(header,font);
            if(plainWidth!=FontMetrics.width(plain,metrics)) {
                logger.debug("HEADER_METRICS_MISMATCH "+plain+" sdk="+plainWidth+" cached="+FontMetrics.width(plain,metrics));
            }
            Test.assertEqual(plainWidth,FontMetrics.width(plain,metrics));
            Test.assertEqual(headerWidth,FontMetrics.width(header,metrics));
            for(var big=0;big<=1;big+=1) {
                var available=(big==1?profileDrawWidth():profileDrawWidth()/2)-10;
                var fits=headerWidth<=available;
                checked+=1;
                if(unit.length()>0) { Test.assert(fits); }
                if(!fits) {
                    oversized+=1;if(plainWidth<=available) { newlyOversized+=1; }
                    logger.debug("HEADER_OVERFLOW "+DeviceProfile.ID+" "+header+" cell="+(big==1?"enlarged":"regular")+
                        " width="+headerWidth+" available="+available+" excess="+(headerWidth-available));
                }
            }
        }
    }
    // Exact shortened headers, using actual compiled Garmin font resources.
    var regular=profileDrawWidth()/2-8;
    Test.assert(dc.getTextWidthInPixels("average hr",font)<=profileDrawWidth()/2-10);
    Test.assert(dc.getTextWidthInPixels("hr zone",font)<=profileDrawWidth()/2-10);
    Test.assert(dc.getTextWidthInPixels("lap dist | km",font)<=regular);
    Test.assertEqual(DeviceProfile.LABEL_SIZE==21?68:113,dc.getTextWidthInPixels("hr | bpm",font));
    Test.assertEqual(DeviceProfile.LABEL_SIZE==21?75:125,dc.getTextWidthInPixels("temp | °c",font));
    Test.assertEqual(DeviceProfile.LABEL_SIZE==21?80:136,dc.getTextWidthInPixels("avg watts",font));
    Test.assertEqual(128,checked);
    Test.assertEqual(0,newlyOversized);
    logger.debug("HEADER_AUDIT checked="+checked+" oversized="+oversized+" newly_oversized="+newlyOversized);
    return true;
}

(:test)
function presentationThemeAndActivity(logger) {
    Test.assertEqual(false,FieldPresentation.baseNight("auto",false,true));
    Test.assertEqual(false,FieldPresentation.baseNight("auto",true,false));
    Test.assertEqual(true,FieldPresentation.baseNight("auto",true,true));
    Test.assertEqual(false,FieldPresentation.baseNight("day",true,true));
    Test.assertEqual(true,FieldPresentation.baseNight("night",false,false));
    for(var night=0;night<2;night+=1) {
        for(var enlarged=0;enlarged<2;enlarged+=1) {
            for(var inverse=0;inverse<2;inverse+=1) {
                Test.assertEqual((night==1)!=(enlarged==1 && inverse==1),FieldPresentation.effectiveNight(night==1,enlarged==1,inverse==1));
            }
        }
    }
    var engine=new SnapshotEngine(); var settings=new DisplaySettings();
    settings.apply({"a1"=>"power_3s","a2"=>"activity_timer"});
    for(var second=1;second<=3;second+=1) { engine.compute({"current_power"=>second*100,"activity_timer"=>65000,"elapsed_time"=>second*1000,"_sampling_enabled"=>true},settings); }
    settings.apply({"a1"=>"power_3s","a2"=>"activity_timer", "use_units_as_labels"=>false,"a_hideu"=>false,"a_inv"=>false});
    // Reformatting existing readings after settings changes must preserve averages.
    engine.prepare({"power_3s"=>200,"activity_timer"=>65000},settings,true);
    var next=engine.compute({"current_power"=>400,"activity_timer"=>65000,"elapsed_time"=>4000,"_sampling_enabled"=>true},settings);
    Test.assertEqual("300",next[:values][0][ValueRecord.TEXT]);
    Test.assertEqual("3s watts",next[:values][0][ValueRecord.LABEL]);Test.assertEqual("",next[:values][0][ValueRecord.UNIT]);
    Test.assertEqual("1",next[:values][1][ValueRecord.TEXT]); Test.assertEqual(".05",next[:values][1][ValueRecord.UNIT]);
    return true;
}

(:test)
function literalAndTemplateHeaderSelection(logger) {
    Test.assertEqual("avg watts",Catalog.LABELS[9]);
    Test.assertEqual("temperature",FieldPresentation.headerText("temperature","°c","temp | {unit}",true));
    Test.assertEqual("temp | °f",FieldPresentation.headerText("temperature","°f","temp | {unit}",false));
    Test.assertEqual("watts",FieldPresentation.headerText("watts","w","watts",false));
    Test.assertEqual("kcal",FieldPresentation.headerText("calories","kcal","kcal",false));
    Test.assertEqual("calories",FieldPresentation.headerText("calories","kcal","kcal",true));
    Test.assertEqual("timer",FieldPresentation.headerText("timer","","ignored",false));
    Test.assertEqual("speed | mph",FieldPresentation.headerText("speed","mph",null,false));
    Test.assertEqual("speed | mph",FieldPresentation.headerText("speed","mph","",false));
    Test.assertEqual("speed | km/h",FieldPresentation.headerText("speed","km/h",null,false));
    var settings=new DisplaySettings();settings.apply({"a1"=>0,"a2"=>12,"a3"=>20,"a4"=>19,"a5"=>7,"a_hideu"=>false});
    var device=new PresentationDevice(true,true,false);device.elevationUnits=System.UNIT_METRIC;
    var result=new SnapshotEngine().prepareWithPreferences({},settings,false,device,null)[:values];
    var expected=["speed | mph","elevation | m","temp | °f","kcal","watts"];
    for(var i=0;i<expected.size();i+=1) { Test.assertEqual(expected[i],result[i][ValueRecord.LABEL]);Test.assertEqual("",result[i][ValueRecord.UNIT]); }
    return true;
}

// Sample ride through production formatting, layout and drawing at native size.
(:test)
function sampleDefaultUnitHeaderGrid(logger) {
    for(var hideUnits=0;hideUnits<2;hideUnits+=1) {
        for(var night=0;night<2;night+=1) {
            for(var align=0;align<2;align+=1) {
                var settings=new DisplaySettings();settings.apply({"a_hideu"=>hideUnits==1,"a_theme"=>night==1?2:1,"a_align"=>align});
                var engine=new SnapshotEngine();engine._hrZones=ZoneMetadata.heart([90,110,130,150,170,190]);
                var raw={"current_speed"=>27.3/3.6,"distance"=>12340,"activity_timer"=>5025000,"current_heart_rate"=>154,
                    "power_3s"=>245,"elevation"=>1456,"grade"=>6.8,"total_ascent"=>456,"temperature"=>24.5};
                var snapshot=engine.prepareWithPreferences(raw,settings,true,new PresentationDevice(false,true,night==1),new PresentationClock());
                for(var fresh=0;fresh<snapshot[:values].size();fresh+=1) {
                    Test.assert(snapshot[:values][fresh][ValueRecord.BAND]==null && snapshot[:values][fresh][ValueRecord.ANGLE]==null);
                }
                var dc=new PresentationDrawDc(profileDrawWidth(),profileDrawHeight());
                for(var p=0;p<snapshot[:values].size();p+=1) { dc.paintEffects.add(snapshot[:values][p][ValueRecord.BAND]!=null || snapshot[:values][p][ValueRecord.ANGLE]!=null); }
                var renderer=new FieldRenderer();renderer.prepare(snapshot);renderer.layout(dc,settings);renderer.draw(dc,snapshot,settings);
                var cells=Grid.plan(dc.getWidth(),dc.getHeight(),DeviceProfile.DESIGN_ROWS,0);
                Test.assertEqual(cells.size(),renderer._runs.size());
                Test.assertEqual(0,renderer._compactLines.size());
                for(var field=0;field<cells.size();field+=1) {
                    Test.assertEqual(snapshot[:values][field][ValueRecord.TEXT],renderer._runs[field].text);
                    Test.assert(!PresentationPolicy.OVERFLOW.equals(renderer._runs[field].text));
                }
                verifyDrawRecords(dc,renderer,snapshot,cells,night,1,align);
            }
        }
    }
    return true;
}

(:test)
function reviewedFormattingAndCatalogue(logger) {
    Test.assertEqual(33,Catalog.IDS.size());
    var ids=["lap_distance","lap_time","lap_speed","lap_heart_rate","lap_power","lap_cadence"];
    var labels=["lap distance","lap time","lap speed","lap heart rate","lap watts","lap cadence"];
    for(var i=0;i<6;i+=1) {
        Test.assertEqual(ids[i],SettingsCatalogue.decode("a1",26+i));
        Test.assertEqual(labels[i],Catalog.LABELS[26+i]);
    }
    Test.assertEqual("1000000000",Formatting.integral(1000000000));
    Test.assertEqual("2147483648",Formatting.integral(2147483648l));
    Test.assertEqual("10.0",Formatting.floating(10));
    Test.assertEqual("0",Formatting.heading(Formatting.degrees(359.6*Math.PI/180.0)));
    Test.assertEqual("315",Formatting.heading(Formatting.degrees(-Math.PI/4.0)));
    Test.assertEqual("N",Formatting.cardinal(359.6));Test.assertEqual("NE",Formatting.cardinal(22.5));
    var settings=new DisplaySettings();settings.apply({"a1"=>22});
    var value=new SnapshotEngine().prepareWithPreferences({"heading"=>Math.PI/4.0},settings,true,new PresentationDevice(false,true,false),new PresentationClock());
    Test.assertEqual("45",value[:values][0][ValueRecord.TEXT]);Test.assertEqual("NE",value[:values][0][ValueRecord.EXPANDEDUNIT]);
    return true;
}

(:test)
function fixedThreeRoleFonts(logger) {
    var settings=new DisplaySettings();settings.apply({"a1"=>0,"a2"=>16,"a3"=>17,"a4"=>21});
    var engine=new SnapshotEngine();var renderer=new FieldRenderer();
    var dc=new PresentationDrawDc(profileDrawWidth(),profileDrawHeight());
    for(var big=0;big<=2;big+=1) {
        settings.enlarged=big;
        for(var pass=0;pass<2;pass+=1) {
            var snapshot=engine.prepare({"current_speed"=>pass==0?1:99,"activity_timer"=>pass==0?0:360000000,
                "elapsed_time"=>pass==0?65000:360000000,"battery"=>pass==0?1:100},settings,true);
            renderer.prepare(snapshot);renderer.layout(dc,settings);
            Test.assertEqual(Grid.capacity(DeviceProfile.DESIGN_ROWS,big),renderer._runs.size());
            for(var i=0;i<renderer._runs.size();i+=1) {
                Test.assertEqual(renderer._cells[i][Cell.ENLARGED]?DeviceProfile.BIG_SIZE:DeviceProfile.REGULAR_SIZE,renderer._runs[i].size);
            }
            Test.assertEqual(FontSelection.height(DeviceProfile.LABEL_SIZE,true),renderer._labelHeight);
            Test.assert(renderer._fonts.size()<=(haloDraws()==2?6:3) && renderer._metrics.size()<=3);
        }
    }
    return true;
}

(:test)
function approvedForegroundAndMetricWidths(logger) {
    var e=new SnapshotEngine();var clock=new PresentationClock();
    for(var night=0;night<2;night+=1) {
        var s=new DisplaySettings();s.apply({"a1"=>15,"a1_bg"=>2,"a_theme"=>night==1?2:1});
        var snapshot=e.prepareWithPreferences({"grade"=>1},s,true,new PresentationDevice(false,true,night==1),clock);
        var dc=new PresentationDrawDc(profileDrawWidth(),profileDrawHeight());
        for(var f=0;f<snapshot[:values].size();f+=1) { dc.paintEffects.add(snapshot[:values][f][ValueRecord.BAND]!=null || snapshot[:values][f][ValueRecord.ANGLE]!=null); }
        var r=new FieldRenderer();r.prepare(snapshot);r.layout(dc,s);r.draw(dc,snapshot,s);
        Test.assertEqual(night==1?Graphics.COLOR_WHITE:Graphics.COLOR_BLACK,dc.records[0][:texts][0][:color]);
    }
    var settings=new DisplaySettings();settings.apply({"a1"=>4,"a1_bg"=>1});
    var engine=new SnapshotEngine();engine._hrZones=ZoneMetadata.heart([90,110,130,150,170,190]);
    var orange=engine.compute({"current_heart_rate"=>160},settings);
    var out=new PresentationDrawDc(profileDrawWidth(),profileDrawHeight());
    for(var g=0;g<orange[:values].size();g+=1) { out.paintEffects.add(orange[:values][g][ValueRecord.BAND]!=null || orange[:values][g][ValueRecord.ANGLE]!=null); }
    var renderer=new FieldRenderer();
    renderer.prepare(orange);renderer.layout(out,settings);renderer.draw(out,orange,settings);
    Test.assertEqual(Graphics.COLOR_ORANGE,out.records[0][:fills][1]);
    Test.assertEqual(Graphics.COLOR_WHITE,out.records[0][:background]);
    Test.assertEqual(Graphics.COLOR_WHITE,out.records[0][:texts][0][:color]);
    Test.assertEqual(Graphics.COLOR_BLACK,out.records[0][:texts][1][:color]);
    // Verify cached widths against Garmin's actual font measurement, not a duplicate algorithm.
    var sizes=renderer.numericSizes(false);
    for(var n=0;n<sizes.size();n+=1) {
        if(sizes[n]>DeviceProfile.REGULAR_SIZE) { continue; }
        var info=FontSelection.info(sizes[n],false);var font=WatchUi.loadResource(info[0]);
        Test.assertEqual(out.getTextWidthInPixels("-123:45.67",font),FontMetrics.width("-123:45.67",FontMetrics.numeric(info[1])));
    }
    return true;
}

// Fast normal native-area drawing cases; fallback belongs to PlacementTests.
(:test)
function normalPresentationDrawAndAlignment(logger) {
    verifyUnknownOutlineResources();
    verifyTeamWrapping();
    for(var teamCase=0;teamCase<12;teamCase+=1) { new TeamScenario(teamCase).run(); }
    for(var modeCase=0;modeCase<24;modeCase+=1) { new CoverageScenario(modeCase).run(); }
    for(var bandCase=0;bandCase<24;bandCase+=1) { new EnlargedLabelScenario(bandCase).run(); }
    for(var night=0;night<2;night+=1) {
        for(var big=0;big<=2;big+=1) {
            for(var align=0;align<2;align+=1) {
                verifyGuaranteedNormalDraw(night,big,align);
            }
        }
    }
    verifyWhiteTemperatureContrast();
    verifyNeutralLabelBands();
    for(var customCase=0;customCase<32;customCase+=1) { new CustomBackgroundScenario(customCase%8,customCase/8).run(); }
    for(var neutralCase=0;neutralCase<12;neutralCase+=1) { new NeutralBandScenario(neutralCase).run(); }
    for(var caseIndex=0;caseIndex<384;caseIndex+=1) { new ColoredFieldScenario(caseIndex).run(); }
    return true;
}

// APP-22/SPEC-155: all grid styles are independent of text alignment.
(:test)
function gridTypeAndRepaint(logger) {
    var settings=new DisplaySettings();Test.assertEqual("horizontal",settings.gridType);
    var invalid=[null,-1,3,1.0,true,false,"true","bad",[],{}];
    for(var i=0;i<invalid.size();i+=1) {
        settings.apply({"a_grid"=>invalid[i]});Test.assertEqual("horizontal",settings.gridType);
    }
    var ids=["none","horizontal","full"];
    for(var type=0;type<3;type+=1) {
        settings.apply({"a_grid"=>type});Test.assertEqual(ids[type],settings.gridType);
        settings.apply({"a_grid"=>ids[type]});Test.assertEqual(ids[type],settings.gridType);
    }
    settings.apply({"show_grid"=>false});Test.assertEqual("horizontal",settings.gridType);
    settings.apply({});Test.assertEqual("horizontal",settings.gridType);
    for(var scenario=0;scenario<24;scenario+=1) { new GridTypeScenario(scenario).run(); }
    return true;
}

// APP-24: full clock and all three duration display tiers fit every native cell.
(:test)
function clockAndDurationFitEveryLayout(logger) {
    var primary=["00:00","13:05","59","1","59","1:00","9:59"];
    var secondary=["","","",".00",".59",".00",".59"];
    var duration=[0,0,59999,60000,3599999,3600000,35999999];
    for(var kind=0;kind<duration.size();kind+=1) {
        for(var big=0;big<=2;big+=1) {
            for(var align=0;align<2;align+=1) {
                var settings=new DisplaySettings();var props={"a_big"=>big,"a_align"=>align};
                var id=kind>=2?"activity_timer":"time_of_day";
                for(var slot=1;slot<=10;slot+=1) { props["a"+slot.toString()]=id; }
                settings.apply(props);var clock=new PresentationClock();clock.hour=kind==0?0:13;clock.min=kind==0?0:5;
                var snapshot=new SnapshotEngine().prepareWithPreferences({"activity_timer"=>duration[kind]},settings,true,new PresentationDevice(false,true,false),clock);
                var dc=new PresentationDrawDc(profileDrawWidth(),profileDrawHeight());
                for(var n=0;n<snapshot[:values].size();n+=1) {
                    // Capability fixture reserves the largest one-pixel contour.
                    fixtureBand(snapshot,n,"green");dc.paintEffects.add(true);
                }
                var renderer=new FieldRenderer();renderer.prepare(snapshot);renderer.layout(dc,settings);renderer.draw(dc,snapshot,settings);
                var cells=Grid.plan(dc.getWidth(),dc.getHeight(),DeviceProfile.DESIGN_ROWS,big);
                Test.assertEqual(cells.size(),renderer._runs.size());
                for(var f=0;f<cells.size();f+=1) {
                    Test.assertEqual(primary[kind],renderer._runs[f].text);
                    Test.assertEqual(secondary[kind],renderer._runs[f].unit);
                }
                verifyDrawRecords(dc,renderer,snapshot,cells,0,1,align);
            }
        }
    }
    return true;
}


// DVS-6, APP-34 and APP-26: exercise production effect selection, fitting and drawing in both banks.
(:testSupport)
class EnlargedLabelScenario {
    var dc;var enlarged;var night;var bank;var align;var fits;var geometry;var packets;
    var _scenario;var props;var banks;var settings;var engine;var renderer;var device;var before;var after;var fallback;
    function initialize(scenario) { _scenario=scenario; }
    function run() {
        enlarged=_scenario%3;night=(_scenario/3).toNumber()%2==1;
        bank=(_scenario/6).toNumber()%2;align=(_scenario/12).toNumber();
        props={"a_big"=>enlarged,"b_big"=>enlarged,
            "a_align"=>align,"b_align"=>align,"a_theme"=>night?2:1,
            "b_theme"=>night?2:1,"a_hideu"=>false,"b_hideu"=>false};
        for(var slot=1;slot<=10;slot+=1) {
            props["a"+slot]="current_power";props["b"+slot]="current_power";
            props["a"+slot+"_bg"]=1;props["b"+slot+"_bg"]=1;
        }
        banks=new FieldSetsSettings();banks.apply(props);settings=bank==0?banks.primary:banks.secondary;
        engine=new SnapshotEngine();engine._powerZones=ZoneMetadata.power([0,100,200,300,400,500],true);
        renderer=new FieldRenderer();device=new PresentationDevice(false,true,night);
        before=engine.prepareWithPreferences({"current_power"=>150},settings,true,device,null);
        render(before);assertFrame(before,"green");
        fits=renderer.fitCount;geometry=renderer.geometryBuilds;packets=renderer.packetBuilds;
        engine._powerZones=ZoneMetadata.power([0,200,300,400,500,600],true);
        after=engine.prepareWithPreferences({"current_power"=>150},settings,true,device,null);
        render(after);assertFrame(after,"blue");
        Test.assertEqual("green",before[:values][0][ValueRecord.BAND]);Test.assertEqual("150",before[:values][0][ValueRecord.TEXT]);
        Test.assertEqual(fits,renderer.fitCount);Test.assertEqual(geometry,renderer.geometryBuilds);
        Test.assert(renderer.packetBuilds>packets);
        engine._powerZones=null;
        fallback=engine.prepareWithPreferences({"current_power"=>150},settings,true,device,null);
        render(fallback);assertFrame(fallback,null);
        Test.assertEqual("150",fallback[:values][0][ValueRecord.TEXT]);
    }
    function render(snapshot) {
        dc=new PresentationDrawDc(profileDrawWidth(),profileDrawHeight());
        for(var i=0;i<10;i+=1) { dc.paintEffects.add(true); }
        renderer.prepare(snapshot);renderer.layout(dc,settings);renderer.draw(dc,snapshot,settings);
    }
    function assertFrame(snapshot,semantic) {
        Test.assertEqual(Grid.capacity(DeviceProfile.DESIGN_ROWS,settings.enlarged),dc.records.size());
        for(var i=0;i<dc.records.size();i+=1) {
            var c=renderer._cells[i];var record=dc.records[i];var fill=record[:rectangles][1];
            var effective=FieldPresentation.effectiveNight(snapshot[:night],c[Cell.ENLARGED],settings.inverseEnlargedTheme);
            var expected=semantic==null?(effective?0x333333:0xCCCCCC):renderer.color(semantic);
            Test.assertEqual(c[Cell.X],fill[0]);Test.assertEqual(c[Cell.Y],fill[1]);
            Test.assertEqual(c[Cell.W],fill[2]);Test.assertEqual(renderer._labelBandHeight,fill[3]);
            Test.assertEqual(expected,record[:fills][1]);Test.assertEqual(2,record[:rectangles].size());
            Test.assertEqual(effective?Graphics.COLOR_BLACK:Graphics.COLOR_WHITE,record[:background]);
            Test.assertEqual("150",renderer._runs[i].text);Test.assertEqual(2,record[:texts].size());
            Test.assertEqual(c[Cell.Y]+renderer._labelBandHeight,record[:texts][0][:clip][1]+record[:texts][0][:clip][3]);
            Test.assert(record[:texts][1][:inkTop]>=c[Cell.Y]+renderer._headerHeight);
        }
    }
}

// Production snapshots and prepared packets: change coverage without sampling or layout changes.
(:testSupport)
class CoverageScenario {
    var props;var settings;var engine;var snapshot;var renderer;var dc;var fits;var geometry;var old;
    function initialize(index) {
        props={"a_big"=>index%3,"a_align"=>(index/3)%2,"a_theme"=>(index/6)%2==1?2:1,
            "a1"=>(index/12)%2==1?"grade":"elevation","a1_bg"=>1};
        settings=new DisplaySettings();settings.apply(props);engine=new SnapshotEngine();renderer=new FieldRenderer();
    }
    function prepare() {
        settings.apply(props);snapshot=engine.prepareWithPreferences({"elevation"=>123,"grade"=>3.4},settings,true,new PresentationDevice(false,true,false),new PresentationClock());
        renderer.prepare(snapshot);dc=new PresentationDrawDc(profileDrawWidth(),profileDrawHeight());renderer.layout(dc,settings);
        for(var i=0;i<10;i+=1) { dc.paintEffects.add(snapshot[:values][i][ValueRecord.BAND]!=null);dc.wholeEffects.add(snapshot[:values][i][ValueRecord.COVERAGE]==2); }
        renderer.draw(dc,snapshot,settings);Test.assert(renderer._cells.size()>0);
    }
    // DVS-6/SPEC-670: outline-font halo on API 4+, eight shifts on API 3; Off drops only the contour.
    function verifyHaloOption() {
        var packet=renderer._packets[0];
        Test.assertEqual(haloDraws()==2?2:5,packet.primary[6].size());Test.assertEqual(haloDraws()==2?2:5,packet.label[6].size());
        props["halo"]=false;settings.apply(props);Test.assertEqual(haloDraws()==2,settings.halo);
        renderer.releaseForSettingsReload();renderer.prepare(snapshot);renderer.layout(dc,settings);
        var plain=renderer._packets[0];
        if(haloDraws()==2) { Test.assertEqual(2,plain.primary[6].size());Test.assertEqual(2,plain.label[6].size()); }
        else { Test.assert(plain.primary[6]==null && plain.label[6]==null); }
        Test.assertEqual(packet.primary[0],plain.primary[0]);Test.assertEqual(packet.primary[1],plain.primary[1]);
        Test.assertEqual(packet.label[0],plain.label[0]);Test.assertEqual(packet.label[1],plain.label[1]);
        var shared=new DisplaySettings();shared.halo=false;settings.applySharedBank(props,"a",shared);
        Test.assertEqual(haloDraws()==2,settings.halo);
        props.remove("halo");settings.apply(props);Test.assert(settings.halo);
        renderer.releaseForSettingsReload();renderer.prepare(snapshot);renderer.layout(dc,settings);
        Test.assert(renderer._packets[0].primary[6]!=null);
    }
    function run() {
        prepare();old=snapshot[:values][0];fits=renderer.fitCount;geometry=renderer.geometryBuilds;
        Test.assert(renderer._packets[0].labelEffect);Test.assertEqual(1,dc.records[0][:rectangles].size()-1);
        props["a1_bg"]=2;prepare();
        Test.assertEqual(1,old[ValueRecord.COVERAGE]);Test.assertEqual(2,snapshot[:values][0][ValueRecord.COVERAGE]);
        Test.assertEqual(geometry,renderer.geometryBuilds);Test.assertEqual(fits,renderer.fitCount);Test.assert(!renderer._packets[0].labelEffect);
        Test.assert(renderer._packets[0].primary[6]!=null);
        if("grade".equals(settings.slots[0])) { Test.assert(snapshot[:values][0][ValueRecord.ANGLE]!=null); }
        else { Test.assertEqual(renderer.color(snapshot[:values][0][ValueRecord.BAND]),dc.records[0][:background]);Test.assertEqual(fits,renderer.fitCount); }
        props["a1_bg"]=1;prepare();Test.assert(renderer._runs[0].labelBand>0);
        Test.assert(snapshot[:values][0][ValueRecord.ANGLE]==null);Test.assert(renderer._packets[0].labelEffect);
        props["a1_bg"]=0;prepare();Test.assert(snapshot[:values][0][ValueRecord.BAND]==null);
        Test.assertEqual(1,dc.records[0][:rectangles].size());Test.assertEqual(geometry,renderer.geometryBuilds);
        props["a1_bg"]=2;prepare();verifyHaloOption();
    }
}
