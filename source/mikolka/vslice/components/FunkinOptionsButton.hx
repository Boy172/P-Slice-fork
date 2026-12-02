package mikolka.vslice.components;

import flixel.FlxG;

class FunkinOptionsButton extends FunkinBackButton
{
	public function new(x:Float = 0, y:Float = 0, ?confirmCallback:Void->Void, restingOpacity:Float = 0.3)
	{
		super(x, y, confirmCallback, restingOpacity);

		frames = Paths.getSparrowAtlas('mainmenu/optionsButton');
		animation.addByIndices('idle', 'options', [0], '', 24, false);
		animation.addByIndices('hold', 'options', [3], '', 24, false);
		animation.addByIndices('confirm', 'options', [4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16], '', 24, false);
		animation.play('idle');

		scale.set(0.7, 0.7);
		updateHitbox();

		handleAndroidBack = false;
		allowPadStyle = false;
		playSound = false;
		onConfirmStart.add(function() FlxG.sound.play(Paths.sound('confirmMenu')));
	}
}
