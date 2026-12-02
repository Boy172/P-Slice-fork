package mobile.objects;

import objects.StrumNote;

class ArrowHint extends TouchButton
{
	public var arrow:StrumNote;

	var arrowOffsetX:Float;
	var arrowOffsetY:Float;
	var restAlpha:Float;

	public function new(lane:Int, zoneX:Float, zoneY:Float, zoneWidth:Float, zoneHeight:Float, arrowX:Float, arrowY:Float, arrowWidth:Float, restAlpha:Float,
			showArrow:Bool)
	{
		super(zoneX, zoneY);
		width = zoneWidth;
		height = zoneHeight;
		statusAlphas = [];
		statusIndicatorType = NONE;
		arrowOffsetX = arrowX - zoneX;
		arrowOffsetY = arrowY - zoneY;
		this.restAlpha = restAlpha;

		arrow = new StrumNote(0, 0, lane, 1, true);
		var fit:Float = arrowWidth / arrow.width;
		arrow.scale.set(arrow.scale.x * fit, arrow.scale.y * fit);
		arrow.updateHitbox();
		arrow.antialiasing = ClientPrefs.data.antialiasing;
		arrow.scrollFactor.set();
		arrow.moves = false;
		arrow.alpha = restAlpha;
		arrow.visible = showArrow;
		arrow.playAnim('static', true);

		immovable = multiTouch = true;
		solid = moves = false;
		#if FLX_DEBUG
		ignoreDrawDebug = true;
		#end
	}

	public function press():Void
	{
		arrow.alpha = 1;
		arrow.playAnim('pressed', true);
	}

	public function release():Void
	{
		arrow.alpha = restAlpha;
		arrow.playAnim('static', true);
	}

	override public function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (arrow != null)
			arrow.update(elapsed);
	}

	override public function draw():Void
	{
		if (arrow == null || !arrow.visible)
			return;

		arrow.setPosition(x + arrowOffsetX, y + arrowOffsetY);
		if (arrow.cameras != cameras)
			arrow.cameras = cameras;
		arrow.draw();
	}

	override public function destroy():Void
	{
		arrow = FlxDestroyUtil.destroy(arrow);
		super.destroy();
	}
}
