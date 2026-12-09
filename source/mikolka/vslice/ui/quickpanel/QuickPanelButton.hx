package mikolka.vslice.ui.quickpanel;

import flixel.FlxG;
import mikolka.vslice.ui.quickpanel.QuickPanelGroup;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import mikolka.funkin.FunkinGroup;
import mikolka.funkin.utils.PropertyAnimator;
import mikolka.funkin.FunkinSound;

class QuickPanelButton extends FunkinSpriteGroup
{
  public static final ITEM_WIDTH:Int = 320;
  public static final ITEM_HEIGHT:Int = 100;
  public static final ICON_WIDTH:Int = 100;

  var boilShaderIcon:BoilShader;
  var boilShaderText:BoilShader;

  var BOIL_INTERVAL:Int = 4;

  var boilTimer:Float = 0;

  public var data:QuickPanelButtonData;

  public var selected(default, set):Bool;

  function set_selected(value:Bool):Bool
  {
    selected = value;
    updateSelected();
    return selected;
  }

  public var guide:FlxSprite;

  public var bg:FlxSprite;
  public var buttonText:FlxText;
  public var icon:FlxSprite;
  public var paScale:PropertyAnimator;
  public var paFade:PropertyAnimator;

  var ICON_SCALE_X:Float;
  var ICON_SCALE_Y:Float;

  public var curIndex:Int = 0;
  public var panelGroup:QuickPanelGroup;

  var left:Bool = true;

  var alphaMultiplier:Float = 0;

  public function repositionSide(_left:Bool = false)
  {
    left = _left;

    buttonText.localX = left ? guide.width - (ICON_WIDTH + buttonText.width + 20) : ICON_WIDTH + 20;
    icon.localX = left ? guide.width - ICON_WIDTH : 0;

    buttonText.alignment = left ? RIGHT : LEFT;
  }

  public function new(_data:QuickPanelButtonData)
  {
    super();

    data = _data;

    alphaMultiplier = data.disabled ? 0.5 : 1.0;

    guide = new FlxSprite(0, 0);
    guide.makeGraphic(ITEM_WIDTH, ITEM_HEIGHT, 0x00D1D1D1);
    guide.localAlpha = 0;
    guide.localX = 0;
    guide.localY = 0;
    add(guide);

    buttonText = new FlxText(0, 0, ITEM_WIDTH - (ICON_WIDTH + 20), '${data.text ?? 'NO TEXT'}', 30);
    buttonText.setFormat(Paths.font('FunkinOptions.otf'), 38, 0xFFCCCCCC, LEFT);
    buttonText.localX = ICON_WIDTH + 20;
    buttonText.localY = (ITEM_HEIGHT / 2) - (buttonText.height / 2);
    buttonText.offset.y = -6;
    add(buttonText);

    icon = new FlxSprite(0, 0);
    icon.loadGraphic(Paths.image('quick-panel/icons/${data.icon}'));
    add(icon);

    icon.antialiasing = true;
    icon.setGraphicSize(ICON_WIDTH, ICON_WIDTH);

    ICON_SCALE_X = icon.scale.x;
    ICON_SCALE_Y = icon.scale.y;

    icon.localScale.x = ICON_SCALE_X;
    icon.localScale.y = ICON_SCALE_Y;
    icon.updateHitbox();

    boilShaderIcon = new BoilShader();
    boilShaderIcon.bumpTimer();
    boilShaderIcon.amount = 100;

    boilShaderText = new BoilShader();
    boilShaderText.bumpTimer();
    boilShaderText.amount = 100;

    buttonText.shader = boilShaderText;
    icon.shader = boilShaderIcon;

    resetOrigin();
    updateSelected();

    setupAnims();

    paFade.playAnimation('release');
  }

  public function setupAnims()
  {
    paFade = new PropertyAnimator(this);

    paFade.addAnimationByName('fade', 24);

    paFade.addProperty('fade', 'localAlpha', [
      1.0 * alphaMultiplier,
      0.5 * alphaMultiplier,
      0.2 * alphaMultiplier,
      0.1 * alphaMultiplier,
      0.1 * alphaMultiplier,
      0.0 * alphaMultiplier
    ]);

    paFade.addAnimationByName('press', 24);

    paFade.addProperty('press', 'localAlpha', [0.7 * alphaMultiplier]);

    paFade.addAnimationByName('release', 24);

    paFade.addProperty('release', 'localAlpha', [1.0 * alphaMultiplier]);

    paFade.setDefaultProperties();

    paScale = new PropertyAnimator(this);

    paScale.addAnimationByName('bump', 30);

    paScale.addProperty('bump', 'icon.localScale.x', [
      ICON_SCALE_X + 0.05,
      ICON_SCALE_X + 0.05,
      ICON_SCALE_X + 0.02,
      ICON_SCALE_X + 0.02,
      ICON_SCALE_X + 0.02,
      ICON_SCALE_X + 0.02,
      ICON_SCALE_X - 0.01,
      ICON_SCALE_X - 0.01,
      ICON_SCALE_X - 0.01,
      ICON_SCALE_X - 0.01,
      ICON_SCALE_X
    ]);

    paScale.addProperty('bump', 'icon.localScale.y', [
      ICON_SCALE_Y + 0.05,
      ICON_SCALE_Y + 0.05,
      ICON_SCALE_Y + 0.02,
      ICON_SCALE_Y + 0.02,
      ICON_SCALE_Y + 0.02,
      ICON_SCALE_Y + 0.02,
      ICON_SCALE_Y - 0.01,
      ICON_SCALE_Y - 0.01,
      ICON_SCALE_Y - 0.01,
      ICON_SCALE_Y - 0.01,
      ICON_SCALE_Y
    ]);

    paScale.addProperty('bump', 'localScale.x', [
      1.04,
      1.04,
      1.04,
      1.04,
      1.04,
      1.04,
      0.98,
      0.98,
      0.98,
      0.98,
      1
    ]);

    paScale.addProperty('bump', 'localScale.y', [
      1.04,
      1.04,
      1.04,
      1.04,
      1.04,
      1.04,
      0.98,
      0.98,
      0.98,
      0.98,
      1
    ]);

    paScale.addAnimationByName('bumpBig', 30);

    paScale.addProperty('bumpBig', 'icon.localScale.x', [
      ICON_SCALE_X + 0.05,
      ICON_SCALE_X + 0.05,
      ICON_SCALE_X + 0.02,
      ICON_SCALE_X + 0.02,
      ICON_SCALE_X + 0.02,
      ICON_SCALE_X + 0.02,
      ICON_SCALE_X - 0.01,
      ICON_SCALE_X - 0.01,
      ICON_SCALE_X - 0.01,
      ICON_SCALE_X - 0.01,
      ICON_SCALE_X
    ]);

    paScale.addProperty('bumpBig', 'icon.localScale.y', [
      ICON_SCALE_Y + 0.05,
      ICON_SCALE_Y + 0.05,
      ICON_SCALE_Y + 0.02,
      ICON_SCALE_Y + 0.02,
      ICON_SCALE_Y + 0.02,
      ICON_SCALE_Y + 0.02,
      ICON_SCALE_Y - 0.01,
      ICON_SCALE_Y - 0.01,
      ICON_SCALE_Y - 0.01,
      ICON_SCALE_Y - 0.01,
      ICON_SCALE_Y
    ]);

    paScale.addProperty('bumpBig', 'localScale.x', [
      1.2,
      1.2,
      1.2,
      1.2,
      1.2,
      1.2,
      0.95,
      0.95,
      0.95,
      0.95,
      1
    ]);

    paScale.addProperty('bumpBig', 'localScale.y', [
      1.2,
      1.2,
      1.2,
      1.2,
      1.2,
      1.2,
      0.95,
      0.95,
      0.95,
      0.95,
      1
    ]);

    paScale.setDefaultProperties();

    icon.localScale.x = ICON_SCALE_X;
    icon.localScale.y = ICON_SCALE_Y;
  }

  function updateSelected()
  {
    icon.color = selected ? FlxColor.BLACK : 0xFFCCCCCC;
    buttonText.color = selected ? FlxColor.BLACK : 0xFFCCCCCC;

    boilShaderIcon.amount = selected ? 1.5 : 0.5;
    boilShaderText.amount = selected ? 1.5 : 0.5;

    BOIL_INTERVAL = selected ? 4 : 8;

    if (paScale != null)
    {
      paScale.stop();

      localScale.x = 1;
      localScale.y = 1;
      icon.localScale.x = ICON_SCALE_X;
      icon.localScale.y = ICON_SCALE_Y;
    }

    if (selected)
    {
      paScale.playAnimation('bump');
    }
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);

    boilTimer -= elapsed;

    if (boilTimer <= 0)
    {
      boilTimer = BOIL_INTERVAL / 24;
      boilShaderIcon.updateBoil();
      boilShaderText.updateBoil();
    }

    #if TOUCH_CONTROLS_ALLOWED
    if (TouchUtil.justPressed && TouchUtil.overlaps(this))
    {
      paFade.playAnimation('press');

      FunkinSound.playOnce('quick-panel/menu-press', 0.1);
    }

    if (TouchUtil.justReleased)
    {
      paFade.playAnimation('release');

      if (TouchUtil.overlaps(this) && !panelGroup.lock)
      {
        panelGroup.changeSelection(curIndex, true);
      }
    }
    #end
  }

  public function doCallback()
  {
    if (data.callback != null) data.callback();
  }

  override function destroy():Void
  {
    FlxTween.cancelTweensOf(this);
    FlxTween.cancelTweensOf(this.scale);
    super.destroy();
  }
}
