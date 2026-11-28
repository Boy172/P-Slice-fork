package states.editors.content;

import backend.Song;
import backend.Difficulty;

import flixel.math.FlxMath;
import flixel.util.FlxSort;

// Chart
typedef VSliceChart =
{
	var scrollSpeed:Dynamic;	// Map<String, Float>
	var events:Array<VSliceEvent>;
	var notes:Dynamic;			// Map<String, Array<VSliceNote>>
	var generatedBy:String;
	var version:String;
}

typedef VSliceNote =
{
	var t:Float;					// Strum time
	var d:Int;						// Note data
	@:optional var l:Null<Float>;	// Sustain Length
	@:optional var k:String;		// Note type
}

typedef VSliceEvent =
{
	var t:Float;	//Strum time
	var e:String;	//Event name
	var v:Dynamic;	//Values
}

// Metadata
typedef VSliceMetadata = 
{
	var songName:String;
	var artist:String;
	var charter:String;
	var playData:VSlicePlayData;

	var timeFormat:String;
	var timeChanges:Array<VSliceTimeChange>;
	var generatedBy:String;
	var version:String;
}

typedef VSlicePlayData =
{
	var difficulties:Array<String>;
	var characters:VSliceCharacters;
	var noteStyle:String;
	var stage:String;
}

typedef VSliceCharacters =
{
	var player:String;
	var girlfriend:String;
	var opponent:String;
}

typedef VSliceTimeChange =
{
	var t:Float;
	var bpm:Float;
}

typedef PsychEventChart = {
	var events:Array<Dynamic>;
	var format:String;
}

// Package
typedef VSlicePackage =
{
	var chart:VSliceChart;
	var metadata:VSliceMetadata;
}

typedef PsychPackage =
{
	var difficulties:Map<String, SwagSong>;
	var events:PsychEventChart;
}

class VSlice
{
	public static final metadataVersion = '2.2.3';
	public static final chartVersion = '2.0.0';
	public static function convertToPsych(chart:VSliceChart, metadata:VSliceMetadata):PsychPackage
	{
		var songDifficulties:Map<String, SwagSong> = [];
		var timeChanges:Array<VSliceTimeChange> = cast metadata.timeChanges;
		timeChanges.sort(sortByTime);
		
		var songBpm:Float = timeChanges[0].bpm;
		timeChanges.shift();

		var stage:String = metadata.playData.stage;
		switch(stage) //Psych and VSlice use different names for some stages
		{
			case 'mainStage':
				stage = 'stage';
			case 'spookyMansion':
				stage = 'spooky';
			case 'phillyTrain':
				stage = 'philly';
			case 'limoRide':
				stage = 'limo';
			case 'mallXmas':
				stage = 'mall';
			case 'tankmanBattlefield':
				stage = 'tank';
		}
		var lastNoteTime:Float = 0;
		var notesMap:Map<String, Dynamic> = [];
		for (diff in metadata.playData.difficulties)
		{
			var notes:Array<VSliceNote> = cast Reflect.field(chart.notes, diff);
			if(notes == null) notes = [];
			notes.sort(sortByTime);

			notesMap.set(diff, notes);

			var lastNote:Dynamic = notes[notes.length - 1];
			if(notes.length > 0 && lastNote.t > lastNoteTime)
				lastNoteTime = lastNote.t;
		}

		var sectionMustHits:Array<Bool> = [];

		var focusCameraEvents:Array<Dynamic> = [];
		var allEvents:Array<Dynamic> = chart.events;
		if(allEvents != null && allEvents.length > 0)
		{
			var time:Float = 0;
			allEvents.sort(sortByTime);

			focusCameraEvents = allEvents.filter((event:Dynamic) -> event.e == 'FocusCamera' && (event.v == 0 || event.v == 1 || event.v.char != null));
			if(focusCameraEvents.length > 0)
			{
				var focusEventNum:Int = 0;
				var lastMustHit:Bool = false;
				while(time < focusCameraEvents[focusCameraEvents.length - 1].t)
				{
					var bpm:Float = songBpm;
					var sectionTime:Float = 0;
					if(timeChanges.length > 0)
					{
						for (bpmChange in timeChanges)
						{
							if(time < bpmChange.t) break;
							bpm = bpmChange.bpm;
						}
					}

					for (i in focusEventNum...focusCameraEvents.length)
					{
						var focusEvent:VSliceEvent = focusCameraEvents[i];
						if(time+1 < focusEvent.t)
						{
							focusEventNum = i;
							break;
						}
						
						var char:Dynamic = focusEvent.v.char;
						if(char != null)
							char = Std.string(char);
						else
							char = Std.string(focusEvent.v);

						if(char == null) char = '1';
						lastMustHit = (char == '0');
					}
					sectionMustHits.push(lastMustHit);
					sectionTime = Conductor.calculateCrochet(bpm) * 4;
					time += sectionTime;
				}
			}
		}
		if(sectionMustHits.length < 1) sectionMustHits.push(false);

		var baseSections:Array<SwagSection> = [];
		var sectionTimes:Array<Float> = [];
		var bpm:Float = songBpm;
		var lastBpm:Float = songBpm;
		var time:Float = 0;
		while (time < lastNoteTime)
		{
			var sectionTime:Float = 0;
			if(timeChanges.length > 0)
			{
				for (bpmChange in timeChanges)
				{
					if(time < bpmChange.t) break;
					bpm = bpmChange.bpm;
				}
			}
			sectionTime = Conductor.calculateCrochet(bpm) * 4;
			sectionTimes.push(time);
			time += sectionTime;

			var sec:SwagSection = emptySection();
			sec.mustHitSection = sectionMustHits[baseSections.length >= sectionMustHits.length ? sectionMustHits.length - 1 : baseSections.length];
			if(lastBpm != bpm)
			{
				sec.changeBPM = true;
				sec.bpm = bpm;
				lastBpm = bpm;
			}
			baseSections.push(sec);
		}
		//trace('sections: ${baseSections.length}, max time: $time, note: $lastNoteTime');

		// create sections based on how much time there is until the last note
		for (diff in metadata.playData.difficulties)
		{
			var scrollSpeed:Float = Reflect.hasField(chart.scrollSpeed, diff) ? Reflect.field(chart.scrollSpeed, diff) : Reflect.field(chart.scrollSpeed, 'default');
			var notes:Array<VSliceNote> = notesMap.get(diff);

			var sectionData:Array<SwagSection> = [];
			for (section in baseSections) //clone sections
			{
				var sec:SwagSection = emptySection();
				sec.mustHitSection = section.mustHitSection;
				if(Reflect.hasField(section, 'changeBPM'))
				{
					sec.changeBPM = section.changeBPM;
					sec.bpm = section.bpm;
				}
				sectionData.push(sec);
			}

			var noteSec:Int = 0;
			var time:Float = 0;
			for (note in notes)
			{
				while(noteSec + 1 < sectionTimes.length && sectionTimes[noteSec + 1] <= note.t)
					noteSec++;

				var psychNote:Array<Dynamic> = [note.t, note.d, (note.l != null ? note.l : 0)];
				if(note.k != null && note.k.length > 0 && note.k != 'normal') psychNote.push(note.k);

				if(sectionData[noteSec] != null)
					sectionData[noteSec].sectionNotes.push(psychNote);
			}

			var swagSong:SwagSong = {
				song: metadata.songName,
				notes: sectionData,
				events: [],
				bpm: songBpm,
				needsVoices: true, //There's no value on V-Slice to identify if there are vocals as it checks automatically
				speed: scrollSpeed,
				offset: 0,
			
				player1: metadata.playData.characters.player,
				player2: metadata.playData.characters.opponent,
				gfVersion: metadata.playData.characters.girlfriend,
				stage: stage,
				format: 'psych_v1_convert'
			}

			Reflect.setField(swagSong, 'artist', metadata.artist);
			Reflect.setField(swagSong, 'charter', metadata.charter);
			Reflect.setField(swagSong, 'generatedBy', 'Psych Engine v${MainMenuState.psychEngineVersion} - Chart Editor V-Slice Importer');
			songDifficulties.set(diff, swagSong);
		}
		var pack:PsychPackage = {difficulties: songDifficulties, events: null};

		var fileEvents:Array<Dynamic> = [];
		var remainingEvents:Array<Dynamic> = allEvents;
		if(remainingEvents.length > 0)
		{
			for (num => event in remainingEvents)
			{
				if(event == null || event.e == null) continue;
				fileEvents.push([event.t, [eventFields(event)]]);
			}
			fileEvents.sort(sortByTime);
			pack.events = {events: fileEvents, format: 'psych_v1_convert'};
		}
		return pack;
	}

	static final fullDataEvents:Array<String> = ['FocusCamera', 'ZoomCamera', 'PlayAnimation', 'ScrollSpeed', 'SetHealthIcon'];
	static final characterNames:Array<String> = ['bf', 'dad', 'gf'];

	static function isSimple(value:Dynamic):Bool
	{
		return value == null || Std.isOfType(value, String) || Std.isOfType(value, Float) || Std.isOfType(value, Bool);
	}

	static function fieldText(data:Dynamic, key:String, fallback:String):String
	{
		if(data == null || !Reflect.hasField(data, key)) return fallback;
		var value:Dynamic = Reflect.field(data, key);
		return value == null ? fallback : Std.string(value);
	}

	static function characterName(value:Dynamic):String
	{
		var index:Int = Std.int(Std.parseFloat(Std.string(value)));
		if(index >= 0 && index < characterNames.length) return characterNames[index];
		return 'bf';
	}

	static function characterIndex(value:String):Int
	{
		return switch(value.trim().toLowerCase())
		{
			case 'dad' | 'opponent' | '1': 1;
			case 'gf' | 'girlfriend' | '2': 2;
			default: 0;
		}
	}

	static final eventKeys:Map<String, Array<String>> = [
		'FocusCamera' => ['char', 'x', 'y', 'duration', 'ease', 'easeDir'],
		'ZoomCamera' => ['zoom', 'duration', 'mode', 'ease', 'easeDir', 'widescreenScaleX', 'widescreenScaleY'],
		'ScrollSpeed' => ['scroll', 'duration', 'ease', 'easeDir', 'strumline', 'absolute'],
		'PlayAnimation' => ['target', 'anim', 'force'],
		'SetHealthIcon' => ['char', 'id']
	];

	static function easeText(value:Dynamic, fallback:String):String
	{
		var ease:String = fieldText(value, 'ease', fallback);
		var upper:String = ease.toUpperCase();
		if(upper != 'CLASSIC' && upper != 'INSTANT' && upper != 'LINEAR' && !easePattern.match(ease))
			ease += fieldText(value, 'easeDir', 'In');
		return ease;
	}

	static function joinKept(parts:Array<String>):String
	{
		var last:Int = parts.length - 1;
		while(last >= 0 && parts[last] == null) last--;
		return [for (i in 0...last + 1) parts[i] == null ? 'X' : parts[i]].join(',');
	}

	static function optionalField(value:Dynamic, key:String):String
	{
		return Reflect.hasField(value, key) && Reflect.field(value, key) != null ? Std.string(Reflect.field(value, key)) : null;
	}

	static function scaleText(value:Dynamic, key:String):String
	{
		var text:String = optionalField(value, key);
		if(text == null || numeric(text, 0) == 0) return null;
		return text;
	}

	static function commaFields(name:String, value:Dynamic):Array<Dynamic>
	{
		var allowed:Array<String> = eventKeys.get(name);
		if(allowed == null) return null;
		for (key in Reflect.fields(value))
			if(!allowed.contains(key) || !isSimple(Reflect.field(value, key))) return null;

		switch(name)
		{
			case 'FocusCamera':
				var target:String = [fieldText(value, 'char', '0'), fieldText(value, 'x', '0'), fieldText(value, 'y', '0')].join(',');
				return [name, target, fieldText(value, 'duration', '4') + ',' + easeText(value, 'CLASSIC')];
			case 'ZoomCamera':
				var first:String = joinKept([fieldText(value, 'zoom', '1'), optionalField(value, 'mode'), scaleText(value, 'widescreenScaleX'), scaleText(value, 'widescreenScaleY')]);
				var second:String = fieldText(value, 'duration', '4') + ',' + easeText(value, 'linear');
				return [name, first, second];
			case 'ScrollSpeed':
				var first:String = [fieldText(value, 'scroll', '1'), fieldText(value, 'duration', '4'), easeText(value, 'linear')].join(',');
				var absolute:String = optionalField(value, 'absolute');
				var strumline:String = optionalField(value, 'strumline');
				if(strumline == null && absolute != null) strumline = 'both';
				return [name, first, joinKept([strumline, absolute])];
			case 'PlayAnimation':
				return [name, fieldText(value, 'target', 'boyfriend'), joinKept([fieldText(value, 'anim', 'idle'), optionalField(value, 'force')])];
			case 'SetHealthIcon':
				return [name, fieldText(value, 'char', '0'), fieldText(value, 'id', 'face')];
			default:
		}
		return null;
	}

	static function eventFields(event:Dynamic):Array<Dynamic>
	{
		var name:String = event.e;
		var value:Dynamic = event.v;
		if(value == null) return [name, '', ''];

		var isObject:Bool = Type.typeof(value) == TObject;
		switch(name)
		{
			case 'SetCameraBop':
				if(isObject) return ['Set Camera Bopping', fieldText(value, 'rate', '4'), fieldText(value, 'intensity', '1')];
			case 'SetCharacter':
				if(isObject) return ['Change Character', characterName(fieldText(value, 'char', '0')), fieldText(value, 'charId', '')];
			case 'SetTargetBopSpeed':
				if(isObject)
				{
					var target:String = fieldText(value, 'target', 'boyfriend');
					if(target == 'gf' || target == 'girlfriend')
						return ['Set GF Speed', fieldText(value, 'rate', '1'), ''];
				}
			default:
		}

		if(isObject && fullDataEvents.contains(name))
		{
			var converted:Array<Dynamic> = commaFields(name, value);
			if(converted != null) return converted;
		}

		if(isObject)
		{
			var keys:Array<String> = mikolka.stages.scripts.VSliceEvents.orderedKeys(value);
			var simple:Bool = true;
			for (key in keys)
				if(!isSimple(Reflect.field(value, key))) simple = false;

			if(fullDataEvents.contains(name) || !simple)
				return [name, haxe.Json.stringify(value), ''];

			var texts:Array<String> = [for (key in keys) fieldText(value, key, '')];
			if(texts.length <= 2)
				return [name, texts.length > 0 ? texts[0] : '', texts.length > 1 ? texts[1] : ''];
			return [name, texts.join(','), ''];
		}

		if(Std.isOfType(value, Array))
		{
			var items:Array<Dynamic> = cast value;
			var simple:Bool = true;
			for (item in items)
				if(!isSimple(item)) simple = false;

			if(!simple) return [name, haxe.Json.stringify(value), ''];
			var texts:Array<String> = [for (item in items) item == null ? '' : Std.string(item)];
			if(texts.length <= 2)
				return [name, texts.length > 0 ? texts[0] : '', texts.length > 1 ? texts[1] : ''];
			return [name, texts.join(','), ''];
		}

		return [name, Std.string(value), ''];
	}

	static final numberPattern:EReg = ~/^-?\d+(\.\d+)?$/;
	static final easePattern:EReg = ~/^(.*?)(InOut|In|Out)$/i;

	static function numeric(text:String, fallback:Float):Float
	{
		var parsed:Float = Std.parseFloat(text);
		return Math.isNaN(parsed) ? fallback : parsed;
	}

	static function typedData(data:Dynamic):Dynamic
	{
		var result:Dynamic = {};
		for (key in Reflect.fields(data))
		{
			var raw:Dynamic = Reflect.field(data, key);
			if(Std.isOfType(raw, String))
			{
				var text:String = raw;
				if(text == 'true') raw = true;
				else if(text == 'false') raw = false;
				else if(numberPattern.match(text))
					raw = text.indexOf('.') >= 0 ? Std.parseFloat(text) : Std.parseInt(text);
			}
			Reflect.setField(result, key, raw);
		}

		if(Reflect.hasField(result, 'ease'))
		{
			var ease:String = Std.string(Reflect.field(result, 'ease'));
			var upper:String = ease.toUpperCase();
			if(upper != 'CLASSIC' && upper != 'INSTANT' && upper != 'LINEAR' && easePattern.match(ease))
			{
				Reflect.setField(result, 'ease', easePattern.matched(1));
				Reflect.setField(result, 'easeDir', easePattern.matched(2));
			}
		}
		return result;
	}

	static function targetName(value:String):String
	{
		return switch(value.toLowerCase())
		{
			case 'dad' | 'opponent' | '1': 'dad';
			case 'gf' | 'girlfriend' | '2': 'girlfriend';
			default: 'boyfriend';
		}
	}

	static function exportEvent(name:String, value1:Dynamic, value2:Dynamic):Array<Dynamic>
	{
		var first:String = value1 == null ? '' : Std.string(value1).trim();
		var second:String = value2 == null ? '' : Std.string(value2).trim();

		switch(name)
		{
			case 'Set Camera Bopping':
				return ['SetCameraBop', {rate: numeric(first, 4), intensity: numeric(second, 1)}];
			case 'Change Character':
				return ['SetCharacter', {char: characterIndex(first), charId: second}];
			case 'Set GF Speed':
				return ['SetTargetBopSpeed', {target: 'gf', rate: numeric(first, 1)}];
			case 'Play Animation':
				return ['PlayAnimation', {target: targetName(second), anim: first, force: true}];
			case 'Target Camera':
				var parts:Array<String> = second.split(',').map(function(part:String) return part.trim());
				if(parts.length >= 4)
				{
					var data:Dynamic = {char: characterIndex(first), x: numeric(parts[0], 0), y: numeric(parts[1], 0), duration: numeric(parts[2], 4), ease: parts[3]};
					return ['FocusCamera', typedData(data)];
				}
			case 'Zoom Camera':
				var parts:Array<String> = first.split(',').map(function(part:String) return part.trim());
				if(parts.length >= 2)
				{
					var data:Dynamic = {zoom: numeric(parts[1], 1), duration: numeric(parts[0], 4), mode: 'stage', ease: second.length > 0 ? second : 'linear'};
					return ['ZoomCamera', typedData(data)];
				}
			case 'FocusCamera' | 'ZoomCamera' | 'PlayAnimation' | 'ScrollSpeed' | 'SetHealthIcon':
				if(first.startsWith('{'))
				{
					try
					{
						return [name, haxe.Json.parse(first)];
					}
					catch(e:Dynamic) {}
				}
				return [name, typedData(mikolka.stages.scripts.VSliceEvents.readLegacy(name, first, second))];
			default:
		}

		if(first.startsWith('{'))
		{
			try
			{
				return [name, haxe.Json.parse(first)];
			}
			catch(e:Dynamic) {}
		}
		return [name, {value1: first, value2: second}];
	}

	public static function export(songData:SwagSong, ?difficultyName:String = null):VSlicePackage
	{
		var events:Array<VSliceEvent> = [];
		if(songData.events != null && songData.events.length > 0) //Add events
		{
			for (event in songData.events)
			{
				var subEvents:Array<Array<Dynamic>> = cast event[1];
				if(subEvents != null && subEvents.length > 0)
					for (lilEvent in subEvents)
					{
						var converted:Array<Dynamic> = exportEvent(lilEvent[0], lilEvent[1], lilEvent[2]);
						events.push({t: event[0], e: converted[0], v: converted[1]});
					}
			}
		}

		var notes:Array<VSliceNote> = [];
		var generatedBy:String = 'Psych Engine v${MainMenuState.psychEngineVersion} - Chart Editor V-Slice Exporter';
		var timeChanges:Array<VSliceTimeChange> = [];
		
		var time:Float = 0;
		var bpm:Float = songData.bpm;
		timeChanges.push({t: 0, bpm: bpm}); //so there was first bpm issue (if the song has multiplier bpm) 
		var lastMustHit:Bool = false;
		if(songData.notes != null)
		{
			for (section in songData.notes)
			{
				// Add notes
				if(section.sectionNotes != null && section.sectionNotes.length > 0)
				{
					for (note in section.sectionNotes)
					{
						var vsliceNote:VSliceNote = {t: note[0], d: note[1]};
						if(note[2] > 0)
							vsliceNote.l = note[2];
						if(note[3] != null && note[3].length > 0)
							vsliceNote.k = note[3];
						
						notes.push(vsliceNote);
					}
				}

				// Add camera events to act like the "Must hit section" camera focus
				var beat:Float = Conductor.calculateCrochet(bpm);
				if(section.changeBPM)
				{
					bpm = section.bpm;
					beat = Conductor.calculateCrochet(bpm);
					timeChanges.push({t: time, bpm: bpm});
				}

				if(lastMustHit != section.mustHitSection)
				{
					events.push({t: time, e: 'FocusCamera', v: {char: section.mustHitSection ? 0 : 1}});
					lastMustHit = section.mustHitSection;
				}

				var rowRound:Int = Math.round(4 * section.sectionBeats);
				time += beat * (rowRound / 4);
			}
		}
		events.sort(sortByTime);
		notes.sort(sortByTime);
		
		//try to find composer despite it not being a value on psych charts
		var composer:String = 'Unknown';
		if(Reflect.hasField(songData, 'artist')) composer = Reflect.field(songData, 'artist');
		else if(Reflect.hasField(songData, 'composer')) composer = Reflect.field(songData, 'composer');
		
		var charter:String = 'Unknown';
		if(Reflect.hasField(songData, 'charter')) composer = Reflect.field(songData, 'charter');

		// Has to add all difficulties or it might crash on V-Slice's Freeplay
		var diffs:Array<String> = null;
		
		var scrollSpeed:Map<String, Float> = [];
		var notesMap:Map<String, Array<VSliceNote>> = [];
		if(difficultyName == null) //Fill all difficulties to attempt to prevent the song from not showing up on Base Game
		{
			var diffs:Array<String> = Difficulty.list.copy();
			for (num => diff in diffs)
			{
				diffs[num] = diff = Paths.formatToSongPath(diff);
				scrollSpeed.set(diff, songData.speed);
				notesMap.set(diff, notes);
			}
		}
		else
		{
			var diff:String = Difficulty.getString(false);
			if(diff == null) diff = Difficulty.getDefault();
			diff = Paths.formatToSongPath(diff);
			
			scrollSpeed.set(diff, songData.speed);
			notesMap.set(diff, notes);
		}

		// Build package
		var chart:VSliceChart = {
			scrollSpeed: scrollSpeed,
			events: events,
			notes: notesMap,
			generatedBy: generatedBy,
			version: chartVersion //idk what "version" does on V-Slice, but it seems to break without it
		};

		var stage:String = songData.stage;
		switch(stage) //Psych and VSlice use different names for some stages
		{
			case 'stage':
				stage = 'mainStage';
			case 'spooky':
				stage = 'spookyMansion';
			case 'philly':
				stage = 'phillyTrain';
			case 'limo':
				stage = 'limoRide';
			case 'mall':
				stage = 'mallXmas';
			case 'tank':
				stage = 'tankmanBattlefield';
		}
		var metadata:VSliceMetadata = {
			songName: songData.song,
			artist: composer,
			charter: charter,
			playData: {
				difficulties: diffs,
				characters: {
					player: songData.player1,
					girlfriend: songData.gfVersion != null ? songData.gfVersion : '', //there is no problem if gf don't exist with it 
					opponent: songData.player2
				},
				noteStyle: !PlayState.isPixelStage ? 'funkin' : 'pixel',
				stage: stage
			},
			timeFormat: 'ms',
			timeChanges: timeChanges,
			generatedBy: generatedBy,
			version: metadataVersion //idk what "version" does on V-Slice, but it seems to break without it
		};
		return {chart: chart, metadata: metadata};
	}

	static function emptySection():SwagSection
	{
		return {
			sectionNotes: [],
			sectionBeats: 4,
			mustHitSection: true,
		};
	}

	static function sortByTime(Obj1:Dynamic, Obj2:Dynamic):Int
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1.t, Obj2.t);
}
