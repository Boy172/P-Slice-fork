package states.editors;

import flixel.FlxSubState;
import flixel.group.FlxGroup;
import flixel.input.touch.FlxTouch;
import flixel.graphics.FlxGraphic;
import flixel.util.FlxSpriteUtil;
import haxe.io.Path;
import haxe.Timer;
import openfl.media.Sound;
import backend.Song;
import backend.CodenameChart;
import backend.StageData;
import backend.Difficulty;
import objects.Note;
import states.editors.content.PsychJsonPrinter;
import states.editors.content.FileDialogHandler;

typedef MNoteEnt = {t:Float, c:Int, l:Float, ty:String};
typedef MEventEnt = {t:Float, list:Array<Array<String>>};
typedef MSecProps = {mh:Bool, gf:Bool, alt:Bool, ch:Bool, bpm:Float, beats:Float};
typedef MSnapshot = {n:Array<MNoteEnt>, e:Array<MEventEnt>, s:Array<MSecProps>, bpm:Float};

class MPtr
{
	public static var down:Bool = false;
	public static var just:Bool = false;
	public static var up:Bool = false;
	public static var x:Float = 0;
	public static var y:Float = 0;
	static var touchCooldown:Int = 0;

	public static function update():Void
	{
		just = false;
		up = false;
		down = false;
		var found:FlxTouch = null;
		for (t in FlxG.touches.list)
		{
			if (t != null && (t.pressed || t.justReleased))
			{
				found = t;
				break;
			}
		}
		if (found != null)
		{
			touchCooldown = 4;
			just = found.justPressed;
			up = found.justReleased;
			down = found.pressed;
			x = found.x;
			y = found.y;
			return;
		}
		if (touchCooldown > 0)
		{
			touchCooldown--;
			return;
		}
		just = FlxG.mouse.justPressed;
		up = FlxG.mouse.justReleased;
		down = FlxG.mouse.pressed;
		x = FlxG.mouse.x;
		y = FlxG.mouse.y;
	}
}

class SprPool<T:FlxSprite>
{
	public var items:Array<T> = [];
	var n:Int = 0;
	var group:FlxGroup;
	var make:Void->T;

	public function new(group:FlxGroup, make:Void->T)
	{
		this.group = group;
		this.make = make;
	}

	public inline function begin():Void
		n = 0;

	public function next():T
	{
		if (n >= items.length)
		{
			var s:T = make();
			group.add(s);
			items.push(s);
		}
		var spr:T = items[n++];
		spr.visible = true;
		return spr;
	}

	public function end():Void
	{
		for (i in n...items.length)
			items[i].visible = false;
	}
}

class MBtn
{
	public var bg:FlxSprite;
	public var label:FlxText;
	public var action:Void->Void;
	public var baseColor:Int;
	public var baseSize:Int;
	public var repeat:Bool = false;
	public var shown(default, set):Bool = true;
	public var active:Bool = true;
	var flashT:Float = 0;
	var w:Float;
	var h:Float;

	public function new(x:Float, y:Float, w:Float, h:Float, text:String, color:Int, size:Int, action:Void->Void)
	{
		this.w = w;
		this.h = h;
		this.action = action;
		this.baseColor = color;
		this.baseSize = size;

		bg = new FlxSprite(x, y);
		bg.makeGraphic(Std.int(w), Std.int(h), FlxColor.TRANSPARENT, true);
		FlxSpriteUtil.drawRect(bg, 1, 1, w - 2, h - 2, FlxColor.WHITE, {thickness: 2, color: FlxColor.BLACK});
		bg.color = color;
		bg.scrollFactor.set();

		label = new FlxText(x + 4, y, w - 8, text, size);
		label.font = Paths.font('vcr.ttf');
		label.alignment = CENTER;
		label.color = FlxColor.WHITE;
		label.scrollFactor.set();
		setText(text);
	}

	var lastText:String = null;

	public function setText(text:String):Void
	{
		if (text == lastText)
			return;
		lastText = text;
		label.size = baseSize;
		label.text = text;
		var s:Int = baseSize;
		while (label.height > h - 6 && s > 11)
		{
			s--;
			label.size = s;
		}
		label.y = bg.y + (h - label.height) / 2;
	}

	public function setColor(c:Int):Void
	{
		baseColor = c;
		bg.color = c;
	}

	public function hit(px:Float, py:Float):Bool
		return shown && active && px >= bg.x && px <= bg.x + w && py >= bg.y && py <= bg.y + h;

	public function press():Void
	{
		flashT = 0.12;
		bg.color = FlxColor.interpolate(baseColor, FlxColor.WHITE, 0.45);
		if (action != null)
			action();
	}

	public function tick(dt:Float):Void
	{
		if (flashT > 0)
		{
			flashT -= dt;
			if (flashT <= 0)
				bg.color = baseColor;
		}
	}

	public function addTo(g:FlxGroup):MBtn
	{
		g.add(bg);
		g.add(label);
		return this;
	}

	function set_shown(v:Bool):Bool
	{
		shown = v;
		bg.visible = v;
		label.visible = v;
		return v;
	}
}

class ChartPicker extends FlxSubState
{
	var items:Array<String>;
	var onPick:Int->Void;
	var title:String;
	var selected:Int;
	var rowBgs:Array<FlxSprite> = [];
	var rowTxts:Array<FlxText> = [];
	var scroll:Float = 0;
	var rowH:Float = 62;
	var listX:Float;
	var listW:Float;
	var listTop:Float = 70;
	var listBot:Float;
	var dragging:Bool = false;
	var dragMoved:Bool = false;
	var startY:Float = 0;
	var startScroll:Float = 0;
	var closeBtn:MBtn;

	public function new(title:String, items:Array<String>, onPick:Int->Void, selected:Int = -1)
	{
		super();
		this.title = title;
		this.items = items;
		this.onPick = onPick;
		this.selected = selected;
	}

	override function create()
	{
		super.create();
		listX = FlxG.width * 0.12;
		listW = FlxG.width * 0.76;
		listBot = FlxG.height - 100;

		var dim:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF0C0C14);
		dim.alpha = 0.94;
		dim.scrollFactor.set();
		add(dim);

		for (i in 0...items.length)
		{
			var bg:FlxSprite = new FlxSprite(listX, 0).makeGraphic(Std.int(listW), Std.int(rowH - 6), i == selected ? 0xFF2E6B4A : 0xFF2B2B40);
			bg.scrollFactor.set();
			add(bg);
			rowBgs.push(bg);

			var txt:FlxText = new FlxText(listX + 16, 0, listW - 32, items[i], 26);
			txt.font = Paths.font('vcr.ttf');
			txt.color = FlxColor.WHITE;
			txt.scrollFactor.set();
			add(txt);
			rowTxts.push(txt);
		}

		var top:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, Std.int(listTop), 0xFF0C0C14);
		top.scrollFactor.set();
		add(top);

		var ttl:FlxText = new FlxText(0, 16, FlxG.width, title, 30);
		ttl.font = Paths.font('vcr.ttf');
		ttl.alignment = CENTER;
		ttl.scrollFactor.set();
		add(ttl);

		var bot:FlxSprite = new FlxSprite(0, listBot).makeGraphic(FlxG.width, FlxG.height - Std.int(listBot), 0xFF0C0C14);
		bot.scrollFactor.set();
		add(bot);

		closeBtn = new MBtn(FlxG.width / 2 - 140, listBot + 12, 280, 76, 'Cerrar', 0xFF8A3A3A, 30, function() close());
		closeBtn.addTo(this);

		if (selected > 0)
			scroll = selected * rowH - (listBot - listTop) / 2 + rowH / 2;
		clampScroll();
		layoutRows();
	}

	function clampScroll():Void
	{
		var maxS:Float = Math.max(0, items.length * rowH - (listBot - listTop));
		scroll = FlxMath.bound(scroll, 0, maxS);
	}

	function layoutRows():Void
	{
		for (i in 0...items.length)
		{
			var y:Float = listTop + i * rowH - scroll;
			var vis:Bool = (y + rowH > listTop && y < listBot);
			rowBgs[i].visible = rowTxts[i].visible = vis;
			rowBgs[i].y = y + 3;
			rowTxts[i].y = y + 3 + (rowH - 6 - rowTxts[i].height) / 2;
		}
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		MPtr.update();
		closeBtn.tick(elapsed);

		#if android
		if (FlxG.android.justReleased.BACK)
		{
			close();
			return;
		}
		#end
		if (FlxG.keys.justPressed.ESCAPE)
		{
			close();
			return;
		}

		if (MPtr.just)
		{
			if (closeBtn.hit(MPtr.x, MPtr.y))
			{
				closeBtn.press();
				return;
			}
			if (MPtr.y >= listTop && MPtr.y < listBot)
			{
				dragging = true;
				dragMoved = false;
				startY = MPtr.y;
				startScroll = scroll;
			}
		}

		if (dragging && MPtr.down)
		{
			var dy:Float = MPtr.y - startY;
			if (Math.abs(dy) > 12)
				dragMoved = true;
			if (dragMoved)
			{
				scroll = startScroll - dy;
				clampScroll();
				layoutRows();
			}
		}

		if (MPtr.up && dragging)
		{
			dragging = false;
			if (!dragMoved && MPtr.y >= listTop && MPtr.y < listBot)
			{
				var idx:Int = Math.floor((MPtr.y - listTop + scroll) / rowH);
				if (idx >= 0 && idx < items.length)
				{
					close();
					if (onPick != null)
						onPick(idx);
				}
			}
		}
	}
}

class ChartPrompt extends FlxSubState
{
	var title:String;
	var text:String;
	var onOk:String->Void;
	var buttons:Array<MBtn> = [];
	var inputTxt:FlxText;
	var page:Int = 0;
	var shift:Bool = false;
	var keyBtns:Array<MBtn> = [];
	var pageBtn:MBtn;
	var shiftBtn:MBtn;
	var holdBtn:MBtn;
	var holdT:Float = 0;
	var repT:Float = 0;
	var blink:Float = 0;

	static final PAGE0:Array<String> = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
	static final PAGE1:Array<String> = ['1234567890', '-_.,:;\'"!?', '{}[]()/+='];

	public function new(title:String, text:String, onOk:String->Void)
	{
		super();
		this.title = title;
		this.text = text == null ? '' : text;
		this.onOk = onOk;
	}

	override function create()
	{
		super.create();
		var dim:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF0C0C14);
		dim.alpha = 0.96;
		dim.scrollFactor.set();
		add(dim);

		var ttl:FlxText = new FlxText(0, 12, FlxG.width, title, 28);
		ttl.font = Paths.font('vcr.ttf');
		ttl.alignment = CENTER;
		ttl.scrollFactor.set();
		add(ttl);

		var boxX:Float = 24;
		var boxW:Float = FlxG.width - 48;
		var box:FlxSprite = new FlxSprite(boxX, 56).makeGraphic(Std.int(boxW), 64, 0xFF1F1F30);
		box.scrollFactor.set();
		add(box);

		inputTxt = new FlxText(boxX + 12, 66, boxW - 24, '', 34);
		inputTxt.font = Paths.font('vcr.ttf');
		inputTxt.color = FlxColor.YELLOW;
		inputTxt.scrollFactor.set();
		add(inputTxt);

		buildKeys();
		refreshText();
	}

	function clearKeys():Void
	{
		for (b in keyBtns)
		{
			remove(b.bg, true);
			remove(b.label, true);
			b.bg.destroy();
			b.label.destroy();
		}
		keyBtns = [];
	}

	function buildKeys():Void
	{
		clearKeys();
		var rows:Array<String> = page == 0 ? PAGE0 : PAGE1;
		var gap:Float = 8;
		var kw:Float = (FlxG.width - 48 - gap * 9) / 10;
		var kh:Float = 80;
		var y0:Float = 140;

		for (r in 0...rows.length)
		{
			var chars:String = rows[r];
			var extra:Int = (r == 2) ? (page == 0 ? 2 : 1) : 0;
			var slots:Int = chars.length + extra;
			var rowW:Float = slots * kw + (slots - 1) * gap;
			var x:Float = (FlxG.width - rowW) / 2;
			var y:Float = y0 + r * (kh + gap);

			if (r == 2 && page == 0)
			{
				shiftBtn = new MBtn(x, y, kw, kh, shift ? 'ABC' : 'abc', shift ? 0xFFE0A020 : 0xFF444458, 26, function()
				{
					shift = !shift;
					buildKeys();
				});
				shiftBtn.addTo(this);
				keyBtns.push(shiftBtn);
				x += kw + gap;
			}

			for (i in 0...chars.length)
			{
				var ch:String = chars.charAt(i);
				var show:String = (page == 0 && shift) ? ch.toUpperCase() : ch;
				var b:MBtn = new MBtn(x, y, kw, kh, show, 0xFF35354F, 34, function() typeChar(show));
				b.addTo(this);
				keyBtns.push(b);
				x += kw + gap;
			}

			if (r == 2)
			{
				var back:MBtn = new MBtn(x, y, kw, kh, '<-', 0xFF8A3A3A, 32, backspace);
				back.repeat = true;
				back.addTo(this);
				keyBtns.push(back);
			}
		}

		var y3:Float = y0 + 3 * (kh + gap);
		var total:Float = FlxG.width - 48;
		var unit:Float = (total - gap * 4) / 8;
		var x3:Float = 24;

		pageBtn = new MBtn(x3, y3, unit * 1.5, kh, page == 0 ? '123/@' : 'abc', 0xFF444458, 26, function()
		{
			page = 1 - page;
			buildKeys();
		});
		pageBtn.addTo(this);
		keyBtns.push(pageBtn);
		x3 += unit * 1.5 + gap;

		var space:MBtn = new MBtn(x3, y3, unit * 2.5, kh, 'Espacio', 0xFF35354F, 26, function() typeChar(' '));
		space.addTo(this);
		keyBtns.push(space);
		x3 += unit * 2.5 + gap;

		var clearB:MBtn = new MBtn(x3, y3, unit * 1.5, kh, 'Limpiar', 0xFF8A5A2A, 24, function()
		{
			text = '';
			refreshText();
		});
		clearB.addTo(this);
		keyBtns.push(clearB);
		x3 += unit * 1.5 + gap;

		var okB:MBtn = new MBtn(x3, y3, unit * 1.5, kh, 'OK', 0xFF2E8B57, 30, function()
		{
			close();
			if (onOk != null)
				onOk(text);
		});
		okB.addTo(this);
		keyBtns.push(okB);

		var cancel:MBtn = new MBtn(24, y3 + kh + gap + 6, 260, 70, 'Cancelar', 0xFF8A3A3A, 26, function() close());
		cancel.addTo(this);
		keyBtns.push(cancel);
	}

	function typeChar(c:String):Void
	{
		text += c;
		refreshText();
	}

	function backspace():Void
	{
		if (text.length > 0)
			text = text.substr(0, text.length - 1);
		refreshText();
	}

	function refreshText():Void
	{
		var shown:String = text;
		if (shown.length > 38)
			shown = '...' + shown.substr(shown.length - 36);
		inputTxt.text = shown + (blink < 0.5 ? '|' : ' ');
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		MPtr.update();

		blink += elapsed;
		if (blink >= 1)
			blink = 0;
		refreshText();

		for (b in keyBtns)
			b.tick(elapsed);

		#if android
		if (FlxG.android.justReleased.BACK)
		{
			close();
			return;
		}
		#end
		if (FlxG.keys.justPressed.ESCAPE)
		{
			close();
			return;
		}

		if (MPtr.just)
		{
			holdBtn = null;
			for (b in keyBtns)
			{
				if (b.hit(MPtr.x, MPtr.y))
				{
					holdBtn = b;
					holdT = 0;
					repT = 0;
					b.press();
					break;
				}
			}
		}

		if (holdBtn != null && MPtr.down && holdBtn.repeat)
		{
			holdT += elapsed;
			if (holdT > 0.4)
			{
				repT += elapsed;
				if (repT > 0.07)
				{
					repT = 0;
					if (holdBtn.action != null)
						holdBtn.action();
				}
			}
		}

		if (MPtr.up)
			holdBtn = null;
	}
}

class MobileChartingState extends MusicBeatState
{
	public static var useSimple:Bool = #if mobile true #else false #end;

	public static function open(?shouldReset:Bool = true):MusicBeatState
	{
		if (useSimple)
			return new MobileChartingState(shouldReset);
		return new ChartingState(shouldReset);
	}

	static inline var COLS:Int = 8;
	static inline var TOP_H:Int = 64;
	static inline var HEAD_H:Int = 26;
	static inline var BOT_H:Int = 100;
	static inline var TL_H:Int = 28;
	static inline var SEC_W:Int = 84;
	static inline var EV_W:Int = 150;
	static inline var COL_W:Int = 76;
	static inline var ROW_H:Int = 50;
	static inline var ROW_GAP:Int = 5;

	static final NOTE_COLORS:Array<Int> = [0xFFC24B99, 0xFF00D8F0, 0xFF12FA05, 0xFFF9393F];
	static final ZOOMS:Array<Float> = [60, 90, 130, 180, 240, 320, 440];

	var _shouldReset:Bool = true;

	var snapList:Array<Int> = [4, 8, 12, 16, 24, 32, 48, 64];
	var snapIdx:Int = 3;
	var zoomIdx:Int = 3;
	var beatH:Float = 180;

	var ents:Array<MNoteEnt> = [];
	var evs:Array<MEventEnt> = [];
	var maxLen:Float = 0;

	var secStart:Array<Float> = [];
	var secBeat:Array<Float> = [];
	var secBpmA:Array<Float> = [];
	var secBeatsA:Array<Float> = [];

	var curT:Float = 0;
	var viewBeat:Float = 0;
	var songLen:Float = 120000;
	var hasAudio:Bool = false;
	var playing:Bool = false;
	var lastMusicTime:Float = -1;
	var playRate:Float = 1;
	var hitsoundOn:Bool = true;

	var vocals:FlxSound = new FlxSound();
	var opponentVocals:FlxSound = new FlxSound();

	var eraseMode:Bool = false;
	var dirty:Bool = false;
	var fromCodename:Bool = false;
	var cneName:String = '';
	var newType:String = '';
	var lastEventName:String = '';
	var selNote:MNoteEnt = null;
	var selEv:MEventEnt = null;
	var evIdx:Int = 0;

	var noteTypes:Array<String> = [];
	var eventsList:Array<Array<String>> = [];

	var undoStack:Array<MSnapshot> = [];
	var redoStack:Array<MSnapshot> = [];
	var lastUndoKind:String = '';
	var lastUndoTime:Float = -10;

	var fileDialog:FileDialogHandler = new FileDialogHandler();

	var W:Float;
	var H:Float;
	var mL:Float;
	var secX:Float;
	var evX:Float;
	var noteX:Float;
	var gridRight:Float;
	var gridTop:Float;
	var gridBottom:Float;
	var strumY:Float;
	var panelX:Float;
	var panelW:Float;
	var tlY:Float;

	var gridLayer:FlxGroup = new FlxGroup();
	var susLayer:FlxGroup = new FlxGroup();
	var selLayer:FlxGroup = new FlxGroup();
	var noteLayer:FlxGroup = new FlxGroup();
	var textLayer:FlxGroup = new FlxGroup();
	var uiLayer:FlxGroup = new FlxGroup();

	var linePool:SprPool<FlxSprite>;
	var bandPool:SprPool<FlxSprite>;
	var susPool:SprPool<FlxSprite>;
	var evPool:SprPool<FlxSprite>;
	var notePools:Array<SprPool<FlxSprite>> = [];
	var textPool:SprPool<FlxText>;
	var evTextPool:SprPool<FlxText>;
	var secTextPool:SprPool<FlxText>;
	var noteGfx:Array<FlxGraphic> = [];

	var selSpr:FlxSprite;
	var strumLine:FlxSprite;
	var tlFill:FlxSprite;
	var tlMark:FlxSprite;
	var infoTxt:FlxText;
	var toastBg:FlxSprite;
	var toastTxt:FlxText;
	var toastT:Float = 0;

	var allBtns:Array<MBtn> = [];
	var playBtn:MBtn;
	var modeBtn:MBtn;
	var snapBtn:MBtn;

	var pIdle:Array<MBtn> = [];
	var pNote:Array<MBtn> = [];
	var pEvent:Array<MBtn> = [];
	var tIdle:Array<FlxText> = [];
	var tNote:Array<FlxText> = [];
	var tEvent:Array<FlxText> = [];
	var idleTypeBtn:MBtn;
	var idleCamBtn:MBtn;
	var idleGfBtn:MBtn;
	var idleAltBtn:MBtn;
	var noteTypeBtn:MBtn;
	var susInfoBtn:MBtn;
	var evNameBtn:MBtn;
	var evV1Btn:MBtn;
	var evV2Btn:MBtn;
	var evIdxBtn:MBtn;
	var idleInfo:FlxText;
	var noteInfo:FlxText;
	var evInfo:FlxText;
	var evDesc:FlxText;

	var visNotes:Array<MNoteEnt> = [];
	var visY:Array<Float> = [];
	var visTail:Array<Float> = [];

	var downKind:Int = 0;
	var downBtn:MBtn = null;
	var downX:Float = 0;
	var downY:Float = 0;
	var downBeat:Float = 0;
	var moved:Bool = false;
	var holdT:Float = 0;
	var repT:Float = 0;
	var secBandsDirty:Bool = true;

	public function new(?shouldReset:Bool = true)
	{
		this._shouldReset = shouldReset;
		super();
	}

	override function create()
	{
		if (Difficulty.list.length < 1)
			Difficulty.resetList();

		persistentUpdate = false;
		FlxG.mouse.visible = true;
		FlxG.sound.list.add(vocals);
		FlxG.sound.list.add(opponentVocals);
		vocals.autoDestroy = false;
		vocals.looped = true;
		opponentVocals.autoDestroy = false;
		opponentVocals.looped = true;

		initPsychCamera();

		W = FlxG.width;
		H = FlxG.height;
		mL = 12 + (mikolka.funkin.custom.mobile.MobileScaleMode.gameCutoutSize.x / 2.5);
		secX = mL;
		evX = secX + SEC_W;
		noteX = evX + EV_W;
		gridRight = noteX + COLS * COL_W;
		gridTop = TOP_H + HEAD_H;
		tlY = H - BOT_H - TL_H - 4;
		gridBottom = tlY - 6;
		strumY = gridTop + (gridBottom - gridTop) * 0.3;
		panelX = gridRight + 14;
		panelW = W - panelX - 12;
		beatH = ZOOMS[zoomIdx];

		var bg:FlxSprite = new FlxSprite().makeGraphic(Std.int(W), Std.int(H), 0xFF14141E);
		bg.scrollFactor.set();
		add(bg);

		buildStaticGrid();

		add(gridLayer);
		add(susLayer);
		add(selLayer);
		add(noteLayer);
		add(textLayer);

		buildGraphics();
		linePool = new SprPool(gridLayer, makeRect);
		bandPool = new SprPool(gridLayer, makeRect);
		susPool = new SprPool(susLayer, makeRect);
		evPool = new SprPool(susLayer, makeRect);
		for (i in 0...COLS)
		{
			var col:Int = i;
			notePools.push(new SprPool(noteLayer, function()
			{
				var s:FlxSprite = new FlxSprite();
				s.loadGraphic(noteGfx[col]);
				s.scrollFactor.set();
				return s;
			}));
		}
		textPool = new SprPool(textLayer, function()
		{
			var t:FlxText = makeText(16);
			t.fieldWidth = COL_W - 8;
			t.alignment = CENTER;
			return t;
		});
		evTextPool = new SprPool(textLayer, function()
		{
			var t:FlxText = makeText(15);
			t.fieldWidth = EV_W - 14;
			t.alignment = LEFT;
			return t;
		});
		secTextPool = new SprPool(textLayer, function()
		{
			var t:FlxText = makeText(20);
			t.fieldWidth = SEC_W - 4;
			t.alignment = CENTER;
			return t;
		});

		selSpr = makeRect();
		selSpr.visible = false;
		selLayer.add(selSpr);

		strumLine = makeRect();
		strumLine.color = 0xFFFFFFFF;
		strumLine.alpha = 0.9;
		strumLine.scale.set(gridRight - evX, 3);
		strumLine.updateHitbox();
		strumLine.setPosition(evX, strumY - 1);
		textLayer.add(strumLine);

		add(uiLayer);
		buildBars();
		buildPanel();

		toastBg = makeRect();
		toastBg.color = 0xFF000000;
		toastBg.alpha = 0;
		toastBg.scale.set(W * 0.6, 48);
		toastBg.updateHitbox();
		toastBg.setPosition(W * 0.2, gridBottom - 60);
		uiLayer.add(toastBg);
		toastTxt = makeText(24);
		toastTxt.fieldWidth = W * 0.6 - 20;
		toastTxt.alignment = CENTER;
		toastTxt.setPosition(W * 0.2 + 10, gridBottom - 52);
		toastTxt.alpha = 0;
		uiLayer.add(toastTxt);

		reloadLists();

		if (PlayState.SONG == null)
		{
			openNewChart();
			toast('No hay chart. Menu > Abrir chart');
		}
		onChartLoaded();

		if (!_shouldReset)
			curT = Conductor.songPosition;
		clampTime();
		syncView();
		setPanelMode();

		super.create();
	}

	function makeRect():FlxSprite
	{
		var s:FlxSprite = new FlxSprite();
		s.makeGraphic(1, 1, FlxColor.WHITE);
		s.antialiasing = false;
		s.scrollFactor.set();
		return s;
	}

	function makeText(size:Int):FlxText
	{
		var t:FlxText = new FlxText(0, 0, 0, '', size);
		t.font = Paths.font('vcr.ttf');
		t.color = FlxColor.WHITE;
		t.scrollFactor.set();
		return t;
	}

	function placeRect(s:FlxSprite, x:Float, y:Float, w:Float, h:Float, color:Int, alpha:Float):Void
	{
		s.x = x;
		s.y = y;
		s.scale.set(Math.max(0.01, w), Math.max(0.01, h));
		s.updateHitbox();
		s.color = color;
		s.alpha = alpha;
	}

	function buildGraphics():Void
	{
		var size:Int = COL_W - 8;
		var rot:Array<Float> = [0, 270, 90, 180];
		for (i in 0...COLS)
		{
			var k:Int = i % 4;
			var tmp:FlxSprite = new FlxSprite();
			tmp.makeGraphic(size, size, FlxColor.TRANSPARENT, true);
			FlxSpriteUtil.drawRoundRect(tmp, 1, 1, size - 2, size - 2, 16, 16, NOTE_COLORS[k], {thickness: 3, color: 0xFF101018});
			var cx:Float = size / 2;
			var cy:Float = size / 2;
			var base:Array<Array<Float>> = [[-0.30, 0.0], [0.18, -0.30], [0.18, 0.30]];
			var a:Float = rot[k] * Math.PI / 180;
			var pts:Array<FlxPoint> = [];
			for (p in base)
			{
				var dx:Float = p[0] * size;
				var dy:Float = p[1] * size;
				pts.push(FlxPoint.get(cx + dx * Math.cos(a) - dy * Math.sin(a), cy + dx * Math.sin(a) + dy * Math.cos(a)));
			}
			FlxSpriteUtil.drawPolygon(tmp, pts, FlxColor.WHITE);
			for (p in pts)
				p.put();
			tmp.graphic.persist = true;
			tmp.graphic.destroyOnNoUse = false;
			noteGfx.push(tmp.graphic);
		}
	}

	function buildStaticGrid():Void
	{
		var evBg:FlxSprite = makeRect();
		placeRect(evBg, evX, gridTop, EV_W, gridBottom - gridTop, 0xFF22222F, 1);
		add(evBg);

		for (i in 0...COLS)
		{
			var shade:Int = (i < 4) ? (i % 2 == 0 ? 0xFF2B2A3E : 0xFF302F46) : (i % 2 == 0 ? 0xFF263A3D : 0xFF2B4245);
			var cb:FlxSprite = makeRect();
			placeRect(cb, noteX + i * COL_W, gridTop, COL_W, gridBottom - gridTop, shade, 1);
			add(cb);
		}

		for (i in 0...COLS + 1)
		{
			var thick:Bool = (i == 0 || i == 4 || i == COLS);
			var ln:FlxSprite = makeRect();
			placeRect(ln, noteX + i * COL_W - (thick ? 2 : 1), gridTop, thick ? 4 : 2, gridBottom - gridTop, 0xFF0A0A12, thick ? 1 : 0.7);
			add(ln);
		}
	}

	function buildHeaders():Void
	{
		var h1:FlxText = makeText(18);
		h1.fieldWidth = EV_W;
		h1.alignment = CENTER;
		h1.text = 'EVENTOS';
		h1.setPosition(evX, TOP_H + 3);
		uiLayer.add(h1);

		var h2:FlxText = makeText(18);
		h2.fieldWidth = COL_W * 4;
		h2.alignment = CENTER;
		h2.text = 'OPONENTE';
		h2.color = 0xFFE8A0C8;
		h2.setPosition(noteX, TOP_H + 3);
		uiLayer.add(h2);

		var h3:FlxText = makeText(18);
		h3.fieldWidth = COL_W * 4;
		h3.alignment = CENTER;
		h3.text = 'JUGADOR';
		h3.color = 0xFF9FE8F0;
		h3.setPosition(noteX + COL_W * 4, TOP_H + 3);
		uiLayer.add(h3);

		var h0:FlxText = makeText(16);
		h0.fieldWidth = SEC_W;
		h0.alignment = CENTER;
		h0.text = 'CAMARA';
		h0.setPosition(secX, TOP_H + 4);
		uiLayer.add(h0);
	}

	function bar(x:Float, y:Float, w:Float, h:Float, color:Int):FlxSprite
	{
		var s:FlxSprite = makeRect();
		placeRect(s, x, y, w, h, color, 1);
		uiLayer.add(s);
		return s;
	}

	function btn(x:Float, y:Float, w:Float, h:Float, text:String, color:Int, size:Int, action:Void->Void, ?rep:Bool = false):MBtn
	{
		var b:MBtn = new MBtn(x, y, w, h, text, color, size, action);
		b.repeat = rep;
		b.addTo(uiLayer);
		allBtns.push(b);
		return b;
	}

	function buildBars():Void
	{
		bar(0, 0, W, TOP_H, 0xFF0B0B14);
		bar(0, gridBottom, W, H - gridBottom, 0xFF0B0B14);
		bar(0, TOP_H, W, HEAD_H, 0xFF14141E);
		bar(gridRight, gridTop, W - gridRight, gridBottom - gridTop, 0xFF191926);

		buildHeaders();
		btn(mL, 8, 150, 48, 'MENU', 0xFF4A4A6A, 26, openMenu);
		btn(W - 12 - 150, 8, 150, 48, 'GUARDAR', 0xFF2E8B57, 24, function() saveChart());
		btn(W - 12 - 150 * 2 - 8, 8, 150, 48, 'JUGAR', 0xFFB07A22, 26, function() goToPlayState(false));

		infoTxt = makeText(22);
		infoTxt.fieldWidth = W - 2 * (mL + 320);
		infoTxt.alignment = CENTER;
		infoTxt.setPosition(mL + 160, 18);
		uiLayer.add(infoTxt);

		var tlBg:FlxSprite = bar(mL, tlY, W - mL * 2, TL_H, 0xFF2A2A3C);
		tlFill = makeRect();
		placeRect(tlFill, mL, tlY, 1, TL_H, 0xFF2E8B57, 1);
		uiLayer.add(tlFill);
		tlMark = makeRect();
		placeRect(tlMark, mL, tlY - 3, 4, TL_H + 6, 0xFFFFFFFF, 1);
		uiLayer.add(tlMark);

		var by:Float = H - BOT_H + 10;
		var bh:Float = BOT_H - 20;
		var weights:Array<Float> = [1, 1.5, 1, 1, 1, 1.1, 1.2, 1, 1];
		var total:Float = 0;
		for (w in weights)
			total += w;
		var gap:Float = 6;
		var unit:Float = (W - mL * 2 - gap * (weights.length - 1)) / total;
		var x:Float = mL;
		var idx:Int = 0;
		function nextX(wt:Float):Array<Float>
		{
			var bx:Float = x;
			var bw:Float = unit * wt;
			x += bw + gap;
			idx++;
			return [bx, bw];
		}

		var p:Array<Float> = nextX(weights[0]);
		btn(p[0], by, p[1], bh, '|<\nSec', 0xFF3A4A7A, 22, function() jumpSection(-1));
		p = nextX(weights[1]);
		playBtn = btn(p[0], by, p[1], bh, 'PLAY', 0xFF2E8B57, 30, function() setPlaying(!playing));
		p = nextX(weights[2]);
		btn(p[0], by, p[1], bh, '>|\nSec', 0xFF3A4A7A, 22, function() jumpSection(1));
		p = nextX(weights[3]);
		btn(p[0], by, p[1], bh, 'Zoom\n-', 0xFF3A4A7A, 22, function() changeZoom(-1), true);
		p = nextX(weights[4]);
		btn(p[0], by, p[1], bh, 'Zoom\n+', 0xFF3A4A7A, 22, function() changeZoom(1), true);
		p = nextX(weights[5]);
		snapBtn = btn(p[0], by, p[1], bh, 'Snap\n1/16', 0xFF6A4A9A, 22, function() changeSnap());
		p = nextX(weights[6]);
		modeBtn = btn(p[0], by, p[1], bh, 'PONER', 0xFF2E8B57, 24, function() toggleErase());
		p = nextX(weights[7]);
		btn(p[0], by, p[1], bh, 'Deshacer', 0xFF5A5A6A, 20, function() undo());
		p = nextX(weights[8]);
		btn(p[0], by, p[1], bh, 'Rehacer', 0xFF5A5A6A, 20, function() redo());
	}

	function pbtn(group:Array<MBtn>, row:Int, fx:Float, fw:Float, text:String, color:Int, size:Int, action:Void->Void, ?rep:Bool = false):MBtn
	{
		var gap:Float = 6;
		var x:Float = panelX + fx * panelW + gap / 2;
		var w:Float = fw * panelW - gap;
		var y:Float = TOP_H + 12 + row * (ROW_H + ROW_GAP);
		var b:MBtn = new MBtn(x, y, w, ROW_H, text, color, size, action);
		b.repeat = rep;
		b.addTo(uiLayer);
		group.push(b);
		allBtns.push(b);
		return b;
	}

	function ptext(group:Array<FlxText>, row:Int, rows:Float, size:Int):FlxText
	{
		var t:FlxText = makeText(size);
		t.fieldWidth = panelW - 8;
		t.setPosition(panelX + 4, TOP_H + 12 + row * (ROW_H + ROW_GAP));
		t.color = 0xFFE0E0F0;
		uiLayer.add(t);
		group.push(t);
		return t;
	}

	function buildPanel():Void
	{
		idleInfo = ptext(tIdle, 0, 1, 18);
		idleInfo.text = 'Toca la rejilla para poner una nota.\nToca una nota para editarla.';

		pbtn(pIdle, 1, 0, 0.17, '<', 0xFF3A4A7A, 28, function() cycleNewType(-1));
		idleTypeBtn = pbtn(pIdle, 1, 0.17, 0.66, 'Tipo: normal', 0xFF4A4A6A, 22, function() pickNoteType(function(t) {
			newType = t;
			refreshPanel();
		}));
		pbtn(pIdle, 1, 0.83, 0.17, '>', 0xFF3A4A7A, 28, function() cycleNewType(1));

		idleCamBtn = pbtn(pIdle, 2, 0, 0.5, 'Camara: DAD', 0xFF8E3B46, 22, function() cycleCam(curSec()));
		idleGfBtn = pbtn(pIdle, 2, 0.5, 0.5, 'GF: NO', 0xFF444458, 22, function() toggleGf(curSec()));
		pbtn(pIdle, 3, 0, 0.5, 'Copiar\nanterior', 0xFF3A4A7A, 20, function() copyPrevSection());
		pbtn(pIdle, 3, 0.5, 0.5, 'Vaciar\nseccion', 0xFF8A3A3A, 20, function() clearSection());
		pbtn(pIdle, 4, 0, 0.5, 'Espejo\nlados', 0xFF3A4A7A, 20, function() mirrorSection());
		idleAltBtn = pbtn(pIdle, 4, 0.5, 0.5, 'Alt anim: NO', 0xFF444458, 20, function() toggleAlt(curSec()));

		noteInfo = ptext(tNote, 0, 1, 18);
		pbtn(pNote, 1, 0, 0.17, '<', 0xFF3A4A7A, 28, function() cycleSelType(-1));
		noteTypeBtn = pbtn(pNote, 1, 0.17, 0.66, 'Tipo: normal', 0xFF4A4A6A, 22, function() pickNoteType(function(t) setSelType(t)));
		pbtn(pNote, 1, 0.83, 0.17, '>', 0xFF3A4A7A, 28, function() cycleSelType(1));

		pbtn(pNote, 2, 0, 0.2, '-4', 0xFF8A5A2A, 24, function() changeSus(-4), true);
		pbtn(pNote, 2, 0.2, 0.2, '-1', 0xFF8A5A2A, 24, function() changeSus(-1), true);
		susInfoBtn = pbtn(pNote, 2, 0.4, 0.2, '0', 0xFF2A2A3A, 22, null);
		pbtn(pNote, 2, 0.6, 0.2, '+1', 0xFF2E8B57, 24, function() changeSus(1), true);
		pbtn(pNote, 2, 0.8, 0.2, '+4', 0xFF2E8B57, 24, function() changeSus(4), true);

		pbtn(pNote, 3, 0, 0.25, 'Arriba', 0xFF3A4A7A, 20, function() moveSel(-1, 0), true);
		pbtn(pNote, 3, 0.25, 0.25, 'Abajo', 0xFF3A4A7A, 20, function() moveSel(1, 0), true);
		pbtn(pNote, 3, 0.5, 0.25, 'Izq', 0xFF3A4A7A, 20, function() moveSel(0, -1));
		pbtn(pNote, 3, 0.75, 0.25, 'Der', 0xFF3A4A7A, 20, function() moveSel(0, 1));
		pbtn(pNote, 4, 0, 0.5, 'Borrar', 0xFFB03A3A, 24, function() deleteSelected());
		pbtn(pNote, 4, 0.5, 0.5, 'Cerrar', 0xFF4A4A6A, 24, function() deselect());

		evInfo = ptext(tEvent, 0, 1, 18);
		evNameBtn = pbtn(pEvent, 1, 0, 1, 'Evento', 0xFF9A7A22, 24, function() pickEventName());
		evV1Btn = pbtn(pEvent, 2, 0, 1, 'V1:', 0xFF4A4A6A, 20, function() editEventValue(1));
		evV2Btn = pbtn(pEvent, 3, 0, 1, 'V2:', 0xFF4A4A6A, 20, function() editEventValue(2));
		pbtn(pEvent, 4, 0, 0.2, '<', 0xFF3A4A7A, 26, function() changeEvIdx(-1));
		evIdxBtn = pbtn(pEvent, 4, 0.2, 0.2, '1/1', 0xFF2A2A3A, 22, null);
		pbtn(pEvent, 4, 0.4, 0.2, '>', 0xFF3A4A7A, 26, function() changeEvIdx(1));
		pbtn(pEvent, 4, 0.6, 0.4, '+ Otro', 0xFF2E8B57, 22, function() addEventToSelected());
		pbtn(pEvent, 5, 0, 0.25, 'Arriba', 0xFF3A4A7A, 20, function() moveSel(-1, 0), true);
		pbtn(pEvent, 5, 0.25, 0.25, 'Abajo', 0xFF3A4A7A, 20, function() moveSel(1, 0), true);
		pbtn(pEvent, 5, 0.5, 0.5, 'Borrar este', 0xFFB03A3A, 22, function() deleteSelected());
		pbtn(pEvent, 6, 0, 1, 'Cerrar', 0xFF4A4A6A, 24, function() deselect());
		evDesc = ptext(tEvent, 7, 1, 14);
		evDesc.y += 6;
		evDesc.fieldWidth = panelW - 8;
		evDesc.color = 0xFFB8B8D0;
	}

	var panelMode:Int = 0;
	var lastPanelSec:Int = -1;

	function setPanelMode():Void
	{
		panelMode = selEv != null ? 2 : (selNote != null ? 1 : 0);
		for (b in pIdle)
			b.shown = panelMode == 0;
		for (t in tIdle)
			t.visible = panelMode == 0;
		for (b in pNote)
			b.shown = panelMode == 1;
		for (t in tNote)
			t.visible = panelMode == 1;
		for (b in pEvent)
			b.shown = panelMode == 2;
		for (t in tEvent)
			t.visible = panelMode == 2;
		refreshPanel();
	}

	function typeLabel(t:String):String
		return (t == null || t == '') ? 'normal' : t;

	function camName(s:SwagSection):String
	{
		if (s.gfSection == true)
			return s.mustHitSection ? 'GF R' : 'GF L';
		return s.mustHitSection ? 'BF' : 'DAD';
	}

	function camColor(s:SwagSection):Int
	{
		if (s.gfSection == true)
			return 0xFF3E8E5A;
		return s.mustHitSection ? 0xFF2E5C9E : 0xFF8E3B46;
	}

	function refreshPanel():Void
	{
		idleTypeBtn.setText('Tipo nuevo: ' + typeLabel(newType));
		var s:SwagSection = PlayState.SONG.notes[curSec()];
		idleCamBtn.setText('Camara: ' + camName(s));
		idleCamBtn.setColor(camColor(s));
		idleGfBtn.setText('GF: ' + (s.gfSection == true ? 'SI' : 'NO'));
		idleGfBtn.setColor(s.gfSection == true ? 0xFF3E8E5A : 0xFF444458);
		idleAltBtn.setText('Alt anim: ' + (s.altAnim == true ? 'SI' : 'NO'));
		idleAltBtn.setColor(s.altAnim == true ? 0xFFE0A020 : 0xFF444458);

		if (selNote != null)
		{
			var side:String = selNote.c < 4 ? 'oponente' : 'jugador';
			var dirs:Array<String> = ['izq', 'abajo', 'arriba', 'der'];
			noteInfo.text = 'NOTA  ' + side + ' ' + dirs[selNote.c % 4] + '\n' + fmtTime(selNote.t) + '  sec ' + secAtTime(selNote.t);
			noteTypeBtn.setText('Tipo: ' + typeLabel(selNote.ty));
			susInfoBtn.setText(Std.string(Math.round(susSteps(selNote) * 10) / 10));
		}

		if (selEv != null)
		{
			evIdx = Std.int(FlxMath.bound(evIdx, 0, selEv.list.length - 1));
			var ev:Array<String> = selEv.list[evIdx];
			evInfo.text = 'EVENTO  ' + fmtTime(selEv.t) + '  sec ' + secAtTime(selEv.t);
			evNameBtn.setText(ev[0] == '' ? '(elige evento)' : ev[0]);
			evV1Btn.setText('V1: ' + (ev[1] == '' ? '(vacio)' : ev[1]));
			evV2Btn.setText('V2: ' + (ev[2] == '' ? '(vacio)' : ev[2]));
			evIdxBtn.setText((evIdx + 1) + '/' + selEv.list.length);
			evDesc.text = eventDesc(ev[0]);
		}

		modeBtn.setText(eraseMode ? 'BORRAR' : 'PONER');
		modeBtn.setColor(eraseMode ? 0xFFB03A3A : 0xFF2E8B57);
		snapBtn.setText('Snap\n1/' + snapList[snapIdx]);
	}

	function eventDesc(name:String):String
	{
		for (e in eventsList)
			if (e[0] == name)
				return e[1] == null ? '' : e[1];
		return '';
	}

	function fmtTime(ms:Float):String
	{
		var s:Float = Math.max(0, ms) / 1000;
		var m:Int = Std.int(s / 60);
		var r:Float = s - m * 60;
		var rs:String = Std.string(Math.round(r * 100) / 100);
		if (r < 10)
			rs = '0' + rs;
		return m + ':' + rs;
	}

	function toast(msg:String):Void
	{
		toastTxt.text = msg;
		toastT = 3;
	}

	function reloadLists():Void
	{
		eventsList = [];
		var eventFiles:Array<String> = loadFileList('custom_events/', null, ['.txt']);
		for (file in eventFiles)
		{
			var desc:String = Paths.getTextFromFile('custom_events/$file.txt');
			eventsList.push([file, desc]);
		}
		for (id => event in ChartingState.defaultEvents)
			if (!eventsList.contains(event))
				eventsList.insert(id, event);

		var exts:Array<String> = ['.txt'];
		#if LUA_ALLOWED
		exts.push('.lua');
		#end
		#if HSCRIPT_ALLOWED
		exts.push('.hx');
		#end
		noteTypes = loadFileList('custom_notetypes/', null, exts);
		for (id => noteType in Note.defaultNoteTypes)
			if (!noteTypes.contains(noteType))
				noteTypes.insert(id, noteType);

		if (Song.chartPath != null && Song.chartPath.length > 0)
		{
			var parentFolder:String = Song.chartPath.replace('\\', '/');
			parentFolder = parentFolder.substr(0, parentFolder.lastIndexOf('/') + 1);
			var notetypeFile:Array<String> = CoolUtil.coolTextFile(parentFolder + 'notetypes.txt');
			for (ntTyp in notetypeFile)
			{
				var name:String = ntTyp.trim();
				if (name.length > 0 && !noteTypes.contains(name))
					noteTypes.push(name);
			}
		}
	}

	function loadFileList(mainFolder:String, ?optionalList:String = null, ?fileTypes:Array<String> = null):Array<String>
	{
		if (fileTypes == null)
			fileTypes = ['.json'];

		var fileList:Array<String> = [];
		if (optionalList != null)
		{
			for (file in Mods.mergeAllTextsNamed(optionalList))
			{
				file = file.trim();
				if (file.length > 0 && !fileList.contains(file))
					fileList.push(file);
			}
		}

		#if MODS_ALLOWED
		for (directory in Mods.directoriesWithFile(Paths.getSharedPath(), mainFolder))
		{
			for (file in NativeFileSystem.readDirectory(directory))
			{
				var path = Path.join([directory, file.trim()]);
				if (!NativeFileSystem.isDirectory(path) && !file.startsWith('readme.'))
				{
					for (fileType in fileTypes)
					{
						var fileToCheck:String = file.substr(0, file.length - fileType.length);
						if (fileToCheck.length > 0 && path.endsWith(fileType) && !fileList.contains(fileToCheck))
						{
							fileList.push(fileToCheck);
							break;
						}
					}
				}
			}
		}
		#end
		return fileList;
	}

	function openNewChart():Void
	{
		var song:SwagSong = {
			song: 'Test',
			notes: [],
			events: [],
			bpm: 150,
			needsVoices: true,
			speed: 1,
			offset: 0,
			player1: 'bf',
			player2: 'dad',
			gfVersion: 'gf',
			stage: 'stage',
			format: 'psych_v1'
		};
		Song.chartPath = null;
		PlayState.SONG = song;
		StageData.loadDirectory(PlayState.SONG);
	}

	function onChartLoaded():Void
	{
		var song:SwagSong = PlayState.SONG;
		if (song.notes == null)
			song.notes = [];
		if (song.events == null)
			song.events = [];
		fromCodename = song.format == 'psych_v1_cne';
		cneName = '';
		if (fromCodename && Song.chartPath != null && Song.chartPath.length > 0)
		{
			cneName = Path.withoutExtension(Path.withoutDirectory(Song.chartPath.replace('\\', '/')));
			Song.chartPath = null;
		}
		Conductor.offset = Reflect.hasField(song, 'offset') ? song.offset : 0;
		Conductor.bpm = song.bpm;

		loadMusic();
		if (song.notes.length < 1)
			song.notes.push(newSection(true, 4, false));
		for (s in song.notes)
		{
			var b:Null<Float> = cast s.sectionBeats;
			if (b == null || Math.isNaN(b) || b <= 0)
				s.sectionBeats = 4;
		}
		rebuildTiming();
		ensureSections();
		buildFromSong();
		undoStack = [];
		redoStack = [];
		selNote = null;
		selEv = null;
		dirty = false;
		curT = 0;
		reloadLists();
	}

	function newSection(mustHit:Bool, beats:Float, gf:Bool):SwagSection
	{
		return {
			sectionNotes: [],
			sectionBeats: beats,
			mustHitSection: mustHit,
			bpm: PlayState.SONG.bpm,
			changeBPM: false,
			altAnim: false,
			gfSection: gf
		};
	}

	function loadMusic():Void
	{
		setPlaying(false);
		hasAudio = false;
		try
		{
			var snd:Sound = Paths.inst(PlayState.SONG.song);
			if (snd != null)
			{
				FlxG.sound.playMusic(snd, 0);
				FlxG.sound.music.pause();
				FlxG.sound.music.onComplete = function() {};
				hasAudio = true;
			}
		}
		catch (e:Dynamic)
		{
			hasAudio = false;
		}

		if (!hasAudio && FlxG.sound.music != null)
			FlxG.sound.music.pause();

		@:privateAccess vocals.cleanup(true);
		@:privateAccess opponentVocals.cleanup(true);
		if (hasAudio && PlayState.SONG.needsVoices)
		{
			try
			{
				var playerVocals:Sound = Paths.voices(PlayState.SONG.song, 'Player');
				vocals.loadEmbedded(playerVocals != null ? playerVocals : Paths.voices(PlayState.SONG.song));
				vocals.volume = 1;
				vocals.play();
				vocals.pause();

				var oppVocals:Sound = Paths.voices(PlayState.SONG.song, 'Opponent');
				if (oppVocals != null && oppVocals.length > 0)
				{
					opponentVocals.loadEmbedded(oppVocals);
					opponentVocals.volume = 1;
					opponentVocals.play();
					opponentVocals.pause();
				}
			}
			catch (e:Dynamic) {}
		}

		songLen = hasAudio ? FlxG.sound.music.length : 120000;
		if (hasAudio)
			FlxG.sound.music.volume = 0.8;
		applyRate();
	}

	function applyRate():Void
	{
		#if FLX_PITCH
		if (hasAudio)
			FlxG.sound.music.pitch = playRate;
		vocals.pitch = playRate;
		opponentVocals.pitch = playRate;
		#end
	}

	function rebuildTiming():Void
	{
		var song:SwagSong = PlayState.SONG;
		secStart = [];
		secBeat = [];
		secBpmA = [];
		secBeatsA = [];
		var bpm:Float = song.bpm;
		var time:Float = 0;
		var beat:Float = 0;
		for (s in song.notes)
		{
			if (s.changeBPM == true && s.bpm > 0)
				bpm = s.bpm;
			secStart.push(time);
			secBeat.push(beat);
			secBpmA.push(bpm);
			secBeatsA.push(s.sectionBeats);
			time += s.sectionBeats * 60000 / bpm;
			beat += s.sectionBeats;
		}
		secStart.push(time);
		secBeat.push(beat);
		Conductor.mapBPMChanges(song);
		secBandsDirty = true;
	}

	function ensureSections():Void
	{
		var song:SwagSong = PlayState.SONG;
		var guard:Int = 0;
		while (secStart[secStart.length - 1] < songLen && guard < 4000)
		{
			var last:SwagSection = song.notes[song.notes.length - 1];
			song.notes.push(newSection(last.mustHitSection, last.sectionBeats, false));
			rebuildTiming();
			guard++;
		}
	}

	function buildFromSong():Void
	{
		ents = [];
		evs = [];
		maxLen = 0;
		var song:SwagSong = PlayState.SONG;
		for (s in song.notes)
		{
			for (n in s.sectionNotes)
			{
				var data:Int = Std.int(n[1]) % 8;
				if (data < 0)
					data += 8;
				var t:Float = n[0];
				var l:Float = (n[2] == null) ? 0 : n[2];
				if (Math.isNaN(l) || l < 0)
					l = 0;
				var ty:String = Std.isOfType(n[3], String) ? n[3] : '';
				ents.push({t: t, c: (data < 4 ? 4 : 0) + (data % 4), l: l, ty: ty});
				if (l > maxLen)
					maxLen = l;
			}
		}
		sortEnts();

		for (ev in song.events)
		{
			var list:Array<Array<String>> = [];
			var raw:Array<Dynamic> = ev[1];
			if (raw != null)
			{
				for (sub in raw)
				{
					var arr:Array<Dynamic> = sub;
					list.push([
						arr[0] == null ? '' : Std.string(arr[0]),
						arr[1] == null ? '' : Std.string(arr[1]),
						arr[2] == null ? '' : Std.string(arr[2])
					]);
				}
			}
			if (list.length < 1)
				continue;
			var et:Float = ev[0];
			evs.push({t: et, list: list});
		}
		sortEvs();
	}

	function sortEnts():Void
	{
		ents.sort(function(a:MNoteEnt, b:MNoteEnt) return a.t < b.t ? -1 : (a.t > b.t ? 1 : a.c - b.c));
	}

	function sortEvs():Void
	{
		evs.sort(function(a:MEventEnt, b:MEventEnt) return a.t < b.t ? -1 : (a.t > b.t ? 1 : 0));
	}

	function updateChartData():Void
	{
		var song:SwagSong = PlayState.SONG;
		for (s in song.notes)
			s.sectionNotes = [];

		sortEnts();
		for (e in ents)
		{
			var si:Int = secAtTime(e.t);
			var s:SwagSection = song.notes[si];
			var data:Int = (e.c >= 4) ? (e.c % 4) : (4 + e.c % 4);
			var arr:Array<Dynamic> = [e.t, data, e.l];
			if (e.ty != null && e.ty != '')
				arr.push(e.ty);
			s.sectionNotes.push(arr);
		}

		sortEvs();
		song.events = [];
		for (ev in evs)
		{
			var list:Array<Dynamic> = [];
			for (sub in ev.list)
				list.push([sub[0], sub[1], sub[2]]);
			song.events.push([ev.t, list]);
		}
	}

	function secAtTime(t:Float):Int
	{
		var lo:Int = 0;
		var hi:Int = secStart.length - 2;
		if (hi < 0)
			return 0;
		while (lo < hi)
		{
			var mid:Int = (lo + hi + 1) >> 1;
			if (secStart[mid] <= t)
				lo = mid;
			else
				hi = mid - 1;
		}
		return lo;
	}

	function secAtBeat(b:Float):Int
	{
		var lo:Int = 0;
		var hi:Int = secBeat.length - 2;
		if (hi < 0)
			return 0;
		while (lo < hi)
		{
			var mid:Int = (lo + hi + 1) >> 1;
			if (secBeat[mid] <= b)
				lo = mid;
			else
				hi = mid - 1;
		}
		return lo;
	}

	function beatAt(t:Float):Float
	{
		var i:Int = secAtTime(t);
		return secBeat[i] + (t - secStart[i]) / (60000 / secBpmA[i]);
	}

	function timeAtBeat(b:Float):Float
	{
		var i:Int = secAtBeat(b);
		return secStart[i] + (b - secBeat[i]) * (60000 / secBpmA[i]);
	}

	inline function curSec():Int
		return secAtTime(curT);

	inline function snapDiv():Float
		return snapList[snapIdx] / 4;

	inline function yOfBeat(b:Float):Float
		return strumY + (b - viewBeat) * beatH;

	function syncView():Void
	{
		viewBeat = beatAt(curT);
	}

	function clampTime():Void
	{
		curT = FlxMath.bound(curT, 0, Math.max(0, songLen - 1));
	}

	function setTime(t:Float):Void
	{
		curT = t;
		clampTime();
		if (playing && hasAudio)
		{
			FlxG.sound.music.time = Math.max(0, curT - Conductor.offset);
			lastMusicTime = -1;
		}
		syncView();
	}

	function setPlaying(p:Bool):Void
	{
		if (p == playing)
			return;
		playing = p;
		lastMusicTime = -1;
		if (hasAudio)
		{
			var at:Float = Math.max(0, curT - Conductor.offset);
			if (p)
			{
				FlxG.sound.music.time = at;
				FlxG.sound.music.play();
				if (vocals.length > 0 && at < vocals.length)
					vocals.play(true, at);
				if (opponentVocals.length > 0 && at < opponentVocals.length)
					opponentVocals.play(true, at);
				applyRate();
			}
			else
			{
				FlxG.sound.music.pause();
				vocals.pause();
				opponentVocals.pause();
			}
		}
		if (playBtn != null)
		{
			playBtn.setText(p ? 'PAUSA' : 'PLAY');
			playBtn.setColor(p ? 0xFFB07A22 : 0xFF2E8B57);
		}
	}

	function jumpSection(dir:Int):Void
	{
		var si:Int = curSec();
		var target:Int = si;
		if (dir < 0)
			target = (curT - secStart[si] > 300) ? si : si - 1;
		else
			target = si + 1;
		target = Std.int(FlxMath.bound(target, 0, PlayState.SONG.notes.length - 1));
		setTime(secStart[target]);
	}

	function changeZoom(dir:Int):Void
	{
		zoomIdx = Std.int(FlxMath.bound(zoomIdx + dir, 0, ZOOMS.length - 1));
		beatH = ZOOMS[zoomIdx];
	}

	function changeSnap():Void
	{
		snapIdx = (snapIdx + 1) % snapList.length;
		refreshPanel();
	}

	function toggleErase():Void
	{
		eraseMode = !eraseMode;
		refreshPanel();
	}

	function snapshot():MSnapshot
	{
		return {
			n: [for (e in ents) {t: e.t, c: e.c, l: e.l, ty: e.ty}],
			e: [for (e in evs) {t: e.t, list: [for (l in e.list) l.copy()]}],
			s: [
				for (s in PlayState.SONG.notes)
					{
						mh: s.mustHitSection,
						gf: s.gfSection == true,
						alt: s.altAnim == true,
						ch: s.changeBPM == true,
						bpm: s.bpm == null ? 0 : s.bpm,
						beats: s.sectionBeats
					}
			],
			bpm: PlayState.SONG.bpm
		};
	}

	function restore(snap:MSnapshot):Void
	{
		ents = [for (e in snap.n) {t: e.t, c: e.c, l: e.l, ty: e.ty}];
		evs = [for (e in snap.e) {t: e.t, list: [for (l in e.list) l.copy()]}];
		for (i in 0...snap.s.length)
		{
			if (i >= PlayState.SONG.notes.length)
				break;
			var s:SwagSection = PlayState.SONG.notes[i];
			var p:MSecProps = snap.s[i];
			s.mustHitSection = p.mh;
			s.gfSection = p.gf;
			s.altAnim = p.alt;
			s.changeBPM = p.ch;
			s.bpm = p.bpm;
			s.sectionBeats = p.beats;
		}
		PlayState.SONG.bpm = snap.bpm;
		maxLen = 0;
		for (e in ents)
			if (e.l > maxLen)
				maxLen = e.l;
		rebuildTiming();
		selNote = null;
		selEv = null;
		dirty = true;
		syncView();
		setPanelMode();
	}

	function pushUndo(kind:String, ?coalesce:Bool = false):Void
	{
		var now:Float = Timer.stamp();
		var skip:Bool = coalesce && kind == lastUndoKind && (now - lastUndoTime) < 1.2;
		lastUndoTime = now;
		lastUndoKind = kind;
		dirty = true;
		if (skip)
			return;
		undoStack.push(snapshot());
		if (undoStack.length > 40)
			undoStack.shift();
		redoStack = [];
	}

	function undo():Void
	{
		if (undoStack.length < 1)
		{
			toast('Nada que deshacer');
			return;
		}
		redoStack.push(snapshot());
		restore(undoStack.pop());
		lastUndoKind = '';
	}

	function redo():Void
	{
		if (redoStack.length < 1)
		{
			toast('Nada que rehacer');
			return;
		}
		undoStack.push(snapshot());
		restore(redoStack.pop());
		lastUndoKind = '';
	}

	function lowerBound(t:Float):Int
	{
		var lo:Int = 0;
		var hi:Int = ents.length;
		while (lo < hi)
		{
			var mid:Int = (lo + hi) >> 1;
			if (ents[mid].t < t)
				lo = mid + 1;
			else
				hi = mid;
		}
		return lo;
	}

	function susSteps(n:MNoteEnt):Float
		return (beatAt(n.t + n.l) - beatAt(n.t)) * 4;

	function snapTimeAt(py:Float):Float
	{
		var b:Float = viewBeat + (py - strumY) / beatH;
		var d:Float = snapDiv();
		var sb:Float = Math.round(b * d) / d;
		if (sb < 0)
			sb = 0;
		return timeAtBeat(sb);
	}

	function selectNote(n:MNoteEnt):Void
	{
		selNote = n;
		selEv = null;
		setPanelMode();
	}

	function selectEv(e:MEventEnt):Void
	{
		selEv = e;
		selNote = null;
		evIdx = 0;
		setPanelMode();
	}

	function deselect():Void
	{
		selNote = null;
		selEv = null;
		setPanelMode();
	}

	function addNoteAt(col:Int, t:Float):Void
	{
		for (e in ents)
			if (e.c == col && Math.abs(e.t - t) < 1)
			{
				selectNote(e);
				return;
			}
		pushUndo('add');
		var n:MNoteEnt = {t: t, c: col, l: 0, ty: newType};
		ents.push(n);
		sortEnts();
		selectNote(n);
	}

	function tapNotes(px:Float, py:Float):Void
	{
		var col:Int = Std.int((px - noteX) / COL_W);
		if (col < 0 || col >= COLS)
			return;

		var hit:MNoteEnt = null;
		for (i in 0...visNotes.length)
		{
			var n:MNoteEnt = visNotes[i];
			if (n.c != col)
				continue;
			if (Math.abs(py - visY[i]) <= 34)
			{
				hit = n;
				break;
			}
		}
		if (hit == null)
		{
			for (i in 0...visNotes.length)
			{
				var n:MNoteEnt = visNotes[i];
				if (n.c == col && n.l > 0 && py > visY[i] && py <= visY[i] + visTail[i] + 8)
				{
					hit = n;
					break;
				}
			}
		}

		if (hit != null)
		{
			if (eraseMode)
			{
				pushUndo('del');
				ents.remove(hit);
				if (selNote == hit)
					deselect();
			}
			else
				selectNote(hit);
			return;
		}

		if (!eraseMode)
			addNoteAt(col, snapTimeAt(py));
	}

	function tapEvents(py:Float):Void
	{
		var hit:MEventEnt = null;
		for (e in evs)
		{
			var y:Float = yOfBeat(beatAt(e.t));
			if (Math.abs(py - y) <= 30)
			{
				hit = e;
				break;
			}
		}

		if (hit != null)
		{
			if (eraseMode)
			{
				pushUndo('delev');
				evs.remove(hit);
				if (selEv == hit)
					deselect();
			}
			else
				selectEv(hit);
			return;
		}

		if (eraseMode)
			return;

		var t:Float = snapTimeAt(py);
		if (lastEventName == '')
		{
			pickEventNameThen(function(name:String)
			{
				addEventAt(t, name);
			});
		}
		else
			addEventAt(t, lastEventName);
	}

	function addEventAt(t:Float, name:String):Void
	{
		lastEventName = name;
		for (e in evs)
			if (Math.abs(e.t - t) < 1)
			{
				pushUndo('evadd');
				e.list.push([name, '', '']);
				selectEv(e);
				evIdx = e.list.length - 1;
				refreshPanel();
				return;
			}
		pushUndo('evadd');
		var ev:MEventEnt = {t: t, list: [[name, '', '']]};
		evs.push(ev);
		sortEvs();
		selectEv(ev);
	}

	function tapSection(py:Float):Void
	{
		var t:Float = timeAtBeat(viewBeat + (py - strumY) / beatH);
		if (t < 0)
			return;
		cycleCam(secAtTime(t));
	}

	function cycleCam(si:Int):Void
	{
		pushUndo('cam');
		var s:SwagSection = PlayState.SONG.notes[si];
		s.mustHitSection = !s.mustHitSection;
		refreshPanel();
	}

	function toggleGf(si:Int):Void
	{
		pushUndo('gf');
		var s:SwagSection = PlayState.SONG.notes[si];
		s.gfSection = !(s.gfSection == true);
		refreshPanel();
	}

	function toggleAlt(si:Int):Void
	{
		pushUndo('alt');
		var s:SwagSection = PlayState.SONG.notes[si];
		s.altAnim = !(s.altAnim == true);
		refreshPanel();
	}

	function copyPrevSection():Void
	{
		var si:Int = curSec();
		if (si < 1)
		{
			toast('No hay seccion anterior');
			return;
		}
		pushUndo('copy');
		var t0:Float = secStart[si - 1];
		var t1:Float = secStart[si];
		var shift:Float = secBeat[si] - secBeat[si - 1];
		var end:Float = secStart[si + 1];
		var added:Array<MNoteEnt> = [];
		for (e in ents)
		{
			if (e.t >= t0 && e.t < t1)
			{
				var nb:Float = beatAt(e.t) + shift;
				var nt:Float = timeAtBeat(nb);
				if (nt >= end)
					continue;
				var dup:Bool = false;
				for (o in ents)
					if (o.c == e.c && Math.abs(o.t - nt) < 1)
					{
						dup = true;
						break;
					}
				if (!dup)
					added.push({t: nt, c: e.c, l: e.l, ty: e.ty});
			}
		}
		for (a in added)
			ents.push(a);
		var addedEv:Array<MEventEnt> = [];
		for (e in evs)
			if (e.t >= t0 && e.t < t1)
			{
				var nt:Float = timeAtBeat(beatAt(e.t) + shift);
				if (nt < end)
					addedEv.push({t: nt, list: [for (l in e.list) l.copy()]});
			}
		for (a in addedEv)
			evs.push(a);
		sortEnts();
		sortEvs();
		toast('Copiadas ' + added.length + ' notas');
	}

	function clearSection():Void
	{
		var si:Int = curSec();
		pushUndo('clear');
		var t0:Float = secStart[si];
		var t1:Float = secStart[si + 1];
		ents = ents.filter(function(e) return !(e.t >= t0 && e.t < t1));
		evs = evs.filter(function(e) return !(e.t >= t0 && e.t < t1));
		deselect();
		toast('Seccion vaciada');
	}

	function mirrorSection():Void
	{
		var si:Int = curSec();
		pushUndo('mirror');
		var t0:Float = secStart[si];
		var t1:Float = secStart[si + 1];
		for (e in ents)
			if (e.t >= t0 && e.t < t1)
				e.c = (e.c + 4) % 8;
		sortEnts();
		toast('Lados intercambiados');
	}

	function deleteSelected():Void
	{
		if (selNote != null)
		{
			pushUndo('del');
			ents.remove(selNote);
			deselect();
		}
		else if (selEv != null)
		{
			pushUndo('delev');
			if (selEv.list.length > 1)
			{
				selEv.list.splice(evIdx, 1);
				evIdx = Std.int(FlxMath.bound(evIdx, 0, selEv.list.length - 1));
				refreshPanel();
			}
			else
			{
				evs.remove(selEv);
				deselect();
			}
		}
	}

	function moveSel(dBeats:Int, dCol:Int):Void
	{
		if (selNote != null)
		{
			pushUndo('move', true);
			var n:MNoteEnt = selNote;
			if (dBeats != 0)
			{
				var d:Float = snapDiv();
				var b:Float = beatAt(n.t);
				var endB:Float = beatAt(n.t + n.l);
				var nb:Float = Math.max(0, Math.round(b * d) / d + dBeats / d);
				var nt:Float = timeAtBeat(nb);
				var len:Float = timeAtBeat(nb + (endB - b)) - nt;
				n.t = nt;
				n.l = len;
			}
			if (dCol != 0)
				n.c = Std.int(FlxMath.bound(n.c + dCol, 0, COLS - 1));
			sortEnts();
			refreshPanel();
		}
		else if (selEv != null)
		{
			pushUndo('move', true);
			var d:Float = snapDiv();
			var b:Float = beatAt(selEv.t);
			var nb:Float = Math.max(0, Math.round(b * d) / d + dBeats / d);
			selEv.t = timeAtBeat(nb);
			sortEvs();
			refreshPanel();
		}
	}

	function changeSus(steps:Int):Void
	{
		if (selNote == null)
			return;
		pushUndo('sus', true);
		var n:MNoteEnt = selNote;
		var endB:Float = beatAt(n.t + n.l) + steps * 0.25;
		var nl:Float = timeAtBeat(endB) - n.t;
		var minB:Float = 0.125 * 0.5;
		if ((endB - beatAt(n.t)) < minB)
			nl = 0;
		n.l = Math.max(0, nl);
		if (n.l > maxLen)
			maxLen = n.l;
		refreshPanel();
	}

	function cycleNewType(dir:Int):Void
	{
		var i:Int = noteTypes.indexOf(newType);
		if (i < 0)
			i = 0;
		i = (i + dir + noteTypes.length) % noteTypes.length;
		newType = noteTypes[i];
		refreshPanel();
	}

	function cycleSelType(dir:Int):Void
	{
		if (selNote == null)
			return;
		var i:Int = noteTypes.indexOf(selNote.ty);
		if (i < 0)
			i = 0;
		i = (i + dir + noteTypes.length) % noteTypes.length;
		setSelType(noteTypes[i]);
	}

	function setSelType(t:String):Void
	{
		if (selNote == null)
			return;
		pushUndo('type');
		selNote.ty = t;
		refreshPanel();
	}

	function pickNoteType(cb:String->Void):Void
	{
		setPlaying(false);
		var names:Array<String> = [for (t in noteTypes) (t == '' ? '(normal)' : t)];
		openSubState(new ChartPicker('Tipo de nota', names, function(i:Int) cb(noteTypes[i]), noteTypes.indexOf(selNote != null ? selNote.ty : newType)));
	}

	function pickEventNameThen(cb:String->Void):Void
	{
		setPlaying(false);
		var names:Array<String> = [];
		var map:Array<Int> = [];
		for (i in 1...eventsList.length)
		{
			names.push(eventsList[i][0]);
			map.push(i);
		}
		openSubState(new ChartPicker('Elige un evento', names, function(i:Int) cb(eventsList[map[i]][0])));
	}

	function pickEventName():Void
	{
		if (selEv == null)
			return;
		var ev:MEventEnt = selEv;
		var idx:Int = evIdx;
		pickEventNameThen(function(name:String)
		{
			pushUndo('evname');
			lastEventName = name;
			ev.list[idx][0] = name;
			refreshPanel();
		});
	}

	function editEventValue(which:Int):Void
	{
		if (selEv == null)
			return;
		setPlaying(false);
		var ev:MEventEnt = selEv;
		var idx:Int = evIdx;
		openSubState(new ChartPrompt('Valor ' + which + ' de ' + ev.list[idx][0], ev.list[idx][which], function(txt:String)
		{
			pushUndo('evval');
			ev.list[idx][which] = txt;
			refreshPanel();
		}));
	}

	function changeEvIdx(dir:Int):Void
	{
		if (selEv == null)
			return;
		evIdx = (evIdx + dir + selEv.list.length) % selEv.list.length;
		refreshPanel();
	}

	function addEventToSelected():Void
	{
		if (selEv == null)
			return;
		pushUndo('evadd');
		selEv.list.push([lastEventName, '', '']);
		evIdx = selEv.list.length - 1;
		refreshPanel();
	}

	function applyTimingChange(fn:Void->Void):Void
	{
		var nb:Array<Float> = [for (e in ents) beatAt(e.t)];
		var ne:Array<Float> = [for (e in ents) beatAt(e.t + e.l) - beatAt(e.t)];
		var vb:Array<Float> = [for (e in evs) beatAt(e.t)];
		fn();
		rebuildTiming();
		for (i in 0...ents.length)
		{
			var e:MNoteEnt = ents[i];
			e.t = timeAtBeat(nb[i]);
			e.l = timeAtBeat(nb[i] + ne[i]) - e.t;
		}
		for (i in 0...evs.length)
			evs[i].t = timeAtBeat(vb[i]);
		maxLen = 0;
		for (e in ents)
			if (e.l > maxLen)
				maxLen = e.l;
		ensureSections();
		syncView();
	}

	function openMenu():Void
	{
		setPlaying(false);
		var items:Array<String> = [
			'Guardar',
			'Guardar solo eventos',
			'Abrir chart...',
			'Importar eventos...',
			'Codename to Psych...',
			'Datos de la cancion',
			'Opciones de seccion',
			'Ajustes',
			'Jugar desde el inicio',
			'Jugar desde aqui',
			'Editor completo (avanzado)',
			'Salir'
		];
		openSubState(new ChartPicker('Menu', items, function(i:Int)
		{
			switch (i)
			{
				case 0:
					saveChart();
				case 1:
					saveEventsOnly();
				case 2:
					openChartFile();
				case 3:
					importCodenameEvents();
				case 4:
					openCodenameMenu();
				case 5:
					openSongData();
				case 6:
					openSectionOptions();
				case 7:
					openSettings();
				case 8:
					goToPlayState(false);
				case 9:
					goToPlayState(true);
				case 10:
					openAdvanced();
				case 11:
					exitEditor();
			}
		}));
	}

	function openCodenameMenu():Void
	{
		var items:Array<String> = ['Chart (convertir y guardar en exports)', 'Chart (abrir en el editor)', 'events.json', 'Definicion de evento -> txt'];
		openSubState(new ChartPicker('Codename to Psych', items, function(i:Int)
		{
			switch (i)
			{
				case 0:
					convertCodenameChart();
				case 1:
					openChartFile();
				case 2:
					convertCodenameEventsFile();
				default:
					importCodenameEvents();
			}
		}));
	}

	function askYesNo(title:String, onYes:Void->Void, onNo:Void->Void):Void
	{
		openSubState(new ChartPicker(title, ['Si', 'No'], function(i:Int)
		{
			if (i == 0)
				onYes();
			else
				onNo();
		}));
	}

	function saveToExports(name:String, data:String):Void
	{
		fileDialog.openDirectory('Guardar en exports', function()
		{
			try
			{
				var dir:String = fileDialog.path.replace('\\', '/');
				if (!dir.endsWith('/'))
					dir += '/';
				File.saveContent(dir + name, data);
				toast('Guardado: ' + dir + name);
			}
			catch (e:Dynamic)
			{
				toast('Error al guardar ' + name);
			}
		}, null, function() toast('Error al elegir la carpeta'));
	}

	function convertCodenameEventsFile():Void
	{
		if (!fileDialog.completed)
			return;
		fileDialog.open(null, 'events.json de Codename', null, function()
		{
			try
			{
				var data:Dynamic = haxe.Json.parse(fileDialog.data);
				if (!CodenameChart.isEventsFile(data))
				{
					toast('Ese archivo no es un events.json de Codename');
					return;
				}
				var conv:SwagSong = CodenameChart.convertEventsFile(data);
				saveToExports('events.json', PsychJsonPrinter.print({events: conv.events, format: 'psych_v1'}, ['events']));
			}
			catch (e:Dynamic)
			{
				toast('Error al convertir los eventos');
			}
		});
	}

	function convertCodenameChart():Void
	{
		if (!fileDialog.completed)
			return;
		fileDialog.open(null, 'Chart de Codename', null, function()
		{
			var chart:Dynamic = null;
			var diff:String = '';
			try
			{
				chart = haxe.Json.parse(fileDialog.data);
				diff = Path.withoutExtension(Path.withoutDirectory(fileDialog.path.replace('\\', '/')));
			}
			catch (e:Dynamic)
			{
				toast('Error al leer el chart');
				return;
			}
			if (!CodenameChart.isChart(chart))
			{
				toast('Ese archivo no es un chart de Codename');
				return;
			}

			var finish:Dynamic->Array<Dynamic>->Void = function(meta:Dynamic, extra:Array<Dynamic>)
			{
				try
				{
					var conv:SwagSong = CodenameChart.convertPicked(chart, diff, meta, extra);
					var name:String = Paths.formatToSongPath(conv.song) + '-' + Paths.formatToSongPath(diff) + '.json';
					saveToExports(name, PsychJsonPrinter.print(conv, ['sectionNotes', 'events']));
				}
				catch (e:Dynamic)
				{
					toast('Error al convertir el chart');
				}
			};

			var askEvents:Dynamic->Void = function(meta:Dynamic)
			{
				askYesNo('Agregar un events.json?', function()
				{
					fileDialog.open(null, 'events.json de Codename', null, function()
					{
						try
						{
							var data:Dynamic = haxe.Json.parse(fileDialog.data);
							var raw:Dynamic = Std.isOfType(data, Array) ? data : Reflect.field(data, 'events');
							if (!Std.isOfType(raw, Array))
							{
								toast('Ese archivo no es un events.json de Codename');
								return;
							}
							var list:Array<Dynamic> = raw;
							finish(meta, list);
						}
						catch (e:Dynamic)
						{
							toast('Error al leer events.json');
						}
					});
				}, function() finish(meta, null));
			};

			askYesNo('Agregar un meta.json?', function()
			{
				fileDialog.open(null, 'meta.json de Codename', null, function()
				{
					try
					{
						askEvents(haxe.Json.parse(fileDialog.data));
					}
					catch (e:Dynamic)
					{
						toast('Error al leer meta.json');
					}
				});
			}, function() askEvents(null));
		});
	}

	function openAdvanced():Void
	{
		var go:Void->Void = function()
		{
			setPlaying(false);
			updateChartData();
			PlayState.SONG.format = 'psych_v1';
			persistentUpdate = false;
			MusicBeatState.switchState(new ChartingState());
		};
		if (dirty)
		{
			openSubState(new ChartPicker('Se abrira con los cambios actuales', ['Abrir editor completo', 'Cancelar'], function(i:Int)
			{
				if (i == 0)
					go();
			}));
		}
		else
			go();
	}

	function saveEventsOnly():Void
	{
		setPlaying(false);
		updateChartData();
		var data:String = PsychJsonPrinter.print({events: PlayState.SONG.events, format: 'psych_v1'}, ['events']);
		#if mobile
		StorageUtil.saveContent('events.json', data, false);
		toast('Guardado: saves/events.json');
		#else
		fileDialog.save('events.json', data, function() toast('Eventos guardados'), null, function() toast('Error al guardar'));
		#end
	}

	function pickFrom(title:String, list:Array<String>, current:String, apply:String->Void):Void
	{
		var items:Array<String> = list.copy();
		items.sort(function(a:String, b:String) return a.toLowerCase() < b.toLowerCase() ? -1 : 1);
		var sel:Int = items.indexOf(current);
		openSubState(new ChartPicker(title, items, function(i:Int)
		{
			if (i >= 0 && i < items.length)
			{
				pushUndo('song');
				apply(items[i]);
				dirty = true;
				toast(title + ': ' + items[i]);
			}
		}, sel));
	}

	function openSongData():Void
	{
		var song:SwagSong = PlayState.SONG;
		var items:Array<String> = [
			'Nombre: ' + song.song,
			'Jugador: ' + song.player1,
			'Oponente: ' + song.player2,
			'GF: ' + song.gfVersion,
			'Escenario: ' + song.stage,
			'Usa voces: ' + (song.needsVoices ? 'SI' : 'NO'),
			'Desactivar RGB de notas: ' + (song.disableNoteRGB ? 'SI' : 'NO')
		];
		openSubState(new ChartPicker('Datos de la cancion', items, function(i:Int)
		{
			var chars:Array<String> = loadFileList('characters/', 'data/characterList.txt');
			switch (i)
			{
				case 0:
					openSubState(new ChartPrompt('Nombre de la cancion', song.song, function(tx:String)
					{
						var v:String = tx.trim();
						if (v == '')
							return;
						pushUndo('song');
						song.song = v;
						dirty = true;
					}));
				case 1:
					pickFrom('Jugador', chars, song.player1, function(v:String) song.player1 = v);
				case 2:
					pickFrom('Oponente', chars, song.player2, function(v:String) song.player2 = v);
				case 3:
					pickFrom('GF', chars, song.gfVersion, function(v:String) song.gfVersion = v);
				case 4:
					pickFrom('Escenario', loadFileList('stages/', 'data/stageList.txt'), song.stage, function(v:String) song.stage = v);
				case 5:
					pushUndo('song');
					song.needsVoices = !song.needsVoices;
					dirty = true;
					toast('Usa voces: ' + (song.needsVoices ? 'SI' : 'NO'));
				case 6:
					pushUndo('song');
					song.disableNoteRGB = !song.disableNoteRGB;
					dirty = true;
					toast('RGB de notas ' + (song.disableNoteRGB ? 'desactivado' : 'activado'));
			}
		}));
	}

	function openSectionOptions():Void
	{
		var song:SwagSong = PlayState.SONG;
		var si:Int = curSec();
		var s:SwagSection = song.notes[si];
		var items:Array<String> = [
			'Ir a la seccion... (1-' + song.notes.length + ')',
			'Tiempos de esta seccion: ' + s.sectionBeats,
			'Anadir seccion al final',
			'Borrar ultima seccion (si esta vacia)',
			'Copiar notas de otra seccion...',
			'Camara: ' + camName(s)
		];
		openSubState(new ChartPicker('Seccion ' + (si + 1), items, function(i:Int)
		{
			switch (i)
			{
				case 0:
					openSubState(new ChartPrompt('Ir a la seccion', Std.string(si + 1), function(tx:String)
					{
						var v:Int = Std.int(parsePositive(tx));
						if (v < 1)
							return;
						v = Std.int(Math.min(v, song.notes.length)) - 1;
						setTime(secStart[v]);
						syncView();
					}));
				case 1:
					openSubState(new ChartPrompt('Tiempos de la seccion', Std.string(s.sectionBeats), function(tx:String)
					{
						var v:Float = parsePositive(tx);
						if (v < 0)
							return;
						pushUndo('beats');
						applyTimingChange(function() s.sectionBeats = v);
						dirty = true;
					}));
				case 2:
					pushUndo('section');
					var last:SwagSection = song.notes[song.notes.length - 1];
					song.notes.push(newSection(last.mustHitSection, last.sectionBeats, false));
					rebuildTiming();
					dirty = true;
					toast('Seccion anadida');
				case 3:
					var lastIdx:Int = song.notes.length - 1;
					var hasNotes:Bool = false;
					for (e in ents)
						if (secAtTime(e.t) >= lastIdx)
							hasNotes = true;
					for (e in evs)
						if (secAtTime(e.t) >= lastIdx)
							hasNotes = true;
					if (lastIdx < 1 || hasNotes || secStart[lastIdx] < songLen)
					{
						toast('No se puede borrar esa seccion');
						return;
					}
					pushUndo('section');
					song.notes.pop();
					rebuildTiming();
					dirty = true;
					toast('Seccion borrada');
				case 4:
					openSubState(new ChartPrompt('Copiar desde la seccion', Std.string(si), function(tx:String)
					{
						var v:Int = Std.int(parsePositive(tx)) - 1;
						if (v < 0 || v >= song.notes.length || v == si)
							return;
						copySectionFrom(v, si);
					}));
				case 5:
					cycleCam(si);
			}
		}));
	}

	function copySectionFrom(from:Int, to:Int):Void
	{
		var a:Float = secStart[from];
		var b:Float = secStart[from + 1];
		var offset:Float = secStart[to] - a;
		var c:Float = secStart[to];
		var d:Float = secStart[to + 1];
		pushUndo('copy');
		var fresh:Array<MNoteEnt> = [];
		for (e in ents)
			if (e.t >= a && e.t < b)
			{
				var nt:Float = e.t + offset;
				if (nt >= c && nt < d)
					fresh.push({t: nt, c: e.c, l: e.l, ty: e.ty});
			}
		var kept:Array<MNoteEnt> = [for (e in ents) if (!(e.t >= c && e.t < d)) e];
		ents = kept.concat(fresh);
		sortEnts();
		dirty = true;
		toast('Seccion ' + (from + 1) + ' copiada a ' + (to + 1));
	}

	function parsePositive(txt:String):Float
	{
		var v:Float = Std.parseFloat(txt.trim());
		if (Math.isNaN(v) || v <= 0)
			return -1;
		return v;
	}

	function openSettings():Void
	{
		var song:SwagSong = PlayState.SONG;
		var si:Int = curSec();
		var items:Array<String> = [
			'BPM inicial: ' + song.bpm,
			'BPM desde la seccion ' + si + ': ' + secBpmA[si],
			'Velocidad de notas: ' + song.speed,
			'Offset de audio (ms): ' + Conductor.offset,
			'Hitsound: ' + (hitsoundOn ? 'SI' : 'NO'),
			'Velocidad de reproduccion: ' + playRate + 'x',
			'Volumen musica: ' + Std.int(FlxG.sound.music.volume * 100) + '%',
			'Volumen voces: ' + Std.int(vocals.volume * 100) + '%'
		];
		openSubState(new ChartPicker('Ajustes', items, function(i:Int)
		{
			switch (i)
			{
				case 0:
					openSubState(new ChartPrompt('BPM inicial', Std.string(song.bpm), function(t:String)
					{
						var v:Float = parsePositive(t);
						if (v < 0)
							return;
						pushUndo('bpm');
						applyTimingChange(function() song.bpm = v);
					}));
				case 1:
					openSubState(new ChartPrompt('BPM desde la seccion ' + si, Std.string(secBpmA[si]), function(t:String)
					{
						var v:Float = parsePositive(t);
						if (v < 0)
							return;
						pushUndo('bpm');
						applyTimingChange(function()
						{
							var s:SwagSection = song.notes[si];
							s.changeBPM = true;
							s.bpm = v;
						});
					}));
				case 2:
					openSubState(new ChartPrompt('Velocidad de notas', Std.string(song.speed), function(t:String)
					{
						var v:Float = parsePositive(t);
						if (v < 0)
							return;
						pushUndo('speed');
						song.speed = v;
					}));
				case 3:
					openSubState(new ChartPrompt('Offset de audio (ms)', Std.string(Conductor.offset), function(t:String)
					{
						var v:Float = Std.parseFloat(t.trim());
						if (Math.isNaN(v))
							return;
						pushUndo('offset');
						song.offset = v;
						Conductor.offset = v;
					}));
				case 4:
					hitsoundOn = !hitsoundOn;
					toast('Hitsound ' + (hitsoundOn ? 'activado' : 'desactivado'));
				case 5:
					var rates:Array<Float> = [0.5, 0.75, 1, 1.25];
					var ri:Int = rates.indexOf(playRate);
					playRate = rates[(ri + 1) % rates.length];
					applyRate();
					toast('Reproduccion a ' + playRate + 'x');
				case 6:
					var nv:Float = FlxG.sound.music.volume > 0.9 ? 0.5 : (FlxG.sound.music.volume > 0.4 ? 0 : 1);
					FlxG.sound.music.volume = nv;
					toast('Volumen musica ' + Std.int(nv * 100) + '%');
				case 7:
					var nv:Float = vocals.volume > 0.9 ? 0.5 : (vocals.volume > 0.4 ? 0 : 1);
					vocals.volume = nv;
					opponentVocals.volume = nv;
					toast('Volumen voces ' + Std.int(nv * 100) + '%');
			}
		}));
	}

	function saveChart():Void
	{
		setPlaying(false);
		updateChartData();
		var chartData:String = PsychJsonPrinter.print(PlayState.SONG, ['sectionNotes', 'events']);
		PlayState.SONG.format = 'psych_v1';
		var chartName:String = Paths.formatToSongPath(PlayState.SONG.song) + '.json';
		if (cneName != '')
			chartName = Paths.formatToSongPath(PlayState.SONG.song) + '-' + cneName + '.json';
		else if (Song.chartPath != null && Song.chartPath.length > 0)
			chartName = Path.withoutDirectory(Song.chartPath.replace('\\', '/'));

		#if mobile
		StorageUtil.saveContent(chartName, chartData, false);
		dirty = false;
		toast('Guardado: saves/' + chartName);
		#elseif sys
		if (Song.chartPath != null)
		{
			try
			{
				File.saveContent(Song.chartPath, chartData);
				dirty = false;
				toast('Guardado: ' + Song.chartPath);
			}
			catch (e:Dynamic)
			{
				toast('Error al guardar');
			}
		}
		else
		{
			fileDialog.save(chartName, chartData, function()
			{
				Song.chartPath = fileDialog.path.replace('\\', '/');
				dirty = false;
				toast('Guardado');
			}, null, function() toast('Error al guardar'));
		}
		#else
		fileDialog.save(chartName, chartData, function()
		{
			dirty = false;
			toast('Guardado');
		}, null, function() toast('Error al guardar'));
		#end
	}

	function openChartFile():Void
	{
		if (!fileDialog.completed)
			return;
		var run:Void->Void = function()
		{
			fileDialog.open(null, null, null, function()
			{
				try
				{
					var filePath:String = fileDialog.path.replace('\\', '/');
					var loaded:SwagSong = Song.parseJSON(fileDialog.data, filePath.substr(filePath.lastIndexOf('/')), 'psych_v1', filePath);
					if (loaded == null || !Reflect.hasField(loaded, 'song'))
					{
						toast('Ese archivo no es un chart valido');
						return;
					}
					PlayState.SONG = loaded;
					Song.chartPath = fileDialog.path;
					StageData.loadDirectory(PlayState.SONG);
					onChartLoaded();
					syncView();
					setPanelMode();
					toast(fromCodename ? 'Chart de Codename convertido' : 'Chart abierto');
				}
				catch (e:Dynamic)
				{
					toast('Error al abrir el chart');
				}
			});
		};
		if (dirty)
		{
			openSubState(new ChartPicker('Hay cambios sin guardar', ['Abrir de todos modos', 'Cancelar'], function(i:Int)
			{
				if (i == 0)
					run();
			}));
		}
		else
			run();
	}

	function importCodenameEvents():Void
	{
		if (!fileDialog.completed)
			return;
		fileDialog.open(null, null, null, function()
		{
			try
			{
				var filePath:String = fileDialog.path.replace('\\', '/');
				var data:Dynamic = haxe.Json.parse(fileDialog.data);
				if (CodenameChart.isEventDefinition(data))
				{
					var evName:String = Path.withoutExtension(Path.withoutDirectory(filePath));
					var txt:String = CodenameChart.eventDefinitionToText(evName, data);
					#if mobile
					StorageUtil.saveContent(evName + '.txt', txt, false);
					toast('Guardado saves/' + evName + '.txt (muevelo a custom_events)');
					#else
					fileDialog.save(evName + '.txt', txt, function() toast('Descripcion de evento guardada'), null, function() toast('Error al guardar'));
					#end
				}
				else
				{
					var list:Array<Dynamic> = null;
					if (CodenameChart.isEventsFile(data))
						list = CodenameChart.eventsFromFile(data);
					else
					{
						var parsed:SwagSong = Song.parseJSON(fileDialog.data, filePath, 'psych_v1', filePath);
						if (parsed != null)
							list = parsed.events;
					}
					if (list == null || list.length < 1)
					{
						toast('No se encontraron eventos en ese archivo');
						return;
					}
					pushUndo('import');
					var count:Int = 0;
					for (item in list)
					{
						var et:Float = item[0];
						var raw:Array<Dynamic> = item[1];
						var entry:Array<Array<String>> = [];
						for (sub in raw)
						{
							var arr:Array<Dynamic> = sub;
							entry.push([str0(arr[0]), str0(arr[1]), str0(arr[2])]);
							count++;
						}
						evs.push({t: et, list: entry});
					}
					sortEvs();
					dirty = true;
					toast('Importados ' + count + ' eventos');
				}
			}
			catch (e:Dynamic)
			{
				toast('Error al leer el archivo');
			}
		});
	}

	inline function str0(v:Dynamic):String
		return v == null ? '' : Std.string(v);

	function goToPlayState(fromHere:Bool):Void
	{
		setPlaying(false);
		updateChartData();
		persistentUpdate = false;
		FlxG.mouse.visible = false;
		StageData.loadDirectory(PlayState.SONG);
		PlayState.altInstrumentals = null;
		if (fromHere && hasAudio)
			PlayState.startOnTime = Math.max(0, curT - Conductor.offset);
		Conductor.songPosition = curT;
		LoadingState.loadAndSwitchState(new PlayState());
		ClientPrefs.toggleVolumeKeys(true);
	}

	function exitEditor():Void
	{
		var leave:Void->Void = function()
		{
			setPlaying(false);
			PlayState.chartingMode = false;
			MusicBeatState.switchState(new states.editors.MasterEditorMenu());
			FlxG.sound.playMusic(Paths.music('freakyMenu'));
			FlxG.mouse.visible = false;
		};
		if (dirty)
		{
			openSubState(new ChartPicker('Hay cambios sin guardar', ['Salir sin guardar', 'Cancelar'], function(i:Int)
			{
				if (i == 0)
					leave();
			}));
		}
		else
			leave();
	}

	function updateBars():Void
	{
		var si:Int = curSec();
		var song:SwagSong = PlayState.SONG;
		infoTxt.text = 'Sec ' + si + '/' + (song.notes.length - 1) + '   ' + fmtTime(curT) + ' / ' + fmtTime(songLen) + '   BPM ' + Math.round(secBpmA[si] * 100) / 100
			+ (dirty ? '   *' : '');

		var frac:Float = songLen > 0 ? FlxMath.bound(curT / songLen, 0, 1) : 0;
		var tw:Float = W - mL * 2;
		placeRect(tlFill, mL, tlY, Math.max(1, tw * frac), TL_H, 0xFF2E8B57, 1);
		placeRect(tlMark, mL + tw * frac - 2, tlY - 3, 4, TL_H + 6, 0xFFFFFFFF, 1);
	}

	function renderGrid():Void
	{
		var topBeat:Float = viewBeat - (strumY - gridTop) / beatH - 0.5;
		var botBeat:Float = viewBeat + (gridBottom - strumY) / beatH + 0.5;

		linePool.begin();
		bandPool.begin();
		susPool.begin();
		evPool.begin();
		textPool.begin();
		evTextPool.begin();
		secTextPool.begin();
		for (p in notePools)
			p.begin();

		var gridW:Float = gridRight - evX;
		var div:Float = snapDiv();
		var minorOk:Bool = (beatH / div) >= 9 && div > 1;
		var b0:Int = Math.floor(Math.max(0, topBeat));
		var b1:Int = Math.ceil(botBeat);
		for (b in b0...b1 + 1)
		{
			var y:Float = yOfBeat(b);
			placeRect(linePool.next(), evX, y - 1, gridW, 2, 0xFFFFFFFF, 0.22);
			if (minorOk)
			{
				for (k in 1...Std.int(div))
					placeRect(linePool.next(), evX, yOfBeat(b + k / div) - 1, gridW, 1, 0xFFFFFFFF, 0.08);
			}
		}

		var s0:Int = secAtBeat(Math.max(0, topBeat));
		var s1:Int = secAtBeat(Math.max(0, botBeat));
		var song:SwagSong = PlayState.SONG;
		for (si in s0...s1 + 1)
		{
			if (si >= song.notes.length)
				break;
			var s:SwagSection = song.notes[si];
			var yTop:Float = yOfBeat(secBeat[si]);
			var yBot:Float = yOfBeat(secBeat[si] + secBeatsA[si]);
			placeRect(bandPool.next(), secX + 2, yTop + 2, SEC_W - 4, Math.max(2, yBot - yTop - 4), camColor(s), 0.45);
			placeRect(linePool.next(), secX, yTop - 2, gridRight - secX, 4, 0xFFFFFFFF, 0.7);

			var tx:FlxText = secTextPool.next();
			tx.text = 'S' + si + '\n' + camName(s);
			var ly:Float = FlxMath.bound(yTop + 6, gridTop + 4, Math.max(gridTop + 4, yBot - 50));
			tx.setPosition(secX + 2, ly);
		}

		var winStartT:Float = timeAtBeat(Math.max(0, topBeat - 1));
		var winEndT:Float = timeAtBeat(botBeat + 1);
		visNotes = [];
		visY = [];
		visTail = [];
		var size:Float = COL_W - 8;
		var i:Int = lowerBound(winStartT - maxLen);
		while (i < ents.length)
		{
			var e:MNoteEnt = ents[i];
			i++;
			if (e.t > winEndT)
				break;
			var nb:Float = beatAt(e.t);
			var y:Float = yOfBeat(nb);
			var tail:Float = e.l > 0 ? (beatAt(e.t + e.l) - nb) * beatH : 0;
			if (y + tail < gridTop - 40 || y > gridBottom + 40)
				continue;

			visNotes.push(e);
			visY.push(y);
			visTail.push(tail);

			var cx:Float = noteX + e.c * COL_W + COL_W / 2;
			if (tail > 1)
				placeRect(susPool.next(), cx - 7, y, 14, tail, NOTE_COLORS[e.c % 4], 0.75);

			var spr:FlxSprite = notePools[e.c].next();
			spr.x = cx - size / 2;
			spr.y = y - size / 2;
			spr.alpha = 1;

			if (e.ty != null && e.ty != '')
			{
				var lbl:FlxText = textPool.next();
				lbl.text = e.ty.substr(0, 3).toUpperCase();
				lbl.setPosition(cx - size / 2, y - lbl.height / 2);
			}
		}

		var selShown:Bool = false;
		for (ev in evs)
		{
			if (ev.t < winStartT)
				continue;
			if (ev.t > winEndT)
				break;
			var y:Float = yOfBeat(beatAt(ev.t));
			if (y < gridTop - 30 || y > gridBottom + 30)
				continue;
			placeRect(evPool.next(), evX + 4, y - 20, EV_W - 8, 40, 0xFFB58A2E, 1);
			var tx:FlxText = evTextPool.next();
			var first:Array<String> = ev.list[0];
			var nm:String = first[0] == '' ? '?' : first[0];
			if (nm.length > 15)
				nm = nm.substr(0, 14) + '.';
			var vals:String = (first[1] + ',' + first[2]);
			if (vals == ',')
				vals = '';
			if (vals.length > 17)
				vals = vals.substr(0, 16) + '.';
			tx.text = nm + (ev.list.length > 1 ? ' +' + (ev.list.length - 1) : '') + '\n' + vals;
			tx.setPosition(evX + 9, y - 19);
			if (ev == selEv)
			{
				placeRect(selSpr, evX, y - 25, EV_W, 50, 0xFFFFFFFF, 0.95);
				selShown = true;
			}
		}

		if (selNote != null)
		{
			for (j in 0...visNotes.length)
			{
				if (visNotes[j] == selNote)
				{
					var cx:Float = noteX + selNote.c * COL_W + COL_W / 2;
					placeRect(selSpr, cx - size / 2 - 5, visY[j] - size / 2 - 5, size + 10, size + 10, 0xFFFFFFFF, 0.95);
					selShown = true;
					break;
				}
			}
		}
		selSpr.visible = selShown;

		linePool.end();
		bandPool.end();
		susPool.end();
		evPool.end();
		textPool.end();
		evTextPool.end();
		secTextPool.end();
		for (p in notePools)
			p.end();
	}

	function handleInput(elapsed:Float):Void
	{
		MPtr.update();
		for (b in allBtns)
			b.tick(elapsed);

		if (MPtr.just)
		{
			downKind = 0;
			downBtn = null;
			moved = false;
			holdT = 0;
			repT = 0;
			for (b in allBtns)
			{
				if (b.hit(MPtr.x, MPtr.y))
				{
					downKind = 1;
					downBtn = b;
					b.press();
					break;
				}
			}
			if (downKind == 0)
			{
				if (MPtr.y >= tlY - 8 && MPtr.y <= tlY + TL_H + 8 && MPtr.x >= mL && MPtr.x <= W - mL)
				{
					downKind = 3;
				}
				else if (MPtr.y >= gridTop && MPtr.y <= gridBottom && MPtr.x >= secX && MPtr.x < gridRight)
				{
					downKind = 2;
					downX = MPtr.x;
					downY = MPtr.y;
					downBeat = viewBeat;
				}
			}
		}

		if (downKind == 1 && downBtn != null && downBtn.repeat && MPtr.down)
		{
			holdT += elapsed;
			if (holdT > 0.45)
			{
				repT += elapsed;
				if (repT > 0.08)
				{
					repT = 0;
					if (downBtn.action != null)
						downBtn.action();
				}
			}
		}

		if (downKind == 3 && MPtr.down)
		{
			var frac:Float = FlxMath.bound((MPtr.x - mL) / (W - mL * 2), 0, 1);
			setTime(frac * songLen);
		}

		if (downKind == 2 && MPtr.down)
		{
			if (!moved && Math.abs(MPtr.y - downY) > 14)
			{
				moved = true;
				setPlaying(false);
			}
			if (moved)
			{
				var nb:Float = downBeat - (MPtr.y - downY) / beatH;
				setTime(timeAtBeat(Math.max(0, nb)));
			}
		}

		if (MPtr.up)
		{
			if (downKind == 2 && !moved)
			{
				if (downX < evX)
					tapSection(downY);
				else if (downX < noteX)
					tapEvents(downY);
				else
					tapNotes(downX, downY);
			}
			downKind = 0;
			downBtn = null;
		}
	}

	function updatePlayback(elapsed:Float):Void
	{
		if (!playing)
			return;
		var prevT:Float = curT;
		if (hasAudio)
		{
			var mt:Float = FlxG.sound.music.time;
			if (mt != lastMusicTime)
			{
				lastMusicTime = mt;
				curT = mt + Conductor.offset;
			}
			else
				curT += elapsed * 1000 * playRate;

			if (!FlxG.sound.music.playing && curT > 200)
			{
				setPlaying(false);
				curT = Math.max(0, songLen - 1);
			}
		}
		else
			curT += elapsed * 1000 * playRate;

		if (curT >= songLen)
		{
			setPlaying(false);
			curT = Math.max(0, songLen - 1);
		}
		if (curT < prevT)
			prevT = curT;

		if (hitsoundOn && playing)
		{
			var k:Int = lowerBound(prevT + 0.001);
			var ping:Bool = false;
			while (k < ents.length && ents[k].t <= curT)
			{
				ping = true;
				k++;
			}
			if (ping)
				FlxG.sound.play(Paths.sound('hitsound'), 0.6);
		}
		syncView();
	}

	override function update(elapsed:Float)
	{
		#if android
		if (FlxG.android.justReleased.BACK && subState == null)
			openMenu();
		#end

		if (toastT > 0)
		{
			toastT -= elapsed;
			var a:Float = Math.min(1, toastT * 2);
			toastTxt.alpha = a;
			toastBg.alpha = a * 0.75;
		}

		if (subState == null)
		{
			handleInput(elapsed);
			updatePlayback(elapsed);

			if (FlxG.keys.justPressed.SPACE)
				setPlaying(!playing);
			if (FlxG.keys.pressed.W || FlxG.keys.pressed.S)
			{
				setPlaying(false);
				setTime(curT + (FlxG.keys.pressed.S ? 1 : -1) * elapsed * 1000);
			}

			Conductor.songPosition = curT;
			Conductor.bpm = secBpmA[curSec()];
			updateBars();
			renderGrid();
			if (panelMode == 0 && curSec() != lastPanelSec)
			{
				lastPanelSec = curSec();
				refreshPanel();
			}
		}

		super.update(elapsed);
	}

	override function openSubState(SubState:FlxSubState)
	{
		setPlaying(false);
		super.openSubState(SubState);
	}

	override function closeSubState()
	{
		super.closeSubState();
		ClientPrefs.toggleVolumeKeys(true);
		downKind = 0;
		downBtn = null;
		refreshPanel();
	}

	override function destroy()
	{
		vocals.stop();
		opponentVocals.stop();
		fileDialog.destroy();
		for (g in noteGfx)
		{
			g.persist = false;
			g.destroyOnNoUse = true;
		}
		super.destroy();
	}
}
