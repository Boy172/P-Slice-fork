package mikolka.vslice.scripting;

import flixel.FlxState;
import haxe.Json;

class StateRegistry
{
	static final builtIns:Map<String, Void->FlxState> = new Map();
	static final registered:Map<String, Void->FlxState> = new Map();
	static final replacements:Map<String, String> = new Map();
	static final fromConfig:Map<String, Bool> = new Map();
	static final scriptReplacements:Map<String, String> = new Map();
	static final scriptRegistered:Map<String, Void->FlxState> = new Map();

	static var signature:String = null;
	static var bypass:Bool = false;
	static var ready:Bool = false;

	static function init():Void
	{
		if (ready)
			return;
		ready = true;

		builtIns.set('TitleState', function():FlxState return new mikolka.vslice.ui.title.TitleState());
		builtIns.set('MainMenuState', function():FlxState return new mikolka.vslice.ui.MainMenuState());
		builtIns.set('StoryMenuState', function():FlxState return new mikolka.vslice.ui.StoryMenuState());
		builtIns.set('FreeplayState', function():FlxState return mikolka.vslice.freeplay.FreeplayState.build());
		builtIns.set('OptionsState', function():FlxState return new options.OptionsState());
		builtIns.set('CreditsState', function():FlxState return new states.CreditsState());
		#if ACHIEVEMENTS_ALLOWED
		builtIns.set('AchievementsMenuState', function():FlxState return new states.AchievementsMenuState());
		#end
		builtIns.set('ModSelectState', function():FlxState return new mikolka.vslice.ui.mods.ModSelectState());
	}

	static function shortName(state:FlxState):String
	{
		final full:String = Type.getClassName(Type.getClass(state));
		final dot:Int = full.lastIndexOf('.');
		return dot < 0 ? full : full.substr(dot + 1);
	}

	static function currentSignature():String
	{
		#if MODS_ALLOWED
		return Mods.parseList().enabled.join(',') + '|' + Mods.currentModDirectory;
		#else
		return '';
		#end
	}

	static function configFiles():Array<String>
	{
		final result:Array<String> = [];
		final path:String = 'data/states.json';
		for (file in Mods.directoriesWithFile(Paths.getSharedPath(), path))
			if (!result.contains(file))
				result.push(file);
		#if MODS_ALLOWED
		for (mod in Mods.parseList().enabled)
		{
			final file:String = Paths.mods(mod + '/' + path);
			if (NativeFileSystem.exists(file) && !result.contains(file))
				result.push(file);
		}
		#end
		return result;
	}

	static function reload():Void
	{
		for (key in fromConfig.keys())
		{
			replacements.remove(key);
			registered.remove(key);
			fromConfig.remove(key);
		}

		for (file in configFiles())
		{
			try
			{
				final data:Dynamic = Json.parse(NativeFileSystem.getContent(file));
				final replace:Dynamic = Reflect.field(data, 'replace');
				if (replace != null)
					for (key in Reflect.fields(replace))
					{
						final target:Dynamic = Reflect.field(replace, key);
						if (target == null || target == '' || target == false)
							replacements.remove(key);
						else
							replacements.set(key, Std.string(target));
						fromConfig.set(key, true);
					}

				final register:Dynamic = Reflect.field(data, 'register');
				if (register != null)
					for (name in Reflect.fields(register))
					{
						final entry:Dynamic = Reflect.field(register, name);
						final factory:Void->FlxState = factoryFrom(entry);
						if (factory == null)
						{
							ScriptErrorLog.warn('states.json: "$name" no es valido en $file');
							continue;
						}
						registered.set(name, factory);
						fromConfig.set(name, true);
					}
			}
			catch (e:Dynamic)
			{
				ScriptErrorLog.error('No se pudo leer $file: $e');
			}
		}
	}

	static function factoryFrom(entry:Dynamic):Void->FlxState
	{
		if (entry == null)
			return null;

		if (Std.isOfType(entry, String))
		{
			final script:String = cast entry;
			return function():FlxState return new ScriptedState(script);
		}

		final className:Dynamic = Reflect.field(entry, 'class');
		if (className != null)
			return classFactory(Std.string(className));

		final script:Dynamic = Reflect.field(entry, 'script');
		if (script != null)
		{
			final scriptName:String = Std.string(script);
			return function():FlxState return new ScriptedState(scriptName);
		}
		return null;
	}

	static function classFactory(className:String):Void->FlxState
	{
		return function():FlxState
		{
			final cls:Class<Dynamic> = Type.resolveClass(className);
			if (cls == null)
			{
				ScriptErrorLog.error('Clase de state no encontrada: $className');
				return null;
			}
			final instance:Dynamic = Type.createInstance(cls, []);
			if (!Std.isOfType(instance, FlxState))
			{
				ScriptErrorLog.error('$className no es un FlxState');
				return null;
			}
			return cast instance;
		};
	}

	static function refresh():Void
	{
		init();
		final now:String = currentSignature();
		if (now == signature)
			return;
		signature = now;
		reload();
	}

	public static function register(name:String, source:Dynamic):Void
	{
		init();
		final factory:Void->FlxState = Std.isOfType(source, String) ? factoryFrom(source) : cast source;
		if (factory == null)
		{
			ScriptErrorLog.warn('register("$name"): se esperaba un nombre de script o una funcion');
			return;
		}
		scriptRegistered.set(name, factory);
	}

	public static function registerClass(name:String, className:String):Void
	{
		init();
		scriptRegistered.set(name, classFactory(className));
	}

	public static function replace(builtIn:String, scriptName:String):Void
	{
		init();
		if (scriptName == null || scriptName == '')
			scriptReplacements.remove(builtIn);
		else
			scriptReplacements.set(builtIn, scriptName);
	}

	public static function restore(builtIn:String):Void
	{
		scriptReplacements.remove(builtIn);
		replacements.remove(builtIn);
	}

	public static function exists(name:String):Bool
	{
		refresh();
		return scriptRegistered.exists(name) || registered.exists(name) || builtIns.exists(name);
	}

	public static function isReplaced(builtIn:String):Bool
	{
		refresh();
		return scriptReplacements.exists(builtIn) || replacements.exists(builtIn);
	}

	public static function list():Array<String>
	{
		refresh();
		final result:Array<String> = [];
		for (key in builtIns.keys())
			result.push(key);
		for (key in registered.keys())
			if (!result.contains(key))
				result.push(key);
		for (key in scriptRegistered.keys())
			if (!result.contains(key))
				result.push(key);
		result.sort(function(a:String, b:String):Int return a < b ? -1 : (a > b ? 1 : 0));
		return result;
	}

	static function replacementFor(key:String):String
	{
		if (scriptReplacements.exists(key))
			return scriptReplacements.get(key);
		if (replacements.exists(key))
			return replacements.get(key);
		return null;
	}

	static function instantiate(script:String, key:String):FlxState
	{
		if (registered.exists(script))
			return registered.get(script)();
		if (scriptRegistered.exists(script))
			return scriptRegistered.get(script)();
		return new ScriptedState(script, key);
	}

	public static function create(name:String):FlxState
	{
		refresh();
		if (scriptRegistered.exists(name))
			return scriptRegistered.get(name)();
		if (registered.exists(name))
			return registered.get(name)();
		if (builtIns.exists(name))
		{
			final script:String = replacementFor(name);
			if (script != null)
				return instantiate(script, name);
			return builtIns.get(name)();
		}
		ScriptErrorLog.error('State desconocido: $name');
		return null;
	}

	public static function createOriginal(name:String):FlxState
	{
		init();
		if (!builtIns.exists(name))
			return create(name);
		bypass = true;
		return builtIns.get(name)();
	}

	public static function open(name:String, ?useTransition:Bool = true):Void
	{
		final state:FlxState = create(name);
		if (state == null)
			return;
		go(state, useTransition);
	}

	public static function openOriginal(name:String, ?useTransition:Bool = true):Void
	{
		final state:FlxState = createOriginal(name);
		if (state == null)
			return;
		bypass = true;
		go(state, useTransition);
	}

	static function go(state:FlxState, useTransition:Bool):Void
	{
		if (!useTransition)
			flixel.addons.transition.FlxTransitionableState.skipNextTransIn = true;
		bypass = true;
		MusicBeatState.switchState(state);
		bypass = false;
	}

	public static function resolve(next:FlxState):FlxState
	{
		if (next == null)
			return next;

		if (bypass)
		{
			bypass = false;
			return next;
		}

		if (Std.isOfType(next, ScriptedState))
			return next;

		if (Std.isOfType(next, mikolka.vslice.ui.MainMenuState) && cast(next, mikolka.vslice.ui.MainMenuState).freeplayCarrier)
			return next;

		refresh();
		final key:String = shortName(next);
		if (!builtIns.exists(key))
			return next;

		final script:String = replacementFor(key);
		if (script == null)
			return next;

		return instantiate(script, key);
	}
}
