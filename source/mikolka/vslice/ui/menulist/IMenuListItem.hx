package mikolka.vslice.ui.menulist;

interface IMenuListItem
{
	public var itemName:String;
	public var callback:Void->Void;
	public var fireInstantly:Bool;
	public var selected(get, set):Bool;
}
