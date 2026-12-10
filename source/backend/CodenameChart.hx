package backend;

import haxe.Json;
import haxe.io.Path;
import backend.Song.SwagSong;
import backend.Song.SwagSection;

typedef CneEvent = {name:String, time:Float, params:Array<Dynamic>};
typedef CneOut = {t:Float, list:Array<Array<String>>};

class CodenameChart
{
	public static function isChart(data:Dynamic):Bool
	{
		if (data == null || Type.typeof(data) != TObject)
			return false;
		return Reflect.hasField(data, 'strumLines') && Std.isOfType(Reflect.field(data, 'strumLines'), Array);
	}

	public static function isEventsFile(data:Dynamic):Bool
	{
		if (data == null || Type.typeof(data) != TObject || Reflect.hasField(data, 'strumLines'))
			return false;
		var ev:Dynamic = Reflect.field(data, 'events');
		if (!Std.isOfType(ev, Array))
			return false;
		var list:Array<Dynamic> = ev;
		if (list.length < 1)
			return false;
		var first:Dynamic = list[0];
		return first != null && Type.typeof(first) == TObject && Reflect.hasField(first, 'params');
	}

	public static function isEventDefinition(data:Dynamic):Bool
	{
		if (data == null || Type.typeof(data) != TObject)
			return false;
		if (Reflect.hasField(data, 'strumLines') || Reflect.hasField(data, 'events') || Reflect.hasField(data, 'notes'))
			return false;
		return Std.isOfType(Reflect.field(data, 'params'), Array);
	}

	static function num(v:Dynamic, def:Float):Float
	{
		if (v == null)
			return def;
		var f:Float = Std.parseFloat(Std.string(v));
		return Math.isNaN(f) ? def : f;
	}

	static function str(v:Dynamic):String
		return v == null ? '' : Std.string(v);

	static function flag(v:Dynamic, def:Bool):Bool
	{
		if (v == null)
			return def;
		var s:String = Std.string(v).toLowerCase();
		return s == 'true' || s == '1';
	}

	static function round2(v:Float):Float
		return Math.round(v * 100) / 100;

	static function readJson(path:String):Dynamic
	{
		try
		{
			if (!NativeFileSystem.exists(path))
				return null;
			var raw:String = NativeFileSystem.getContent(path);
			if (raw == null)
				return null;
			return Json.parse(raw);
		}
		catch (e:Dynamic) {}
		return null;
	}

	static function searchDirs(sourcePath:String):Array<String>
	{
		var dirs:Array<String> = [];
		var dir:String = Path.directory(sourcePath);
		if (dir != '')
		{
			dirs.push(dir);
			var parent:String = Path.directory(dir);
			if (parent != '')
				dirs.push(parent);
		}
		return dirs;
	}

	static function findMeta(sourcePath:String, diff:String):Dynamic
	{
		for (d in searchDirs(sourcePath))
		{
			for (f in ['meta-$diff.json', 'meta.json'])
			{
				var j:Dynamic = readJson('$d/$f');
				if (j != null && Type.typeof(j) == TObject)
					return j;
			}
		}
		return null;
	}

	static function findGlobalEvents(sourcePath:String):Array<Dynamic>
	{
		for (d in searchDirs(sourcePath))
		{
			var j:Dynamic = readJson('$d/events.json');
			if (j == null)
				continue;
			if (Std.isOfType(j, Array))
				return j;
			var ev:Dynamic = Reflect.field(j, 'events');
			if (Std.isOfType(ev, Array))
				return ev;
		}
		return [];
	}

	static function normalizeEvents(raw:Array<Dynamic>):Array<CneEvent>
	{
		var legacyNames:Map<Int, String> = [-1 => 'HScript Call', 0 => 'Unknown', 1 => 'Camera Movement', 2 => 'BPM Change', 3 => 'Alt Animation Toggle'];
		var out:Array<CneEvent> = [];
		for (e in raw)
		{
			if (e == null || Type.typeof(e) != TObject)
				continue;
			var name:String = str(Reflect.field(e, 'name'));
			if (name == '' && Reflect.hasField(e, 'type'))
			{
				var tn:String = legacyNames.get(Std.int(num(Reflect.field(e, 'type'), 0)));
				if (tn != null)
					name = tn;
			}
			if (name == '')
				continue;
			var params:Array<Dynamic> = [];
			var rawParams:Dynamic = Reflect.field(e, 'params');
			if (Std.isOfType(rawParams, Array))
			{
				var arr:Array<Dynamic> = rawParams;
				for (p in arr)
					params.push(p);
			}
			out.push({name: name, time: num(Reflect.field(e, 'time'), 0), params: params});
		}
		out.sort(function(a:CneEvent, b:CneEvent) return a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
		return out;
	}

	static function charForType(type:Int):String
		return type == 1 ? 'bf' : (type == 2 ? 'gf' : 'dad');

	static function convertEvent(ev:CneEvent, types:Array<Int>, scrollSpeed:Float, bpm:Float):Array<Array<String>>
	{
		var p:Array<Dynamic> = ev.params;
		switch (ev.name)
		{
			case 'Camera Movement' | 'BPM Change' | 'Alt Animation Toggle' | 'Time Signature Change':
				return null;
			case 'Add Camera Zoom':
				var amount:String = str(p[0]);
				var cam:String = str(p[1]);
				return [['Add Camera Zoom', cam == 'camGame' ? amount : '0', cam == 'camHUD' ? amount : '0']];
			case 'Play Animation':
				var idx:Int = Std.int(num(p[0], 0));
				var char:String = idx >= 0 && idx < types.length ? charForType(types[idx]) : 'dad';
				return [['Play Animation', str(p[1]), char]];
			case 'Scroll Speed Change':
				var tween:Bool = flag(p[0], false);
				var newSpeed:Float = num(p[1], scrollSpeed);
				var steps:Float = num(p[2], 4);
				var mult:Float = scrollSpeed > 0 ? round2(newSpeed / scrollSpeed) : 1;
				var time:Float = tween ? round2(steps * 60000 / bpm / 4 / 1000) : 0;
				return [['Change Scroll Speed', str(mult), str(time)]];
			case 'Camera Position':
				if (p.length >= 2)
					return [['Camera Follow Pos', str(p[0]), str(p[1])]];
		}

		var n:Int = p.length;
		var half:Int = Math.ceil(n / 2);
		var first:Array<String> = [];
		var second:Array<String> = [];
		for (i in 0...n)
			(i < half ? first : second).push(str(p[i]));
		return [[ev.name, first.join(','), second.join(',')]];
	}

	static function focusChar(type:Int):String
		return type == 1 ? '0' : (type == 2 ? '2' : '1');

	static function pushOut(out:Array<CneOut>, t:Float, items:Array<Array<String>>):Void
	{
		if (items == null)
			return;
		for (item in items)
		{
			var last:CneOut = out.length > 0 ? out[out.length - 1] : null;
			if (last != null && Math.abs(last.t - t) < 0.5)
				last.list.push(item);
			else
				out.push({t: t, list: [item]});
		}
	}

	static function toPsychEvents(out:Array<CneOut>):Array<Dynamic>
	{
		var res:Array<Dynamic> = [];
		for (o in out)
		{
			var list:Array<Dynamic> = [];
			for (item in o.list)
				list.push(item);
			res.push([o.t, list]);
		}
		return res;
	}

	public static function eventsFromFile(data:Dynamic):Array<Dynamic>
	{
		var raw:Array<Dynamic> = Reflect.field(data, 'events');
		var evts:Array<CneEvent> = normalizeEvents(raw);
		var out:Array<CneOut> = [];
		for (ev in evts)
		{
			if (ev.name == 'Camera Movement')
			{
				var idx:Int = Std.int(num(ev.params[0], 0));
				var type:Int = idx == 1 ? 1 : (idx == 2 ? 2 : 0);
				pushOut(out, ev.time, [['FocusCamera', focusChar(type), '']]);
				continue;
			}
			pushOut(out, ev.time, convertEvent(ev, [0, 1, 2], 2, 100));
		}
		return toPsychEvents(out);
	}

	public static function convertEventsFile(data:Dynamic):SwagSong
	{
		return {
			song: 'events',
			notes: [],
			events: eventsFromFile(data),
			bpm: 100,
			needsVoices: false,
			speed: 1,
			offset: 0,
			player1: 'bf',
			player2: 'dad',
			gfVersion: 'gf',
			stage: 'stage',
			format: 'psych_v1_cne'
		};
	}

	public static function eventDefinitionToText(name:String, def:Dynamic):String
	{
		var params:Array<Dynamic> = Reflect.field(def, 'params');
		if (params == null)
			params = [];
		var n:Int = params.length;
		var half:Int = Math.ceil(n / 2);
		var first:Array<String> = [];
		var second:Array<String> = [];
		for (i in 0...n)
		{
			var p:Dynamic = params[i];
			var pname:String = str(Reflect.field(p, 'name'));
			var ptype:String = str(Reflect.field(p, 'type'));
			var pdef:String = Reflect.hasField(p, 'defaultValue') ? str(Reflect.field(p, 'defaultValue')) : '';
			var desc:String = pname + ' (' + ptype + (pdef != '' ? ', default: ' + pdef : '') + ')';
			(i < half ? first : second).push(desc);
		}
		var lines:Array<String> = ['Converted from Codename Engine event: ' + name];
		lines.push('Parameters are separated with commas.');
		lines.push('Value 1: ' + (first.length > 0 ? first.join(', ') : '-'));
		lines.push('Value 2: ' + (second.length > 0 ? second.join(', ') : '-'));
		return lines.join('\n');
	}

	static function findSection(starts:Array<Float>, t:Float):Int
	{
		var lo:Int = 0;
		var hi:Int = starts.length - 1;
		while (lo < hi)
		{
			var mid:Int = (lo + hi + 1) >> 1;
			if (starts[mid] <= t)
				lo = mid;
			else
				hi = mid - 1;
		}
		return lo;
	}

	public static function convert(chart:Dynamic, ?nameForError:String, ?sourcePath:String):SwagSong
	{
		var sp:String = sourcePath != null ? sourcePath.replace('\\', '/') : null;
		var diffName:String = sp != null ? Path.withoutExtension(Path.withoutDirectory(sp)) : '';

		var meta:Dynamic = {};
		var fileMeta:Dynamic = sp != null ? findMeta(sp, diffName) : null;
		if (fileMeta != null)
			for (f in Reflect.fields(fileMeta))
				Reflect.setField(meta, f, Reflect.field(fileMeta, f));
		var inlineMeta:Dynamic = Reflect.field(chart, 'meta');
		if (inlineMeta != null && Type.typeof(inlineMeta) == TObject)
			for (f in Reflect.fields(inlineMeta))
				if (Reflect.field(inlineMeta, f) != null)
					Reflect.setField(meta, f, Reflect.field(inlineMeta, f));

		var songName:String = str(Reflect.field(meta, 'name'));
		if (songName == '' && sp != null)
		{
			var d:String = Path.directory(sp);
			if (Path.withoutDirectory(d) == 'charts')
				d = Path.directory(d);
			songName = Path.withoutDirectory(d);
		}
		if (songName == '')
			songName = nameForError != null ? nameForError : 'Unknown';

		var metaBpm:Float = num(Reflect.field(meta, 'bpm'), 100);
		var baseBeats:Float = num(Reflect.field(meta, 'beatsPerMeasure'), 4);
		if (baseBeats <= 0)
			baseBeats = 4;
		var scrollSpeed:Float = num(Reflect.field(chart, 'scrollSpeed'), 2);
		if (scrollSpeed <= 0)
			scrollSpeed = 2;

		var strumLines:Array<Dynamic> = Reflect.field(chart, 'strumLines');
		var types:Array<Int> = [];
		var firstChars:Array<String> = [];
		for (sl in strumLines)
		{
			types.push(Std.int(num(Reflect.field(sl, 'type'), 0)));
			var chars:Array<Dynamic> = Reflect.field(sl, 'characters');
			firstChars.push(chars != null && chars.length > 0 ? str(chars[0]) : '');
		}

		var player1:String = 'bf';
		var player2:String = 'dad';
		var gfVersion:String = 'gf';
		var foundP1:Bool = false;
		var foundP2:Bool = false;
		var foundGf:Bool = false;
		for (i in 0...types.length)
		{
			if (firstChars[i] == '')
				continue;
			if (types[i] == 1 && !foundP1)
			{
				player1 = firstChars[i];
				foundP1 = true;
			}
			else if (types[i] == 0 && !foundP2)
			{
				player2 = firstChars[i];
				foundP2 = true;
			}
			else if (types[i] == 2 && !foundGf)
			{
				gfVersion = firstChars[i];
				foundGf = true;
			}
		}

		var noteTypes:Array<Dynamic> = Reflect.field(chart, 'noteTypes');
		if (noteTypes == null)
			noteTypes = [];

		var rawEvents:Array<Dynamic> = [];
		var chartEvents:Dynamic = Reflect.field(chart, 'events');
		if (Std.isOfType(chartEvents, Array))
		{
			var ce:Array<Dynamic> = chartEvents;
			for (e in ce)
				rawEvents.push(e);
		}
		if (sp != null)
			for (e in findGlobalEvents(sp))
				rawEvents.push(e);
		var evts:Array<CneEvent> = normalizeEvents(rawEvents);

		var endTime:Float = 0;
		for (sl in strumLines)
		{
			var notes:Array<Dynamic> = Reflect.field(sl, 'notes');
			if (notes == null)
				continue;
			for (n in notes)
			{
				var e:Float = num(Reflect.field(n, 'time'), 0) + num(Reflect.field(n, 'sLen'), 0);
				if (e > endTime)
					endTime = e;
			}
		}
		for (ev in evts)
			if (ev.time > endTime)
				endTime = ev.time;

		var initBpm:Float = metaBpm;
		for (ev in evts)
			if (ev.name == 'BPM Change' && ev.time <= 1 && ev.params.length > 0)
				initBpm = num(ev.params[0], initBpm);
		if (initBpm <= 0)
			initBpm = 100;

		var curBpm:Float = initBpm;
		var beats:Float = baseBeats;
		var pendingBpm:Null<Float> = null;
		var pendingBeats:Null<Float> = null;
		var camTarget:Int = -1;
		var altStates:Map<Int, Bool> = new Map();
		var sections:Array<SwagSection> = [];
		var starts:Array<Float> = [];
		var out:Array<CneOut> = [];
		var ptr:Int = 0;
		var t:Float = 0;
		var guard:Int = 0;

		while ((t <= endTime || sections.length == 0) && guard < 20000)
		{
			guard++;
			var changed:Bool = false;
			if (pendingBpm != null)
			{
				if (pendingBpm != curBpm)
					changed = true;
				curBpm = pendingBpm;
				pendingBpm = null;
			}
			if (pendingBeats != null)
			{
				beats = pendingBeats;
				pendingBeats = null;
			}

			var half:Float = 60000 / curBpm / 8;
			while (ptr < evts.length && evts[ptr].time <= t + half)
			{
				var ev:CneEvent = evts[ptr];
				ptr++;
				switch (ev.name)
				{
					case 'BPM Change':
						var v:Float = num(ev.params[0], curBpm);
						if (v > 0 && v != curBpm)
						{
							curBpm = v;
							changed = true;
						}
					case 'Time Signature Change':
						var num1:Float = num(ev.params[0], beats);
						var den:Float = num(ev.params[1], 4);
						if (num1 > 0 && den > 0)
							beats = num1 * 4 / den;
					case 'Camera Movement':
						camTarget = Std.int(num(ev.params[0], 0));
					case 'Alt Animation Toggle':
						altStates.set(Std.int(num(ev.params[0], 0)), flag(ev.params[1], true));
					default:
						pushOut(out, ev.time, convertEvent(ev, types, scrollSpeed, curBpm));
				}
			}

			var camType:Int = (camTarget >= 0 && camTarget < types.length) ? types[camTarget] : 0;
			var alt:Bool = false;
			for (k in altStates.keys())
				if (altStates.get(k) && (k < 0 || k >= types.length || types[k] != 1))
					alt = true;

			sections.push({
				sectionNotes: [],
				sectionBeats: beats,
				mustHitSection: camType == 1,
				bpm: curBpm,
				changeBPM: changed,
				altAnim: alt,
				gfSection: camType == 2
			});
			starts.push(t);

			var t1:Float = t + beats * 60000 / curBpm;
			var half2:Float = 60000 / curBpm / 8;
			while (ptr < evts.length && evts[ptr].time < t1 - half2)
			{
				var ev:CneEvent = evts[ptr];
				ptr++;
				switch (ev.name)
				{
					case 'BPM Change':
						var v:Float = num(ev.params[0], curBpm);
						if (v > 0)
							pendingBpm = v;
					case 'Time Signature Change':
						var num1:Float = num(ev.params[0], beats);
						var den:Float = num(ev.params[1], 4);
						if (num1 > 0 && den > 0)
							pendingBeats = num1 * 4 / den;
					case 'Camera Movement':
						camTarget = Std.int(num(ev.params[0], 0));
						var mt:Int = (camTarget >= 0 && camTarget < types.length) ? types[camTarget] : 0;
						pushOut(out, ev.time, [['FocusCamera', focusChar(mt), '']]);
					case 'Alt Animation Toggle':
						altStates.set(Std.int(num(ev.params[0], 0)), flag(ev.params[1], true));
					default:
						pushOut(out, ev.time, convertEvent(ev, types, scrollSpeed, curBpm));
				}
			}
			t = t1;
		}

		var skippedKeys:Int = 0;
		for (si in 0...strumLines.length)
		{
			var sl:Dynamic = strumLines[si];
			var type:Int = types[si];
			var notes:Array<Dynamic> = Reflect.field(sl, 'notes');
			if (notes == null)
				continue;
			var keyCount:Int = Std.int(num(Reflect.field(sl, 'keyCount'), 4));
			if (keyCount != 4)
				skippedKeys++;
			for (n in notes)
			{
				var time:Float = num(Reflect.field(n, 'time'), 0);
				var id:Int = Std.int(num(Reflect.field(n, 'id'), 0));
				var sLen:Float = num(Reflect.field(n, 'sLen'), 0);
				var ti:Int = Std.int(num(Reflect.field(n, 'type'), 0));
				var ty:String = (ti > 0 && ti <= noteTypes.length) ? str(noteTypes[ti - 1]) : '';
				if (type == 2 && ty == '')
					ty = 'GF Sing';
				var s:SwagSection = sections[findSection(starts, time)];
				var lane:Int = id % 4;
				if (lane < 0)
					lane += 4;
				var data:Int = ((type == 1) == s.mustHitSection) ? lane : 4 + lane;
				var arr:Array<Dynamic> = [time, data, sLen];
				if (ty != '')
					arr.push(ty);
				s.sectionNotes.push(arr);
			}
		}
		if (skippedKeys > 0)
			trace('Codename chart $songName usa un numero de teclas distinto de 4, P-Slice solo soporta 4');

		for (s in sections)
			s.sectionNotes.sort(function(a:Dynamic, b:Dynamic) return a[0] < b[0] ? -1 : (a[0] > b[0] ? 1 : 0));

		return {
			song: songName,
			notes: sections,
			events: toPsychEvents(out),
			bpm: initBpm,
			needsVoices: Reflect.field(meta, 'needsVoices') != false,
			speed: scrollSpeed,
			offset: 0,
			player1: player1,
			player2: player2,
			gfVersion: gfVersion,
			stage: str(Reflect.field(chart, 'stage')) != '' ? str(Reflect.field(chart, 'stage')) : 'stage',
			format: 'psych_v1_cne'
		};
	}
}
