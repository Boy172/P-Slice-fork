package mikolka.vslice.scripting;

class ScriptedState extends MusicBeatState
{
	public final scriptName:String;
	public final replaces:String;
	public var scripts:StateScripts;

	public function new(scriptName:String, ?replaces:String)
	{
		super();
		this.scriptName = scriptName;
		this.replaces = replaces;
	}

	override function create():Void
	{
		scripts = new StateScripts(this, 'custom/' + scriptName);
		persistentUpdate = persistentDraw = true;
		scripts.create();
		super.create();
		scripts.call('onCreatePost');

		if (replaces == 'FreeplayState' && !scripts.call('onSongPreview', [null]))
			mikolka.vslice.freeplay.FreeplayState.playDefaultMusic();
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
