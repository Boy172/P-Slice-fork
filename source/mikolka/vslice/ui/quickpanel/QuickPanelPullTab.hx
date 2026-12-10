package mikolka.vslice.ui.quickpanel;

import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.frames.FlxFrame;
import flixel.graphics.frames.FlxFrame.FlxFrameAngle;
import flixel.math.FlxMatrix;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import mikolka.vslice.ui.quickpanel.QuickPanelGroup.PanelState;
import openfl.display.BlendMode;
import openfl.geom.ColorTransform;

class QuickPanelPullTab extends FlxSprite
{
  public var tabWidth(default, null):Float = 0;
  public var tabHeight(default, null):Float = 0;

  var atlas:FlxAtlasFrames;
  var spriteFrames:Array<FlxFrame> = [];
  var timeline:Array<Array<Array<Float>>> = [];
  var labels:Map<String, Array<Int>> = new Map();
  var originX:Float = 0;
  var originY:Float = 0;

  var currentName:String = '';
  var rangeStart:Int = 0;
  var rangeLength:Int = 1;
  var rangeFrame:Int = 0;
  var rangeFps:Float = 24;
  var rangeLoop:Bool = true;
  var playing:Bool = false;
  var frameTimer:Float = 0;

  var pieceMatrix:FlxMatrix = new FlxMatrix();
  var normalTransform:ColorTransform = new ColorTransform();
  var darkTransform:ColorTransform = new ColorTransform(0, 0, 0, 1, 0, 0, 0, 0);

  public function new(x:Float, y:Float, keyboard:Bool = false)
  {
    super(x, y);
    var folder:String = keyboard ? 'tabSquareKeyboard' : 'tabSquare';
    var data:Dynamic = haxe.Json.parse(keyboard ? QuickPanelTabData.KEYBOARD : QuickPanelTabData.TOUCH);
    atlas = new FlxAtlasFrames(Paths.image('quick-panel/$folder/spritemap1'));
    var sheet:Array<Array<Float>> = data.s;
    for (i in 0...sheet.length)
    {
      var s = sheet[i];
      var rotated:Bool = s[4] > 0;
      var size:FlxPoint = rotated ? FlxPoint.get(s[3], s[2]) : FlxPoint.get(s[2], s[3]);
      spriteFrames.push(atlas.addAtlasFrame(FlxRect.get(s[0], s[1], s[2], s[3]), size, FlxPoint.get(), 'tab$i', rotated ? FlxFrameAngle.ANGLE_NEG_90 : FlxFrameAngle.ANGLE_0));
    }
    timeline = data.f;
    for (name in Reflect.fields(data.l))
      labels.set(name, Reflect.field(data.l, name));
    var b:Array<Float> = data.b;
    originX = b[0];
    originY = b[1];
    tabWidth = b[2];
    tabHeight = b[3];
    width = tabWidth;
    height = tabHeight;
    antialiasing = true;
    playAnimation('idleLeft');
  }

  function setupRange(name:String):Bool
  {
    var range = labels.get(name);
    if (range == null) return false;
    rangeStart = range[0];
    rangeLength = range[1];
    switch (name)
    {
      case 'idleLeft', 'idleRight':
        rangeFps = 24;
        rangeLoop = true;
      case 'held':
        rangeFps = 30;
        rangeLoop = true;
      case 'release':
        rangeFps = 30;
        rangeLoop = false;
      default:
        rangeFps = 24;
        rangeLoop = false;
    }
    return true;
  }

  public function playAnimation(name:String):Void
  {
    if (currentName == name && playing && rangeLoop) return;
    if (!setupRange(name)) return;
    currentName = name;
    rangeFrame = 0;
    frameTimer = 0;
    playing = true;
  }

  public function press(state:PanelState)
  {
    switch (state)
    {
      case CLOSED:
        playAnimation('pressLeft');
      case OPEN:
        playAnimation('pressRight');
      default:
    }
  }

  public function grab(state:PanelState)
  {
    playAnimation('held');
  }

  public function release(state:PanelState)
  {
    switch (state)
    {
      case OPEN:
        playAnimation('release');
      default:
        playAnimation('idleLeft');
    }
  }

  public function playIdle(state:PanelState)
  {
    switch (state)
    {
      case CLOSED:
        playAnimation('idleLeft');
      case OPENING:
        playAnimation('held');
      case OPEN:
        playAnimation('idleRight');
      default:
    }
  }

  function onAnimationFinished():Void
  {
    switch (currentName)
    {
      case 'release':
        playIdle(OPEN);
      default:
    }
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!playing) return;
    frameTimer += elapsed;
    var step:Float = 1 / rangeFps;
    while (playing && frameTimer >= step)
    {
      frameTimer -= step;
      rangeFrame++;
      if (rangeFrame >= rangeLength)
      {
        if (rangeLoop)
          rangeFrame = 0;
        else
        {
          rangeFrame = rangeLength - 1;
          playing = false;
          onAnimationFinished();
        }
      }
    }
  }

  override function draw():Void
  {
    if (!visible || alpha <= 0) return;
    var pieces = timeline[rangeStart + rangeFrame];
    if (pieces == null) return;
    normalTransform.alphaMultiplier = alpha;
    darkTransform.alphaMultiplier = alpha;
    for (camera in getCamerasLegacy())
    {
      if (camera == null || !camera.exists || !camera.visible) continue;
      getScreenPosition(_point, camera);
      for (p in pieces)
      {
        var frame:FlxFrame = spriteFrames[Std.int(p[0])];
        if (frame == null) continue;
        frame.prepareMatrix(_matrix);
        pieceMatrix.setTo(p[1], p[2], p[3], p[4], p[5], p[6]);
        _matrix.concat(pieceMatrix);
        _matrix.translate(-originX, -originY);
        if (flipX)
        {
          _matrix.scale(-1, 1);
          _matrix.translate(tabWidth, 0);
        }
        _matrix.translate(_point.x, _point.y);
        camera.drawPixels(frame, null, _matrix, p[7] > 0 ? darkTransform : normalTransform, BlendMode.NORMAL, antialiasing);
      }
    }
  }

  override function destroy():Void
  {
    spriteFrames = null;
    timeline = null;
    atlas = null;
    super.destroy();
  }
}
