package backend;

import mikolka.vslice.components.crash.CrashServer;
import mikolka.vslice.components.crash.UserErrorSubstate;
import mikolka.vslice.components.crash.CrashState;
import haxe.CallStack;
import openfl.events.UncaughtErrorEvent;
#if sys
import sys.io.File;
#end


using flixel.util.FlxArrayUtil;

/**
 * Crash Handler.
 * @author YoshiCrafter29, Ne_Eo, MAJigsaw77 and Lily Ross (mcagabe19)
 */
class CrashHandler
{
	public static function init():Void
	{
		trace("hooking openfl crash handler");
		openfl.Lib.current.loaderInfo.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onUncaughtError);
		#if cpp 
		trace("hooking hxcpp crash handler");
		untyped __global__.__hxcpp_set_critical_error_handler(onError);
		#elseif hl
		trace("hooking hashlink crash handler");
		hl.Api.setErrorHandler(onError);
		#end
		trace("done with crash handler");
	}

	static var crashCount:Int = 0;
	static var lastCrashTime:Float = 0;
	static var fallbackField:openfl.text.TextField;

	static function showFallback(message:String):Void
	{
		var stage = openfl.Lib.current.stage;
		if (stage == null)
			return;

		if (fallbackField == null)
		{
			fallbackField = new openfl.text.TextField();
			fallbackField.defaultTextFormat = new openfl.text.TextFormat('_sans', 20, 0xFFFFFFFF);
			fallbackField.background = true;
			fallbackField.backgroundColor = 0xFF4A0000;
			fallbackField.multiline = true;
			fallbackField.wordWrap = true;
			fallbackField.selectable = false;
			fallbackField.mouseEnabled = false;
			fallbackField.x = 0;
			fallbackField.y = 0;
			fallbackField.width = stage.stageWidth;
			fallbackField.height = stage.stageHeight;
			stage.addChild(fallbackField);
		}
		fallbackField.text = message;
	}

	private static function onUncaughtError(e:UncaughtErrorEvent):Void
	{
		var errorStack = CallStack.exceptionStack(true);
		var stackText:String = CallStack.toString(errorStack);
		StateTrace.log('UNCAUGHT ' + Std.string(e.error) + '\n' + (stackText.length > 900 ? stackText.substr(0, 900) : stackText));

		var now:Float = haxe.Timer.stamp();
		crashCount = (now - lastCrashTime < 2) ? crashCount + 1 : 1;
		lastCrashTime = now;
		if (crashCount >= 3)
		{
			e.preventDefault();
			showFallback('ERROR REPETIDO AL CAMBIAR DE PANTALLA\n\n' + Std.string(e.error) + '\n\n' + CallStack.toString(errorStack));
			return;
		}

		#if FIREBASE_CRASH_HANDLER
		CrashServer.onCrash();
        Crashlytics.sendCrashData(e.error,errorStack);
        #end
		var crash = UserErrorSubstate.collectErrorData(e.error,errorStack);
		var crashState = new CrashState(crash);
		e.preventDefault();
		FlxG.switchState(crashState);
	}

	#if (cpp || hl)
	private static function onError(message:Dynamic):Void
	{
		final log:Array<String> = [];

		if (message != null && message.length > 0)
			log.push(message);

		log.push(haxe.CallStack.toString(haxe.CallStack.exceptionStack(true)));
		var logMsg = log.join('\n');
		#if sys
		var path = './crash/' + 'PSlice_' + Date.now().toString() + '.txt';
        File.saveContent(path, logMsg + '\n');
		#end
		trace(logMsg);

		CoolUtil.showPopUp(logMsg, "Critical Error!");
		#if DISCORD_ALLOWED DiscordClient.shutdown(); #end
		lime.system.System.exit(1);
	}
	#end
}
