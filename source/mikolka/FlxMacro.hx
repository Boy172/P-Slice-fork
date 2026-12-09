package mikolka;

#if macro
class FlxMacro
{
  public static macro function buildFlxBasic():Array<haxe.macro.Expr.Field>
  {
    var pos:haxe.macro.Expr.Position = haxe.macro.Context.currentPos();
    var fields:Array<haxe.macro.Expr.Field> = haxe.macro.Context.getBuildFields();

    var hasZIndex:Bool = false;
    var hasLocal:Bool = false;

    for (f in fields)
    {
      if (f.name == "zIndex") hasZIndex = true;
      if (f.name == "localX") hasLocal = true;
    }

    if (!hasZIndex)
    {
      fields.push({
        name: "zIndex",
        access: [haxe.macro.Expr.Access.APublic],
        kind: haxe.macro.Expr.FieldType.FVar(macro :Int, macro $v{0}),
        pos: pos,
      });
    }

    if (hasLocal) return fields;

    var extra:Array<haxe.macro.Expr.Field> = (macro class LocalTransform
    {
      public var localX:Float = 0;
      public var localY:Float = 0;
      public var localAngle:Float = 0;
      public var localAlpha:Float = 1;
      public var localVisible:Bool = true;

      var _localScale:flixel.math.FlxPoint = null;

      public var localScale(get, never):flixel.math.FlxPoint;

      function get_localScale():flixel.math.FlxPoint
      {
        if (_localScale == null) _localScale = flixel.math.FlxPoint.get(1, 1);
        return _localScale;
      }
    }).fields;

    for (f in extra)
    {
      f.pos = pos;
      fields.push(f);
    }

    return fields;
  }
}
#end
