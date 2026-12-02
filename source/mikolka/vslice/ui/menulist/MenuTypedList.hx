package mikolka.vslice.ui.menulist;

import backend.Controls;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.effects.FlxFlicker;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.util.FlxSignal.FlxTypedSignal;

class MenuTypedList<T:(FlxSprite & IMenuListItem)> extends FlxTypedGroup<T>
{
	public var selectedIndex(default, null):Int = 0;
	public var enabled:Bool = true;
	public var busy:Bool = false;
	public var wrap:Bool = true;
	public var touchEnabled:Bool = false;

	public var onChange(default, null):FlxTypedSignal<T->Void> = new FlxTypedSignal<T->Void>();
	public var onAcceptPress(default, null):FlxTypedSignal<T->Void> = new FlxTypedSignal<T->Void>();
	public var onAccept(default, null):FlxTypedSignal<T->Void> = new FlxTypedSignal<T->Void>();

	var itemsByName:Map<String, T> = new Map<String, T>();

	public function addItem(name:String, item:T):T
	{
		item.itemName = name;
		item.selected = false;
		itemsByName.set(name, item);
		add(item);

		if (members.length == 1)
			selectItem(0);

		return item;
	}

	public function getItem(name:String):T
	{
		return itemsByName.get(name);
	}

	public function selectItem(index:Int):Void
	{
		if (members.length == 0)
			return;

		if (index >= members.length)
			index = wrap ? 0 : members.length - 1;
		else if (index < 0)
			index = wrap ? members.length - 1 : 0;

		var previous:T = members[selectedIndex];
		if (previous != null)
			previous.selected = false;

		selectedIndex = index;

		var current:T = members[selectedIndex];
		if (current != null)
		{
			current.selected = true;
			onChange.dispatch(current);
		}
	}

	public function navigate(change:Int):Void
	{
		FlxG.sound.play(Paths.sound('scrollMenu'));
		selectItem(selectedIndex + change);
	}

	public function accept():Void
	{
		var item:T = members[selectedIndex];
		if (item == null || busy)
			return;

		onAcceptPress.dispatch(item);

		if (item.fireInstantly)
		{
			fire(item);
			return;
		}

		busy = true;
		FlxG.sound.play(Paths.sound('confirmMenu'));
		FlxFlicker.flicker(item, 1, 0.06, true, true, function(_)
		{
			busy = false;
			fire(item);
		});
	}

	public function cancelAccept():Void
	{
		var item:T = members[selectedIndex];
		if (item != null)
		{
			FlxFlicker.stopFlickering(item);
			item.visible = true;
		}
		busy = false;
	}

	function fire(item:T):Void
	{
		if (item.callback != null)
			item.callback();
		onAccept.dispatch(item);
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (!enabled || busy || members.length == 0)
			return;

		var controls:Controls = Controls.instance;

		if (controls.UI_UP_P)
			navigate(-1);
		else if (controls.UI_DOWN_P)
			navigate(1);

		#if TOUCH_CONTROLS_ALLOWED
		if (touchEnabled && TouchUtil.justPressed)
			touchSelect();
		#end

		if (!busy && controls.ACCEPT)
			accept();
	}

	#if TOUCH_CONTROLS_ALLOWED
	function touchSelect():Void
	{
		for (i in 0...members.length)
		{
			var item:T = members[i];
			if (item == null || !item.exists || !item.visible || item.alpha <= 0)
				continue;

			if (TouchUtil.overlaps(item))
			{
				if (i != selectedIndex)
					selectItem(i);
				accept();
				return;
			}
		}
	}
	#end

	override function destroy():Void
	{
		onChange.destroy();
		onAcceptPress.destroy();
		onAccept.destroy();
		itemsByName.clear();
		super.destroy();
	}
}
