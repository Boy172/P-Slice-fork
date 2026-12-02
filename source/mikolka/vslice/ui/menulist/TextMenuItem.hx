package mikolka.vslice.ui.menulist;

import mikolka.vslice.components.VSliceBoldText;

class TextMenuItem extends VSliceBoldText implements IMenuListItem
{
	public var itemName:String = '';
	public var callback:Void->Void;
	public var fireInstantly:Bool = false;
	public var selected(get, set):Bool;

	var isSelected:Bool = false;

	public function new(x:Float, y:Float, label:String, ?callback:Void->Void, textScale:Float = 1)
	{
		super(x, y, label, textScale);
		this.callback = callback;
		set_selected(false);
	}

	function get_selected():Bool
	{
		return isSelected;
	}

	function set_selected(value:Bool):Bool
	{
		isSelected = value;
		alpha = value ? 1.0 : 0.6;
		return value;
	}
}
