package mikolka.funkin;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.IFlxGroupable;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.util.FlxColor;
import flixel.util.FlxDestroyUtil;
import flixel.util.FlxSort;
import mikolka.funkin.utils.SortUtil;

typedef FunkinSpriteGroup = FunkinGroup<FlxSprite>;

class FunkinGroup<T:FlxSprite> extends FlxSprite implements IFlxGroupable<T>
{
  public function setChildClipRect(child:FlxSprite, ?localClip:FlxRect):Void
  {
    child.clipRect = localClip;
  }

  public function updateClipRects():Void {}

  public var vcamPoint:Null<FlxPoint> = null;

  public var children:Array<T>;

  public var members(get, never):Array<T>;

  function get_members():Array<T>
  {
    return children;
  }

  public var size(get, never):Int;

  function get_size():Int
  {
    return children.length;
  }

  public var length(get, never):Int;

  function get_length():Int
  {
    return size;
  }

  public var maxSize(default, set):Int = 0;

  function set_maxSize(value:Int):Int
  {
    if (value < 0) value = 0;

    maxSize = value;

    if (size > maxSize && maxSize > 0)
    {
      for (child in 0...size)
      {
        if (child > maxSize) remove(children[child]);
      }
    }

    return maxSize;
  }

  public var customChildUpdate:Bool = false;

  public var preciseScale:Bool = true;

  public var preciseAngle:Bool = true;

  override function get_width():Float
  {
    updateChildren();

    if (size < 1) return 0;

    var minLeft:Float = Math.POSITIVE_INFINITY;
    var maxRight:Float = Math.NEGATIVE_INFINITY;

    for (child in children)
    {
      if (child == null || !child.alive || !child.localVisible) continue;

      var left:Float;
      var right:Float;

      if (Std.isOfType(child, FunkinGroup))
      {
        var childGroup:FunkinGroup<Dynamic> = cast child;
        var childW:Float = childGroup.width;
        if (childW <= 0) continue;
        left = child.localX * scale.x;
        right = left + childW * scale.x;
      }
      else
      {
        left = child.localX * scale.x;
        right = left + child.frameWidth * child.scale.x;
      }

      if (left < minLeft) minLeft = left;
      if (right > maxRight) maxRight = right;
    }

    if (minLeft == Math.POSITIVE_INFINITY) return 0;
    return maxRight - minLeft;
  }

  override function get_height():Float
  {
    updateChildren();

    if (size < 1) return 0;

    var minTop:Float = Math.POSITIVE_INFINITY;
    var maxBottom:Float = Math.NEGATIVE_INFINITY;

    for (child in children)
    {
      if (child == null || !child.alive || !child.localVisible) continue;

      var top:Float;
      var bottom:Float;

      if (Std.isOfType(child, FunkinGroup))
      {
        var childGroup:FunkinGroup<Dynamic> = cast child;
        var childH:Float = childGroup.height;
        if (childH <= 0) continue;
        top = child.localY;
        bottom = top + childH * scale.y;
      }
      else
      {
        if (child.scale.y != scale.y * child.localScale.y) continue;
        top = child.localY;
        bottom = top + child.frameHeight * child.scale.y;
      }

      if (top < minTop) minTop = top;
      if (bottom > maxBottom) maxBottom = bottom;
    }

    if (minTop == Math.POSITIVE_INFINITY) return 0;
    return maxBottom - minTop;
  }

  public function resetOrigin():Void
  {
    if (size < 1) return;

    var upwardsMostSpr:T = sort(function(order:Int, a:T, b:T):Int
    {
      if (a == null || b == null) return 0;
      return FlxSort.byValues(order, y + a.localY, y + b.localY);
    }, false)[0];

    var leftMostSpr:T = sort(function(order:Int, a:T, b:T):Int
    {
      if (a == null || b == null) return 0;
      return FlxSort.byValues(order, x + a.localX, x + b.localX);
    }, false)[0];

    origin.set(leftMostSpr.localX + width / 2, upwardsMostSpr.localY + height / 2);
  }

  public function new(?x:Float, ?y:Float, ?maxSize:Int, ?preciseScale:Bool, ?preciseAngle:Bool)
  {
    super(x, y);

    children = [];

    this.maxSize = maxSize ?? 0;

    if (preciseScale != null) this.preciseScale = preciseScale;
    if (preciseAngle != null) this.preciseAngle = preciseAngle;
  }

  public inline function getChildAt(index:Int):Null<T>
  {
    if (index < 0 || index >= size) return null;

    return children[index];
  }

  override function getScreenPosition(?result:FlxPoint, ?camera:FlxCamera):FlxPoint
  {
    if (result == null) result = FlxPoint.get();
    if (camera == null) camera = getDefaultCamera();
    result.set(x, y);
    if (pixelPerfectPosition) result.floor();

    if (vcamPoint != null) return result.subtract((vcamPoint.x * scrollFactor.x) + camera.scroll.x, (vcamPoint.y * scrollFactor.y) + camera.scroll.y);

    return result.subtract(camera.scroll.x * scrollFactor.x, camera.scroll.y * scrollFactor.y);
  }

  public inline function setChildAt(index:Int, replacement:T):Void
  {
    if (index < 0 || index >= size) return;

    children[index] = replacement;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    updateChildren();

    for (child in children)
    {
      if (child != null && child.exists && child.active) child.update(elapsed);

      if (this.scrollFactor.x != 1 || this.scrollFactor.y != 1)
      {
        child.scrollFactor.set(child.scrollFactor.x * this.scrollFactor.x, child.scrollFactor.y * this.scrollFactor.y);
      }
    }
  }

  public function updateChildren():Void
  {
    if (customChildUpdate) return;

    final precise:Bool = preciseScale || preciseAngle;

    var cos:Float = 1;
    var sin:Float = 0;
    if (preciseAngle && angle != 0)
    {
      final radians:Float = angle * (Math.PI / 180);
      cos = Math.cos(radians);
      sin = Math.sin(radians);
    }

    final scaleX:Float = preciseScale ? scale.x : 1;
    final scaleY:Float = preciseScale ? scale.y : 1;

    for (child in children)
    {
      if (child != null && child.exists && child.active)
      {
        child.angle = angle + child.localAngle;
        child.scale.x = scale.x * child.localScale.x;
        child.scale.y = scale.y * child.localScale.y;

        if (precise)
        {
          final halfWidth:Float = child.width / 2;
          final halfHeight:Float = child.height / 2;

          final relX:Float = child.localX - origin.x + halfWidth;
          final relY:Float = child.localY - origin.y + halfHeight;

          child.x = x + (origin.x - halfWidth) + (scaleX * cos * relX) - (scaleY * sin * relY);
          child.y = y + (origin.y - halfHeight) + (scaleY * cos * relY) + (scaleX * sin * relX);
        }
        else
        {
          child.x = x + child.localX;
          child.y = y + child.localY;
        }

        child.alpha = alpha * child.localAlpha;
        child.visible = visible && child.localVisible;

        if (child.cameras != cameras) child.cameras = cameras;
      }
    }
  }

  public function add(child:T):Null<T>
  {
    if (maxSize > 0 && size >= maxSize) return null;

    children.push(child);
    child.container = cast this;

    return child;
  }

  public function make():Null<T>
  {
    if (maxSize > 0 && size >= maxSize) return null;

    var newChild:T = cast new FlxSprite();
    children.push(newChild);
    return newChild;
  }

  public function insert(child:T, index:Int):Null<T>
  {
    if (size < index) return null;
    children.insert(index, child);
    return child;
  }

  public function move(grp:FunkinGroup<T>, children:Array<T>):Void
  {
    for (child in children)
    {
      if (grp.children.contains(child))
      {
        grp.remove(child);
        add(child);

        child.localX = x - child.x;
        child.localY = y - child.y;
      }
    }
  }

  override public function destroy():Void
  {
    clear();

    super.destroy();
  }

  public function remove(child:T, splice:Bool = false):Null<T>
  {
    var index = children.indexOf(child);
    if (index != -1) children.splice(index, 1);

    child.container = null;

    return child;
  }

  public function forEach(func:T->Void):Void
  {
    for (child in children)
    {
      if (child != null)
      {
        func(child);
      }
    }
  }

  override public function draw():Void
  {
    for (child in children)
    {
      if (child != null && child.exists && child.visible)
      {
        child.draw();
      }
    }
  }

  public inline function sort(func:(Int, T, T) -> Int, setGroup:Bool = true, order = FlxSort.ASCENDING):Null<Array<T>>
  {
    if (setGroup)
    {
      children.sort(func.bind(order));
      return children;
    }
    else
    {
      var fakeKids = children.copy();
      fakeKids.sort(func.bind(order));
      return fakeKids;
    }
  }

  public function refresh():Void
  {
    sort(SortUtil.byZIndex);
  }

  public function getFirst(filter:T->Bool):Null<T>
  {
    for (child in children)
    {
      if (filter(child)) return child;
    }

    return null;
  }

  public inline function getFirstAlive():Null<T>
  {
    for (child in children)
    {
      if (child.exists && child.alive) return child;
    }

    return null;
  }

  public inline function isEmpty():Bool
  {
    return size == 0;
  }

  public inline function getFirstDead():Null<T>
  {
    for (child in children)
    {
      if (!child.alive) return child;
    }

    return null;
  }

  public inline function clear():Void
  {
    for (child in children)
    {
      child.destroy();
    }

    children = [];
  }

  public inline function countLiving():Int
  {
    var i = 0;

    for (child in children)
    {
      if (child.alive) i++;
    }

    return i;
  }

  public inline function countDead():Int
  {
    var i = 0;

    for (child in children)
    {
      if (!child.alive) i++;
    }

    return i;
  }

  public inline function getFirstAvailable():Null<T>
  {
    for (child in children)
    {
      if (!child.exists) return child;
    }

    return null;
  }

  public inline function getFirstNull():Int
  {
    for (child in 0...size)
    {
      if (children[child] == null) return child;
    }

    return -1;
  }

  public inline function getFirstExisting():Null<T>
  {
    for (child in children)
    {
      if (child.exists) return child;
    }

    return null;
  }

  public inline function getRandom(startIndex:Int = 0, length:Int = 0):Null<T>
  {
    if (size <= 0) return null;

    if (startIndex < 0) startIndex = 0;
    if (length <= 0) length = size;

    return FlxG.random.getObject(children, startIndex, length);
  }

  public function reviveChild(child:T):Void
  {
    if (child != null) child.revive();
  }

  override public function kill():Void
  {
    for (child in children)
    {
      if (child != null) child.kill();
    }

    super.kill();
  }

  override public function revive():Void
  {
    for (child in children)
    {
      if (child != null) child.revive();
    }

    super.revive();
  }

  override public function clone():FunkinGroup<T>
  {
    var group = new FunkinGroup<T>(x, y, maxSize);

    for (child in children)
    {
      group.add(cast child.clone());
    }

    return group;
  }

  override public function makeGraphic(Width:Int, Height:Int, Color:Int = FlxColor.WHITE, Unique:Bool = false, ?Key:String):FlxSprite
  {
    #if FLX_DEBUG
    throw 'This function is not supported in FunkinGroup';
    #end
    return this;
  }

  override public function loadGraphicFromSprite(Sprite:FlxSprite):FlxSprite
  {
    #if FLX_DEBUG
    throw 'This function is not supported in FunkinGroup';
    #end
    return this;
  }

  override public function loadGraphic(Graphic:flixel.system.FlxAssets.FlxGraphicAsset,
    Animated:Bool = false,
    Width:Int = 0,
    Height:Int = 0,
    Unique:Bool = false,
    ?Key:String):FlxSprite
  {
    return this;
  }

  override public function loadRotatedGraphic(Graphic:flixel.system.FlxAssets.FlxGraphicAsset,
    Rotations:Int = 16,
    Frame:Int = -1,
    AntiAliasing:Bool = false,
    AutoBuffer:Bool = false,
    ?Key:String):FlxSprite
  {
    #if FLX_DEBUG
    throw 'This function is not supported in FunkinGroup';
    #end
    return this;
  }

  override function get_pixels():openfl.display.BitmapData
  {
    return null;
  }

  override inline function calcFrame(RunOnCpp:Bool = false):Void
  {

  }

  override inline function resetHelpers():Void
  {
  }

  override public inline function stamp(Brush:FlxSprite, X:Int = 0, Y:Int = 0):Void
  {
  }

  override function set_frames(Frames:flixel.graphics.frames.FlxFramesCollection):flixel.graphics.frames.FlxFramesCollection
  {
    return Frames;
  }

  override inline function updateColorTransform():Void
  {
  }

  public inline function iterator(?filter:T->Bool):FunkinGroupIterator<T>
  {
    return new FunkinGroupIterator<T>(children, filter);
  }

  public inline function keyValueIterator()
  {
    return children.keyValueIterator();
  }
}

class FunkinGroupIterator<T>
{
  var _groupMembers:Array<T>;
  var _filter:T->Bool;
  var _cursor:Int;
  var _length:Int;

  public inline function new(groupMembers:Array<T>, ?filter:T->Bool)
  {
    _groupMembers = groupMembers;
    _filter = filter;
    _cursor = 0;
    _length = _groupMembers.length;
  }

  public inline function next()
  {
    return hasNext() ? _groupMembers[_cursor++] : null;
  }

  public inline function hasNext():Bool
  {
    while (_cursor < _length && (_groupMembers[_cursor] == null || _filter != null && !_filter(_groupMembers[_cursor])))
    {
      _cursor++;
    }
    return _cursor < _length;
  }
}
