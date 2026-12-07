package mikolka.vslice.components;

import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;

class PauseBoldText extends VSliceBoldText
{
	static inline var FONT_ATLAS:String = 'fonts/bold';
	static inline var SPACE:Float = 40;

	override function rebuild():Void
	{
		while (members.length > 0)
		{
			var old:FlxSprite = members[0];
			remove(old, true);
			old.destroy();
		}

		if (text == null || text.length == 0)
			return;

		var atlas:FlxAtlasFrames = Paths.getSparrowAtlas(FONT_ATLAS);
		if (atlas == null)
			return;

		var maxHeight:Float = 0;
		for (frame in atlas.frames)
			maxHeight = Math.max(maxHeight, frame.frame.height);

		var clean:String = VSliceBoldText.normalize(text);
		var cursorX:Float = 0;
		var cursorY:Float = 0;

		for (i in 0...clean.length)
		{
			var char:String = clean.charAt(i);

			if (char == '\n')
			{
				cursorX = 0;
				cursorY += maxHeight * textScale;
				continue;
			}

			if (char == ' ')
			{
				cursorX += SPACE * textScale;
				continue;
			}

			var prefix:String = VSliceBoldText.SPECIAL_FRAMES.exists(char) ? VSliceBoldText.SPECIAL_FRAMES.get(char) : char;
			if (atlas.getByName(prefix + '0000') == null)
				continue;

			var letter:FlxSprite = new FlxSprite();
			letter.frames = atlas;
			letter.animation.addByPrefix('idle', prefix, 24, true);
			if (!letter.animation.exists('idle'))
			{
				letter.destroy();
				continue;
			}
			letter.animation.play('idle');
			letter.antialiasing = ClientPrefs.data.antialiasing;
			letter.updateHitbox();

			if (textScale != 1)
			{
				letter.scale.set(textScale, textScale);
				letter.updateHitbox();
			}

			letter.setPosition(cursorX, cursorY + (maxHeight * textScale) - letter.height);
			cursorX += letter.width;
			add(letter);
		}
	}
}
