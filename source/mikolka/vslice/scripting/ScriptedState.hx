package mikolka.vslice.scripting;

class ScriptedState extends MusicBeatState
{
	public final scriptName:String;
	public var scripts:StateScripts;

	public function new(scriptName:String)
	{
		super();
		this.scriptName = scriptName;
	}

	override function create():Void
	{
		scripts = new StateScripts(this, 'custom/' + scriptName);
		persistentUpdate = persistentDraw = true;
		scripts.call('onCreate');
		super.create();
		scripts.call('onCreatePost');
	}

	override function update(elapsed:Float):Void
	{
		scripts.call('onUpdate', [elapsed]);
		super.update(elapsed);
		scripts.call('onUpdatePost', [elapsed]);
	}

	override function stepHit():Void
	{
		super.stepHit();
		scripts.call('onStepHit', [curStep]);
	}

	override function beatHit():Void
	{
		super.beatHit();
		scripts.call('onBeatHit', [curBeat]);
	}

	override function sectionHit():Void
	{
		super.sectionHit();
		scripts.call('onSectionHit', [curSection]);
	}

	override function closeSubState():Void
	{
		super.closeSubState();
		scripts.call('onCloseSubState');
	}

	override function destroy():Void
	{
		scripts.call('onDestroy');
		scripts.destroy();
		super.destroy();
	}
}
