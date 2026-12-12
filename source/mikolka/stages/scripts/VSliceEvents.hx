
package mikolka.stages.scripts;

import haxe.Json;
using StringTools;
import flixel.util.FlxTimer;
import mikolka.funkin.custom.mobile.FullScreenScaleMode;
import objects.Character;
import objects.HealthIcon;

class VSliceEvents extends BaseStage {
    private var zoomTween:FlxTween;
    private var camTween:FlxTween;
    private var tempVocals:FlxSound;
    private var tempTarget:Character;
    private var tempTimer:FlxTimer;

    public static final NATIVE:Array<String> = ['FocusCamera', 'ZoomCamera', 'Zoom', 'ZoomEvent', 'PlayAnimation', 'ScrollSpeed', 'SetHealthIcon', 'Camera Movement', 'Camera Bop'];
    public static final JSON_EVENTS:Array<String> = ['FocusCamera', 'ZoomCamera', 'PlayAnimation', 'ScrollSpeed', 'SetHealthIcon'];
    static final vKey:EReg = ~/^v\d+$/;

    public static function orderedKeys(data:Dynamic):Array<String> {
        var keys:Array<String> = Reflect.fields(data);
        var allNumbered:Bool = keys.length > 0;
        for (key in keys)
            if (!vKey.match(key)) allNumbered = false;
        if (allNumbered)
            keys.sort(function(a:String, b:String):Int return Std.parseInt(a.substr(1)) - Std.parseInt(b.substr(1)));
        else
            keys.sort(function(a:String, b:String):Int return a < b ? -1 : (a > b ? 1 : 0));
        return keys;
    }

    public static function flattenValues(eventName:String, value1:String, value2:String):Array<String> {
        if (value1 == null || JSON_EVENTS.contains(eventName)) return [value1, value2];
        var trimmed:String = value1.trim();
        if (trimmed.length < 2 || trimmed.charAt(0) != '{') return [value1, value2];
        var parsed:Dynamic = null;
        try {
            parsed = Json.parse(trimmed);
        } catch (e:Dynamic) {
            return [value1, value2];
        }
        if (parsed == null || Type.typeof(parsed) != TObject) return [value1, value2];
        var parts:Array<String> = [];
        for (key in orderedKeys(parsed)) {
            var item:Dynamic = Reflect.field(parsed, key);
            if (item != null && !(Std.isOfType(item, String) || Std.isOfType(item, Float) || Std.isOfType(item, Bool)))
                return [value1, value2];
            parts.push(item == null ? '' : Std.string(item));
        }
        return [parts.join(','), value2 == null ? '' : value2];
    }

    override function eventCalled(eventName:String, value1:String, value2:String, flValue1:Null<Float>, flValue2:Null<Float>, strumTime:Float) {
        #if js
        // I hate you JS part 2
        value1 = Std.string(value1);
        value2 = Std.string(value1);
        #end
        switch (eventName){
            case 'FocusCamera':
                focusCameraEvent(value1, value2);
            case 'ZoomCamera':
                zoomCameraEvent(value1, value2);
            case 'Zoom' | 'ZoomEvent':
                zoomEvent(value1, value2);
            case 'Camera Movement':
                cameraMovementEvent(value1, value2);
            case 'Camera Bop':
                cameraBopEvent(value1);
            case 'PlayAnimation':
                playAnimationEvent(value1, value2);
            case 'ScrollSpeed':
                scrollSpeedEvent(value1, value2);
            case 'SetHealthIcon':
                setHealthIconEvent(value1, value2);
            case 'Vslice Scroll Speed':
				if (game.songSpeedType != "constant")
				{
					if(flValue1 == null) flValue1 = 1;
					if(flValue2 == null) flValue2 = 0;

					var newValue:Float = ClientPrefs.getGameplaySetting('scrollspeed',1.0) * flValue1;
					if(flValue2 <= 0)
						game.songSpeed = newValue;
					else
						game.songSpeedTween = FlxTween.tween(game, {songSpeed: newValue}, flValue2 / game.playbackRate, {ease: FlxEase.quadInOut, onComplete:
							function (twn:FlxTween)
							{
								game.songSpeedTween = null;
							}
						});
				}
            case 'Set Camera Bopping': //P-slice event notes
				var val1 = Std.parseFloat(value1);
				var val2 = Std.parseFloat(value2);
				game.camZoomingMult = !Math.isNaN(val2) ? val2 : 1;
				game.camZoomingFrequency = !Math.isNaN(val1) ? val1 : 4;
            case 'Target Camera': //P-slice event notes val1: char val2: x,y,dur,ease
                var keyValues = value2.split(",");
                if(keyValues.length != 4) {
                    trace("INVALID EVENT VALUE");
                    return;
                }
                var ease = keyValues.pop().toLowerCase();
                var floaties = keyValues.map(s -> Std.parseFloat(s));
                if(mikolka.funkin.utils.ArrayTools.findIndex(floaties,s -> Math.isNaN(s)) != -1) {
                    trace("INVALID FLOATIES");
                    return;
                }
                @:privateAccess
                game.isCameraOnForcedPos = true;

                var targetx = floaties[0];
                var targety = floaties[1];
                var dur = floaties[2]*(Conductor.stepCrochet/1000);
                switch (value1){
                    case "bf"|"0":{
                        targetx += game.boyfriend.getMidpoint().x -100 - boyfriend.cameraPosition[0] + game.boyfriendCameraOffset[0];
                        targety += game.boyfriend.getMidpoint().y -100 + boyfriend.cameraPosition[1] + game.boyfriendCameraOffset[1];
                    }
                    case "dad"|"1":{
                        targetx += game.dad.getMidpoint().x +150 + dad.cameraPosition[0] + game.opponentCameraOffset[0];
                        targety += game.dad.getMidpoint().y -100 + dad.cameraPosition[1] + game.opponentCameraOffset[1];
                    }
                    case "gf"|"2":{
                        targetx += game.gf.getMidpoint().x + gf.cameraPosition[0] - game.girlfriendCameraOffset[0];
                        targety += game.gf.getMidpoint().y + gf.cameraPosition[1] - game.girlfriendCameraOffset[1];
                    }
                }

                if(ease == "classic" || ease == "instant"){
                    game.camFollow.x = targetx;
                    game.camFollow.y = targety;
                    if(ease == "instant") FlxG.camera.snapToTarget();
                }
                else{
                    #if LEGACY_PSYCH
                    var easeFunc = FunkinLua.getFlxEaseByString(ease);
                    #else
                    var easeFunc = psychlua.LuaUtils.getTweenEaseByString(ease);
                    #end
                    camTween?.cancel();
                    camTween = FlxTween.tween(game.camFollow,{x:targetx,y:targety},dur,{
                        ease: easeFunc,
                        onComplete: s -> {
                            camTween = null;
                        }
                    });
                }
			case 'Zoom Camera': //defaultCamZoom
				var keyValues = value1.split(",");
				if(keyValues.length != 2) {
					trace("INVALID EVENT VALUE");
					return;
				}
				var floaties = keyValues.map(s -> Std.parseFloat(s));
				if(mikolka.funkin.utils.ArrayTools.findIndex(floaties,s -> Math.isNaN(s)) != -1) {
					trace("INVALID FLOATIES");
					return;
				}
				#if LEGACY_PSYCH
                var easeFunc = FunkinLua.getFlxEaseByString(value2);
                #else
                var easeFunc = psychlua.LuaUtils.getTweenEaseByString(value2);
                #end
				if(zoomTween != null) zoomTween.cancel();
				var targetZoom = floaties[1]*game.defaultStageZoom;
				zoomTween = FlxTween.tween(this,{ defaultCamZoom:targetZoom},(Conductor.stepCrochet/1000)*floaties[0],{
					onStart: (x) ->{
						//camZooming = false;
						game.camZoomingDecay = 7;
					},
					ease: easeFunc,
					onComplete: (x) ->{
						defaultCamZoom = targetZoom;
						game.camZoomingDecay = 1;
						//camZooming = true;
						zoomTween = null;
					}
				});
        }
    }

    static var cfg:Dynamic = null;

    override function create() {
        cfg = null;
        try {
            var song:String = Paths.formatToSongPath(PlayState.SONG.song);
            var raw:String = Paths.getTextFromFile('data/$song/vslice-camera.json');
            if (raw != null && raw.trim().length > 0) cfg = Json.parse(raw);
        } catch (e:Dynamic) {
            cfg = null;
        }
    }

    static function readData(event:String, value1:String, value2:String):Dynamic {
        return readLegacy(event, value1, value2);
    }

    static function charIndex(data:Dynamic, def:Int):Int {
        var value:Dynamic = Reflect.field(data, 'char');
        if (value == null) return def;
        var s:String = Std.string(value).trim().toLowerCase();
        switch (s) {
            case 'bf' | 'boyfriend' | 'player' | 'player1':
                return 0;
            case 'dad' | 'opponent' | 'enemy' | 'player2':
                return 1;
            case 'gf' | 'girlfriend':
                return 2;
            case 'position' | 'pos' | 'origin' | 'none':
                return -1;
        }
        var parsed:Float = Std.parseFloat(s);
        return Math.isNaN(parsed) ? def : Std.int(parsed);
    }

    static function splitValues(value:String):Array<String> {
        var result:Array<String> = [];
        if (value == null) return result;
        var trimmed:String = value.trim();
        if (trimmed.length == 0) return result;
        for (part in trimmed.split(',')) result.push(part.trim());
        return result;
    }

    static function pick(values:Array<String>, index:Int):Null<String> {
        if (index < 0 || index >= values.length) return null;
        var token:String = values[index];
        if (token == null || token.length == 0 || token.toUpperCase() == 'X') return null;
        return token;
    }

    static function setIf(data:Dynamic, key:String, token:Null<String>):Void {
        if (token != null) Reflect.setField(data, key, token);
    }

    static function setEase(data:Dynamic, token:Null<String>):Void {
        if (token == null) return;
        var upper:String = token.toUpperCase();
        if (upper.startsWith('CLASSIC')) Reflect.setField(data, 'ease', 'CLASSIC');
        else if (upper.startsWith('INSTANT')) Reflect.setField(data, 'ease', 'INSTANT');
        else Reflect.setField(data, 'ease', token);
    }

    public static function readLegacy(event:String, value1:String, value2:String):Dynamic {
        var data:Dynamic = {};
        var a:Array<String> = splitValues(value1);
        var b:Array<String> = splitValues(value2);
        switch (event) {
            case 'FocusCamera':
                setIf(data, 'char', pick(a, 0));
                if (b.length >= 3) {
                    setIf(data, 'duration', pick(b, 0));
                    setIf(data, 'y', pick(b, 1));
                    setIf(data, 'x', pick(b, 2));
                    setEase(data, pick(b, 3));
                } else {
                    setIf(data, 'x', pick(a, 1));
                    setIf(data, 'y', pick(a, 2));
                    setIf(data, 'duration', pick(b, 0));
                    setEase(data, pick(b, 1));
                }
            case 'ZoomCamera':
                setIf(data, 'zoom', pick(a, 0));
                setIf(data, 'mode', pick(a, 1));
                setIf(data, 'widescreenScaleX', pick(a, 2));
                setIf(data, 'widescreenScaleY', pick(a, 3));
                setIf(data, 'duration', pick(b, 0));
                setEase(data, pick(b, 1));
                setIf(data, 'mode', pick(b, 2));
            case 'ScrollSpeed':
                setIf(data, 'scroll', pick(a, 0));
                setIf(data, 'duration', pick(a, 1));
                setEase(data, pick(a, 2));
                setIf(data, 'strumline', pick(b, 0));
                setIf(data, 'absolute', pick(b, 1));
            case 'PlayAnimation':
                setIf(data, 'target', pick(a, 0));
                setIf(data, 'anim', pick(b, 0));
                setIf(data, 'force', pick(b, 1));
            case 'SetHealthIcon':
                setIf(data, 'char', pick(a, 0));
                setIf(data, 'id', pick(b, 0));
        }
        return data;
    }

    static function num(data:Dynamic, key:String, def:Float):Float {
        var value:Dynamic = Reflect.field(data, key);
        if (value == null) return def;
        var parsed:Float = Std.parseFloat(Std.string(value));
        return Math.isNaN(parsed) ? def : parsed;
    }

    static function text(data:Dynamic, key:String, def:String):String {
        var value:Dynamic = Reflect.field(data, key);
        return value == null ? def : Std.string(value);
    }

    static function flag(data:Dynamic, key:String, def:Bool):Bool {
        var value:Dynamic = Reflect.field(data, key);
        if (value == null) return def;
        var s:String = Std.string(value).toLowerCase();
        return s == 'true' || s == '1';
    }

    static function easeFunc(ease:String, dir:String):Null<Float->Float> {
        var lower:String = ease.toLowerCase();
        var suffix:String = dir;
        if (lower == 'linear' || lower.endsWith('in') || lower.endsWith('out')) suffix = '';
        var fn:Null<Float->Float> = Reflect.getProperty(FlxEase, ease + suffix);
        if (fn == null) {
            var wanted:String = (ease + suffix).toLowerCase();
            for (name in Type.getClassFields(FlxEase)) {
                if (name.toLowerCase() == wanted) {
                    fn = Reflect.getProperty(FlxEase, name);
                    break;
                }
            }
        }
        if (fn == null) fn = FlxEase.linear;
        return fn;
    }

    static function stepsToSeconds(steps:Float):Float {
        return Conductor.stepCrochet * steps / 1000;
    }

    function focusCameraEvent(value1:String, value2:String):Void {
        var data:Dynamic = readData('FocusCamera', value1, value2);
        var char:Int = charIndex(data, 0);
        var targetX:Float = num(data, 'x', 0);
        var targetY:Float = num(data, 'y', 0);
        var duration:Float = num(data, 'duration', 4);
        var ease:String = text(data, 'ease', 'CLASSIC');
        var easeDir:String = text(data, 'easeDir', 'In');

        if (char >= 0 && char <= 2) {
            if (cfg != null) {
                if (flag(cfg, 'swapXY', false)) {
                    var swap:Float = targetX;
                    targetX = targetY;
                    targetY = swap;
                }
                var factor:Float = num(cfg, 'offsetScale', 1);
                targetX *= factor;
                targetY *= factor;
            }
            var point = game.getCameraFocusPoint(char);
            if (point == null) return;
            targetX += point.x;
            targetY += point.y;
            point.put();
            if (cfg != null && flag(cfg, 'pureBase', false)) {
                switch (char) {
                    case 0:
                        targetX += 100;
                        targetY += 100;
                    case 1:
                        targetX -= 150;
                        targetY += 100;
                }
            }
            if (cfg != null) {
                var fix:Dynamic = Reflect.field(cfg, ['bf', 'dad', 'gf'][char]);
                if (fix != null && Std.isOfType(fix, Array)) {
                    var fixArr:Array<Dynamic> = cast fix;
                    if (fixArr.length > 1) {
                        targetX += Std.parseFloat(Std.string(fixArr[0]));
                        targetY += Std.parseFloat(Std.string(fixArr[1]));
                    }
                }
            }
        }

        if (ease == 'CLASSIC') {
            game.cancelCameraFollowTween();
            game.resetCameraFollow(false);
            game.isCameraOnForcedPos = true;
            game.camFollow.setPosition(targetX, targetY);
        } else if (ease == 'INSTANT') {
            game.tweenCameraToPosition(targetX, targetY, 0);
        } else {
            var fn = easeFunc(ease, easeDir);
            if (fn == null) return;
            game.tweenCameraToPosition(targetX, targetY, stepsToSeconds(duration), fn);
        }
    }

    static final cneEases:Array<String> = ['linear', 'back', 'bounce', 'circ', 'cube', 'elastic', 'expo', 'quad', 'quart', 'quint', 'sine', 'smoothstep', 'smootherstep'];

    function cameraMovementEvent(value1:String, value2:String):Void {
        var tokens:Array<String> = splitValues(value1).concat(splitValues(value2));
        var target:Int = 0;
        var tween:Bool = true;
        var ease:String = 'CLASSIC';
        var easeDir:String = 'In';
        var numbers:Array<Float> = [];
        for (i in 0...tokens.length) {
            var token:String = tokens[i];
            if (token.length == 0) continue;
            var lower:String = token.toLowerCase();
            var parsed:Float = Std.parseFloat(token);
            if (i == 0 && !Math.isNaN(parsed)) target = Std.int(parsed);
            else if (lower == 'true') tween = true;
            else if (lower == 'false') tween = false;
            else if (lower.startsWith('classic')) ease = 'CLASSIC';
            else if (cneEases.contains(lower)) ease = token;
            else if (lower == 'in') easeDir = 'In';
            else if (lower == 'out') easeDir = 'Out';
            else if (lower == 'inout') easeDir = 'InOut';
            else if (!Math.isNaN(parsed)) numbers.push(parsed);
        }
        var steps:Float = numbers.length > 0 ? numbers[0] : 4;
        var offsetX:Float = numbers.length > 1 ? numbers[1] : 0;
        var offsetY:Float = numbers.length > 2 ? numbers[2] : 0;

        var char:Int = target == 1 ? 0 : (target == 2 ? 2 : 1);
        var point = game.getCameraFocusPoint(char);
        if (point == null) return;
        var targetX:Float = point.x + offsetX;
        var targetY:Float = point.y + offsetY;
        point.put();

        if (!tween) {
            game.tweenCameraToPosition(targetX, targetY, 0);
        } else if (ease == 'CLASSIC') {
            game.cancelCameraFollowTween();
            game.resetCameraFollow(false);
            game.isCameraOnForcedPos = true;
            game.camFollow.setPosition(targetX, targetY);
        } else {
            game.tweenCameraToPosition(targetX, targetY, stepsToSeconds(steps), easeFunc(ease, easeDir));
        }
    }

    function cameraBopEvent(value1:String):Void {
        if (!ClientPrefs.data.camZooms) return;
        var amount:Float = Std.parseFloat(value1);
        if (Math.isNaN(amount)) amount = 0.1;
        game.camZooming = true;
        FlxG.camera.zoom += game.defaultCamZoom * 0.015 * amount;
        game.camHUD.zoom += 0.03 * amount;
    }

    function zoomCameraEvent(value1:String, value2:String):Void {
        var data:Dynamic = readData('ZoomCamera', value1, value2);
        var zoom:Float = num(data, 'zoom', 1);
        var scaleX:Float = num(data, 'widescreenScaleX', 0);
        var scaleY:Float = num(data, 'widescreenScaleY', 0);
        var duration:Float = num(data, 'duration', 4);
        var defaultMode:String = cfg != null ? text(cfg, 'zoomMode', 'direct') : 'direct';
        var direct:Bool = text(data, 'mode', defaultMode) == 'direct';
        var ease:String = text(data, 'ease', 'linear');
        var easeDir:String = text(data, 'easeDir', 'In');

        var wide = FullScreenScaleMode.wideScale;
        var scaledZoom:Float = zoom + zoom * ((wide.x - 1) * scaleX + (wide.y - 1) * scaleY);

        var stageZoom:Float = cfg != null ? num(cfg, 'stageZoom', 0) : 0;
        if (!direct && stageZoom > 0 && FlxCamera.defaultZoom > 0) {
            scaledZoom = scaledZoom * stageZoom / FlxCamera.defaultZoom;
            direct = true;
        }

        if (ease == 'INSTANT') {
            game.tweenCameraZoom(scaledZoom, 0, direct);
        } else {
            var fn = easeFunc(ease, easeDir);
            if (fn == null) return;
            game.tweenCameraZoom(scaledZoom, stepsToSeconds(duration), direct, fn);
        }
    }

    function zoomEvent(value1:String, value2:String):Void {
        var tokens:Array<String> = splitValues(value1).concat(splitValues(value2));
        var add:Float = 0.075;
        var steps:Float = 4;
        var type:String = 'cube';
        var dir:String = 'Out';
        var camName:String = 'camGame';

        var t:Null<String> = pick(tokens, 0);
        if (t != null && !Math.isNaN(Std.parseFloat(t))) add = Std.parseFloat(t);
        t = pick(tokens, 1);
        if (t != null && !Math.isNaN(Std.parseFloat(t))) steps = Std.parseFloat(t);
        t = pick(tokens, 2);
        if (t != null) type = t;
        t = pick(tokens, 3);
        if (t != null) dir = t;
        t = pick(tokens, 4);
        if (t != null) camName = t;

        var instant:Bool = type.toLowerCase() == 'instant' || steps <= 0;
        var fn:Null<Float->Float> = instant ? null : easeFunc(type, dir);

        if (camName == 'camGame') {
            var target:Float = game.defaultCamZoom + add;
            game.tweenCameraZoom(target / FlxCamera.defaultZoom, instant ? 0 : stepsToSeconds(steps), true, fn);
            return;
        }

        var cam:FlxCamera = camName == 'camHUD' ? game.camHUD : (camName == 'camOther' ? game.camOther : null);
        if (cam == null) return;
        var targetZoom:Float = cam.zoom + add;
        FlxTween.cancelTweensOf(cam, ['zoom']);
        if (instant) cam.zoom = targetZoom;
        else FlxTween.tween(cam, {zoom: targetZoom}, stepsToSeconds(steps) / game.playbackRate, {ease: fn});
    }

    function playAnimationEvent(value1:String, value2:String):Void {
        var data:Dynamic = readData('PlayAnimation', value1, value2);
        var targetName:String = text(data, 'target', 'boyfriend');
        var anim:String = text(data, 'anim', 'idle');
        var force:Bool = flag(data, 'force', false);

        var target:Dynamic = null;
        var vocals:FlxSound = null;
        switch (targetName) {
            case 'boyfriend' | 'bf' | 'player':
                target = game.boyfriend;
                vocals = game.vocals;
            case 'dad' | 'opponent':
                target = game.dad;
                vocals = game.opponentVocals;
            case 'girlfriend' | 'gf':
                target = game.gf;
            default:
                target = game.getLuaObject(targetName);
        }

        if (target == null) return;

        if (Std.isOfType(target, Character)) {
            var char:Character = cast target;
            if (!force && char.specialAnim) return;
            if (!char.hasAnimation(anim)) return;

            if (force && vocals != null) {
                if (vocals.volume == 0) {
                    vocals.volume = 1;
                    tempVocals = vocals;
                }
                tempTarget = char;
                if (tempTimer == null) tempTimer = new FlxTimer();
                tempTimer.start(0.05, checkTempVocals, 0);
            }

            char.playAnim(anim, force);
            char.specialAnim = force;
        } else {
            var sprite:FlxSprite = cast target;
            if (sprite.animation != null) sprite.animation.play(anim, force);
        }
    }

    function checkTempVocals(timer:FlxTimer):Void {
        if (tempTarget != null && tempTarget.specialAnim) return;
        if (tempVocals != null) tempVocals.volume = 0;
        tempVocals = null;
        tempTarget = null;
        timer.cancel();
    }

    function scrollSpeedEvent(value1:String, value2:String):Void {
        if (game.songSpeedType == 'constant') return;

        var data:Dynamic = readData('ScrollSpeed', value1, value2);
        if (Reflect.fields(data).length == 0) return;
        var scroll:Float = num(data, 'scroll', 1);
        var duration:Float = num(data, 'duration', 4);
        var ease:String = text(data, 'ease', 'linear');
        var easeDir:String = text(data, 'easeDir', 'In');
        var strumline:String = text(data, 'strumline', 'both');
        var absolute:Bool = flag(data, 'absolute', false);

        if (!absolute) scroll = scroll * PlayState.SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed');

        var names:Array<String> = strumline == 'both' ? ['playerStrumline', 'opponentStrumline'] : [strumline + 'Strumline'];

        if (ease == 'INSTANT') {
            game.tweenScrollSpeed(scroll, 0, null, names);
        } else {
            var fn = easeFunc(ease, easeDir);
            if (fn == null) return;
            game.tweenScrollSpeed(scroll, stepsToSeconds(duration), fn, names);
        }
    }

    function setHealthIconEvent(value1:String, value2:String):Void {
        var data:Dynamic = readData('SetHealthIcon', value1, value2);
        var char:Int = Std.int(num(data, 'char', 0));
        var id:String = text(data, 'id', 'face');

        var icon:HealthIcon = char == 0 ? game.iconP1 : (char == 1 ? game.iconP2 : null);
        if (icon == null) return;

        icon.configure(id, num(data, 'scale', 1), flag(data, 'flipX', false), flag(data, 'isPixel', false), flag(data, 'shouldBop', true),
            num(data, 'offsetX', 0), num(data, 'offsetY', 0));
        icon.y = game.healthBar.y - icon.restWidth / 2;
        game.health = game.health;
    }
}
