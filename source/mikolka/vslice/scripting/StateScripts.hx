package mikolka.vslice.scripting;

import flixel.FlxBasic;
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import flixel.tweens.FlxTween;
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

	public var lastFailed(default, null):Bool = false;

	#if HSCRIPT_ALLOWED
	static var hooked:Bool = false;
	static final announced:Map<String, Bool> = new Map();

	final scripts:Array<HScript> = [];
	final strikes:Map<String, Int> = new Map();
	final disabled:Map<String, Bool> = new Map();
	#end

	public function new(owner:FlxGroup, name:String)
	{
		this.owner = owner;
		this.name = name;
		#if HSCRIPT_ALLOWED
		hook();
		for (path in findScripts(name))
			load(path);

		if (scripts.length > 0 && !announced.exists(name))
		{
			announced.set(name, true);
			ScriptErrorLog.info('$name: ' + scripts.length + ' script(s) cargado(s)');
		}
		#end
	}

	#if HSCRIPT_ALLOWED
	static function blendModes():Dynamic
	{
		final modes:Dynamic = {};
		Reflect.setField(modes, 'ADD', openfl.display.BlendMode.ADD);
		Reflect.setField(modes, 'ALPHA', openfl.display.BlendMode.ALPHA);
		Reflect.setField(modes, 'DARKEN', openfl.display.BlendMode.DARKEN);
		Reflect.setField(modes, 'DIFFERENCE', openfl.display.BlendMode.DIFFERENCE);
		Reflect.setField(modes, 'ERASE', openfl.display.BlendMode.ERASE);
		Reflect.setField(modes, 'HARDLIGHT', openfl.display.BlendMode.HARDLIGHT);
		Reflect.setField(modes, 'INVERT', openfl.display.BlendMode.INVERT);
		Reflect.setField(modes, 'LAYER', openfl.display.BlendMode.LAYER);
		Reflect.setField(modes, 'LIGHTEN', openfl.display.BlendMode.LIGHTEN);
		Reflect.setField(modes, 'MULTIPLY', openfl.display.BlendMode.MULTIPLY);
		Reflect.setField(modes, 'NORMAL', openfl.display.BlendMode.NORMAL);
		Reflect.setField(modes, 'OVERLAY', openfl.display.BlendMode.OVERLAY);
		Reflect.setField(modes, 'SCREEN', openfl.display.BlendMode.SCREEN);
		Reflect.setField(modes, 'SHADER', openfl.display.BlendMode.SHADER);
		Reflect.setField(modes, 'SUBTRACT', openfl.display.BlendMode.SUBTRACT);
		Reflect.setField(modes, 'COLORDODGE', openfl.display.BlendMode.COLORDODGE);
		Reflect.setField(modes, 'COLORBURN', openfl.display.BlendMode.COLORBURN);
		Reflect.setField(modes, 'SOFTLIGHT', openfl.display.BlendMode.SOFTLIGHT);
		Reflect.setField(modes, 'EXCLUSION', openfl.display.BlendMode.EXCLUSION);
		Reflect.setField(modes, 'HUE', openfl.display.BlendMode.HUE);
		Reflect.setField(modes, 'SATURATION', openfl.display.BlendMode.SATURATION);
		Reflect.setField(modes, 'COLOR', openfl.display.BlendMode.COLOR);
		Reflect.setField(modes, 'LUMINOSITY', openfl.display.BlendMode.LUMINOSITY);
		return modes;
	}

	static function hook():Void
	{
		if (hooked)
			return;
		hooked = true;

		if (!Iris.proxyImports.exists('openfl.display.BlendMode'))
			Iris.addProxyImport('openfl.display.BlendMode', blendModes());
		if (!Iris.proxyImports.exists('haxe.Json'))
			Iris.addProxyImport('haxe.Json', haxe.Json);

		final baseError = Iris.error;
		Iris.error = function(x:Dynamic, ?pos:haxe.PosInfos):Void
		{
			baseError(x, pos);
			ScriptErrorLog.fromIris('ERROR', x, pos);
		};

		final baseWarn = Iris.warn;
		Iris.warn = function(x:Dynamic, ?pos:haxe.PosInfos):Void
		{
			baseWarn(x, pos);
			ScriptErrorLog.fromIris('WARN', x, pos);
		};
	}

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
			script.set('BlendMode', Iris.proxyImports.get('openfl.display.BlendMode'));
			script.set('Json', haxe.Json);
			script.set('ScriptedState', mikolka.vslice.scripting.ScriptedState);
			script.set('StateRegistry', mikolka.vslice.scripting.StateRegistry);
			script.set('openState', function(name:String, ?transition:Bool = true) mikolka.vslice.scripting.StateRegistry.open(name, transition));
			script.set('openOriginalState', function(name:String, ?transition:Bool = true) mikolka.vslice.scripting.StateRegistry.openOriginal(name, transition));
			script.set('FreeplayState', mikolka.vslice.freeplay.FreeplayState);
			script.execute();
			scripts.push(script);
			trace('menu script loaded: $path');
		}
		catch (e:Dynamic)
		{
			ScriptErrorLog.error('No se pudo cargar $path: $e');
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
		lastFailed = false;
		#if HSCRIPT_ALLOWED
		for (script in scripts)
		{
			@:privateAccess
			if (script == null || !script.exists(func))
				continue;

			final id:String = Std.string(script.origin);
			if (disabled.exists(id) || disabled.exists(id + ':' + func))
				continue;

			final before:Int = ScriptErrorLog.counter;
			try
			{
				final result = script.call(func, args);
				final value:Dynamic = result != null ? result.returnValue : null;
				if (value == LuaUtils.Function_Stop || value == LuaUtils.Function_StopHScript || value == LuaUtils.Function_StopAll)
					stopped = true;
			}
			catch (e:Dynamic)
			{
				ScriptErrorLog.error('$id: $func - $e');
			}

			if (ScriptErrorLog.counter != before)
			{
				lastFailed = true;
				stopped = false;
				if (func == 'onCreate')
				{
					disabled.set(id, true);
					ScriptErrorLog.error('$id desactivado: fallo en onCreate, se usa el menu normal');
				}
				else
				{
					final key:String = id + ':' + func;
					final count:Int = (strikes.exists(key) ? strikes.get(key) : 0) + 1;
					strikes.set(key, count);
					if (count >= 3)
					{
						disabled.set(key, true);
						ScriptErrorLog.error('$func desactivada tras 3 errores');
					}
				}
			}
		}
		#end
		return stopped;
	}

	public function create():Bool
	{
		final before:Int = owner.length;
		final stopped:Bool = call('onCreate');
		if (!lastFailed)
			return stopped;

		var i:Int = owner.length - 1;
		while (i >= before)
		{
			final member = owner.members[i];
			if (member != null)
			{
				owner.remove(member, true);
				member.destroy();
			}
			i--;
		}
		return false;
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
		if (scripts.length > 0)
			cancelTweensIn(owner, 0);
		for (script in scripts)
			if (script != null)
				script.destroy();
		scripts.resize(0);
		#end
	}

	static function cancelTweensIn(group:FlxTypedGroup<FlxBasic>, depth:Int):Void
	{
		if (group == null || group.members == null || depth > 8)
			return;

		for (member in group.members)
		{
			if (member == null)
				continue;

			FlxTween.cancelTweensOf(member);

			if (Std.isOfType(member, FlxSprite))
			{
				var sprite:FlxSprite = cast member;
				if (sprite.scale != null)
					FlxTween.cancelTweensOf(sprite.scale);
			}

			if (Std.isOfType(member, FlxTypedGroup))
				cancelTweensIn(cast member, depth + 1);
		}
	}
}
