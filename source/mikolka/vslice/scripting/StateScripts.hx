package mikolka.vslice.scripting;

import flixel.group.FlxGroup;
import psychlua.LuaUtils;
#if HSCRIPT_ALLOWED
import psychlua.HScript;
import psychlua.HScript.CustomInterp;
import crowplexus.iris.Iris;
#end

class StateScripts
{
	public final name:String;
	public final owner:FlxGroup;

	#if HSCRIPT_ALLOWED
	final scripts:Array<HScript> = [];
	#end

	public function new(owner:FlxGroup, name:String)
	{
		this.owner = owner;
		this.name = name;
		#if HSCRIPT_ALLOWED
		for (path in findScripts(name))
			load(path);
		#end
	}

	#if HSCRIPT_ALLOWED
	static function findScripts(name:String):Array<String>
	{
		final folders:Array<String> = [];
		final files:Array<String> = [];
		final folderPath:String = 'scripts/states/$name/';
		final filePath:String = 'scripts/states/$name.hx';

		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), folderPath))
			if (!folders.contains(folder))
				folders.push(folder);
		for (file in Mods.directoriesWithFile(Paths.getSharedPath(), filePath))
			if (!files.contains(file))
				files.push(file);

		#if MODS_ALLOWED
		for (mod in Mods.parseList().enabled)
		{
			final folder:String = Paths.mods(mod + '/' + folderPath);
			if (NativeFileSystem.exists(folder) && !folders.contains(folder))
				folders.push(folder);
			final file:String = Paths.mods(mod + '/' + filePath);
			if (NativeFileSystem.exists(file) && !files.contains(file))
				files.push(file);
		}
		#end

		final result:Array<String> = [];
		for (folder in folders)
		{
			if (!NativeFileSystem.isDirectory(folder))
				continue;
			#if linux
			for (file in CoolUtil.sortAlphabetically(NativeFileSystem.readDirectory(folder)))
			#else
			for (file in NativeFileSystem.readDirectory(folder))
			#end
				if (file.toLowerCase().endsWith('.hx'))
					result.push(folder + file);
		}
		for (file in files)
			result.push(file);
		return result;
	}

	function load(path:String):Void
	{
		var script:HScript = null;
		try
		{
			script = new HScript(null, path, null, true);
			@:privateAccess
			cast(script.interp, CustomInterp).parentInstance = owner;
			script.set('game', owner);
			script.set('state', owner);
			script.set('stateName', name);
			script.set('stateScripts', this);
			script.set('add', owner.add);
			script.set('insert', owner.insert);
			script.set('remove', owner.remove);
			script.set('debugPrint', function(text:Dynamic, ?color:Int) trace(text));
			script.set('FlxGroup', flixel.group.FlxGroup);
			script.set('FlxSpriteGroup', flixel.group.FlxSpriteGroup);
			script.set('FlxTypedGroup', flixel.group.FlxGroup.FlxTypedGroup);
			script.set('FlxObject', flixel.FlxObject);
			script.set('FlxFlicker', flixel.effects.FlxFlicker);
			script.set('FlxTransitionableState', flixel.addons.transition.FlxTransitionableState);
			script.set('MusicBeatState', backend.MusicBeatState);
			script.set('WeekData', backend.WeekData);
			script.set('Highscore', backend.Highscore);
			script.set('Difficulty', backend.Difficulty);
			script.set('Mods', backend.Mods);
			script.set('CoolUtil', backend.CoolUtil);
			script.set('ScriptedState', mikolka.vslice.scripting.ScriptedState);
			script.set('FreeplayState', mikolka.vslice.freeplay.FreeplayState);
			script.execute();
			scripts.push(script);
			trace('menu script loaded: $path');
		}
		catch (e:Dynamic)
		{
			trace('ERROR ON LOADING ($path) - $e');
			if (script != null)
				script.destroy();
		}
	}
	#end

	public function has(func:String):Bool
	{
		#if HSCRIPT_ALLOWED
		for (script in scripts)
			@:privateAccess
			if (script != null && script.exists(func))
				return true;
		#end
		return false;
	}

	public function call(func:String, ?args:Array<Dynamic>):Bool
	{
		var stopped:Bool = false;
		#if HSCRIPT_ALLOWED
		for (script in scripts)
		{
			@:privateAccess
			if (script == null || !script.exists(func))
				continue;

			try
			{
				final result = script.call(func, args);
				final value:Dynamic = result != null ? result.returnValue : null;
				if (value == LuaUtils.Function_Stop || value == LuaUtils.Function_StopHScript || value == LuaUtils.Function_StopAll)
					stopped = true;
			}
			catch (e:Dynamic)
			{
				trace('ERROR (${script.origin}: $func) - $e');
			}
		}
		#end
		return stopped;
	}

	public function set(variable:String, value:Dynamic):Void
	{
		#if HSCRIPT_ALLOWED
		for (script in scripts)
			if (script != null)
				script.set(variable, value);
		#end
	}

	public function destroy():Void
	{
		#if HSCRIPT_ALLOWED
		for (script in scripts)
			if (script != null)
				script.destroy();
		scripts.resize(0);
		#end
	}
}
