package {
import flash.desktop.NativeApplication;
import flash.desktop.SystemIdleMode;
import flash.display.*;
import flash.events.*;
import flash.geom.Rectangle;
import flash.net.*;
import flash.system.*;
import flash.text.*;
import flash.ui.*;
import flash.utils.*;

/* El stub mide 800x600 y usa SHOW_ALL: el juego ve un escenario de 800x600 (igual que en PC) y AIR lo escala con GPU. */
[SWF(width="800", height="600", frameRate="60", backgroundColor="#000000")]
public class Main extends Sprite {

    // ================= CONFIGURACION =================
    private static const GAME_URL:String = "https://miceforce.click/game.swf";
    // true  = descarga el SWF y lo carga en el sandbox de la app (stage accesible, sockets sin politica)
    // false = lo carga directo desde la URL (si el juego valida el dominio / sitelock)
    private static const USE_BYTES:Boolean = true;
    // true = intenta poner los botones en las barras negras laterales (si no se ven, dejalo en false)
    private static const CONTROLS_IN_BARS:Boolean = false;
    private static const QUALITY:String = StageQuality.MEDIUM;   // LOW si aun va lento
    // ==================================================

    private static const PAD:Array = ["left", "right", "up", "down"];
    private static const UTIL:Array = ["cfg", "kbd", "ent", "num"];
    private static const KC:Object = {left: 37, right: 39, up: 38, down: 40};

    private var gameLayer:Sprite = new Sprite();
    private var ui:Sprite = new Sprite();
    private var digits:Sprite = new Sprite();
    private var msg:TextField;
    private var btn:Object = {};
    private var held:Object = {};
    private var ptrs:Dictionary = new Dictionary();
    private var loader:Loader;
    private var urlLoader:URLLoader;
    private var canRetry:Boolean = false;
    private var hidden:Boolean = false;

    public function Main() {
        if (stage) init(); else addEventListener(Event.ADDED_TO_STAGE, init);
    }

    private function init(e:Event = null):void {
        removeEventListener(Event.ADDED_TO_STAGE, init);
        stage.scaleMode = StageScaleMode.SHOW_ALL;
        stage.align = "";
        stage.quality = QUALITY;
        Multitouch.inputMode = MultitouchInputMode.TOUCH_POINT;
        try { NativeApplication.nativeApplication.systemIdleMode = SystemIdleMode.KEEP_AWAKE; } catch (x:Error) {}
        NativeApplication.nativeApplication.addEventListener(KeyboardEvent.KEY_DOWN, onNativeKey);
        NativeApplication.nativeApplication.addEventListener(Event.DEACTIVATE, releaseAll);

        addChild(gameLayer);
        buildMsg();
        ui.alpha = 0.75;
        addChild(ui);
        buildControls();
        layoutControls();

        stage.addEventListener(Event.RESIZE, layoutControls);
        stage.addEventListener(TouchEvent.TOUCH_BEGIN, onTouch);
        stage.addEventListener(TouchEvent.TOUCH_MOVE, onTouch);
        stage.addEventListener(TouchEvent.TOUCH_END, onTouch);
        stage.addEventListener(Event.ENTER_FRAME, enforce);
        loadGame();
    }

    // El juego no puede cambiar el modo de escala (equivale a forceScale de Ruffle)
    private function enforce(e:Event):void {
        if (stage.scaleMode != StageScaleMode.SHOW_ALL) stage.scaleMode = StageScaleMode.SHOW_ALL;
        if (stage.align != "") stage.align = "";
    }

    private function onNativeKey(e:KeyboardEvent):void {
        if (e.keyCode == Keyboard.BACK) e.preventDefault();   // evita cerrar la app sin querer
    }

    // ---------------- Carga del juego ----------------
    private function buildMsg():void {
        msg = new TextField();
        msg.defaultTextFormat = new TextFormat("_sans", 26, 0xFFFFFF, true, false, false, null, null, TextFormatAlign.CENTER);
        msg.x = 50; msg.y = 260; msg.width = 700; msg.height = 120;
        msg.multiline = true; msg.wordWrap = true; msg.selectable = false; msg.mouseEnabled = false;
        addChild(msg);
    }

    private function setMsg(t:String, retry:Boolean = false):void {
        msg.text = t; msg.visible = true; canRetry = retry;
    }

    private function loadGame():void {
        setMsg("Cargando juego…");
        if (loader) {
            try { loader.unloadAndStop(); } catch (x:Error) {}
            if (loader.parent) loader.parent.removeChild(loader);
            loader = null;
        }
        var req:URLRequest = new URLRequest(GAME_URL);
        try { req.useCache = false; req.cacheResponse = false; } catch (x:Error) {}

        if (USE_BYTES) {
            urlLoader = new URLLoader();
            urlLoader.dataFormat = URLLoaderDataFormat.BINARY;
            urlLoader.addEventListener(ProgressEvent.PROGRESS, onProgress);
            urlLoader.addEventListener(Event.COMPLETE, onBytes);
            urlLoader.addEventListener(IOErrorEvent.IO_ERROR, onFail);
            urlLoader.addEventListener(SecurityErrorEvent.SECURITY_ERROR, onFail);
            urlLoader.load(req);
        } else {
            try { Security.allowDomain("*"); } catch (x:Error) {}
            loader = newLoader();
            loader.load(req, new LoaderContext(false, null, null));
        }
    }

    private function newLoader():Loader {
        var l:Loader = new Loader();
        l.contentLoaderInfo.addEventListener(Event.COMPLETE, onLoaded);
        l.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, onFail);
        l.contentLoaderInfo.addEventListener(SecurityErrorEvent.SECURITY_ERROR, onFail);
        l.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onUncaught);
        return l;
    }

    private function onProgress(e:ProgressEvent):void {
        if (e.bytesTotal > 0) msg.text = "Cargando juego… " + int(100 * e.bytesLoaded / e.bytesTotal) + "%";
    }

    private function onBytes(e:Event):void {
        var ctx:LoaderContext = new LoaderContext(false, new ApplicationDomain(ApplicationDomain.currentDomain));
        ctx.allowCodeImport = true;
        loader = newLoader();
        loader.loadBytes(urlLoader.data as ByteArray, ctx);
    }

    private function onLoaded(e:Event):void {
        gameLayer.addChild(loader);
        msg.visible = false; canRetry = false;
    }

    private function onFail(e:Event):void {
        setMsg("No se pudo cargar el juego.\nToca la pantalla para reintentar.", true);
    }

    private function onUncaught(e:UncaughtErrorEvent):void { e.preventDefault(); }

    // ---------------- Controles ----------------
    private function buildControls():void {
        var i:int, b:Btn;
        for (i = 0; i < PAD.length; i++) {
            b = new Btn(60, null, i + 1); b.name = PAD[i]; btn[PAD[i]] = b; ui.addChild(b);
        }
        var labels:Object = {cfg: "UI", kbd: "ABC", ent: "ENT", num: "0-9"};
        for (i = 0; i < UTIL.length; i++) {
            b = new Btn(48, labels[UTIL[i]], 0); b.name = UTIL[i]; btn[UTIL[i]] = b; ui.addChild(b);
            b.addEventListener(TouchEvent.TOUCH_BEGIN, onUtil);
            b.addEventListener(TouchEvent.TOUCH_END, onUtil);
        }
        for (i = 0; i < 10; i++) {
            b = new Btn(34, String(i), 0); b.name = "d" + i; b.x = i * 38;
            b.addEventListener(TouchEvent.TOUCH_BEGIN, onDigit);
            digits.addChild(b);
        }
        digits.visible = false;
        ui.addChild(digits);
    }

    private function layoutControls(e:Event = null):void {
        var W:Number = 800, H:Number = 600, m:Number = 10, bs:Number = 60, us:Number = 48, g:Number = 8;
        var lx:Number = m, rx:Number = W - m, i:int;
        if (CONTROLS_IN_BARS && stage.fullScreenHeight > 0) {
            var asp:Number = stage.fullScreenWidth / stage.fullScreenHeight;
            var bar:Number = Math.max(0, (H * asp - W) / 2);
            if (bar > bs * 2 + g + m * 2) { lx = -bar + m; rx = W + bar - m; }
        }
        btn.left.x = lx;               btn.left.y = H - bs - m;
        btn.right.x = lx + bs + g;     btn.right.y = H - bs - m;
        btn.up.x = rx - bs;            btn.up.y = H - 2 * bs - g - m;
        btn.down.x = rx - bs;          btn.down.y = H - bs - m;
        for (i = 0; i < UTIL.length; i++) { btn[UTIL[i]].x = rx - us; btn[UTIL[i]].y = m + i * (us + g); }
        digits.x = (W - 10 * 38) / 2; digits.y = H - 34 - m;
    }

    private function padAt(x:Number, y:Number):String {
        if (hidden) return null;
        var best:String = null, bd:Number = 1e12;
        for each (var n:String in PAD) {
            var r:Rectangle = Btn(btn[n]).getBounds(stage);
            var sl:Number = Math.max(6, r.width * 0.14);
            if (x >= r.left - sl && x <= r.right + sl && y >= r.top - sl && y <= r.bottom + sl) {
                var dx:Number = x - (r.left + r.right) / 2, dy:Number = y - (r.top + r.bottom) / 2;
                var d:Number = dx * dx + dy * dy;
                if (d < bd) { bd = d; best = n; }
            }
        }
        return best;
    }

    // D-pad multitactil: cada dedo se evalua por posicion
    private function onTouch(e:TouchEvent):void {
        var id:int = e.touchPointID;
        if (e.type == TouchEvent.TOUCH_END) { delete ptrs[id]; sync(); return; }
        if (e.type == TouchEvent.TOUCH_BEGIN && canRetry) { loadGame(); return; }
        var k:String = padAt(e.stageX, e.stageY);
        if (e.type == TouchEvent.TOUCH_BEGIN) { if (k == null) return; ptrs[id] = k; }
        else { if (!(id in ptrs)) return; ptrs[id] = k; }
        sync();
    }

    private function sync():void {
        var want:Object = {}, v:String;
        for each (v in ptrs) { if (v) want[v] = true; }
        for each (var n:String in PAD) {
            if (want[n] && !held[n]) { held[n] = true; Btn(btn[n]).setOn(true); sendKey(KeyboardEvent.KEY_DOWN, KC[n]); }
            else if (!want[n] && held[n]) { held[n] = false; Btn(btn[n]).setOn(false); sendKey(KeyboardEvent.KEY_UP, KC[n]); }
        }
    }

    private function releaseAll(e:Event = null):void {
        ptrs = new Dictionary();
        sync();
    }

    private function onUtil(e:TouchEvent):void {
        var b:Btn = Btn(e.currentTarget);
        if (e.type == TouchEvent.TOUCH_BEGIN) { b.setOn(true); return; }
        b.setOn(false);
        switch (b.name) {
            case "cfg": toggleHide(); break;
            case "kbd": openKeyboard(); break;
            case "ent": tap(Keyboard.ENTER, 13); break;
            case "num": digits.visible = !digits.visible; break;
        }
    }

    private function onDigit(e:TouchEvent):void {
        var n:int = int(Btn(e.currentTarget).name.substr(1));
        tap(48 + n, 48 + n);
    }

    private function toggleHide():void {
        hidden = !hidden;
        releaseAll();
        for each (var n:String in PAD) Btn(btn[n]).visible = !hidden;
        for each (var u:String in UTIL) { if (u != "cfg") Btn(btn[u]).visible = !hidden; }
        if (hidden) digits.visible = false;
    }

    // Enter abre el chat del juego y luego se pide el teclado nativo de Android para escribir
    private function openKeyboard():void {
        tap(Keyboard.ENTER, 13);
        setTimeout(function():void {
            var f:InteractiveObject = stage.focus;
            if (f) { try { f.requestSoftKeyboard(); } catch (x:Error) {} }
        }, 150);
    }

    private function sendKey(type:String, kc:uint, cc:uint = 0):void {
        var t:EventDispatcher = stage.focus ? stage.focus : stage;
        try { t.dispatchEvent(new KeyboardEvent(type, true, false, cc, kc, KeyLocation.STANDARD)); } catch (x:Error) {}
    }

    private function tap(kc:uint, cc:uint = 0):void {
        sendKey(KeyboardEvent.KEY_DOWN, kc, cc);
        setTimeout(sendKey, 60, KeyboardEvent.KEY_UP, kc, cc);
    }
}
}

import flash.display.Sprite;
import flash.text.*;

class Btn extends Sprite {
    public var sz:Number;
    public var arrow:int;
    public var on:Boolean = false;
    private var tf:TextField;

    public function Btn(sz:Number, label:String, arrow:int) {
        this.sz = sz; this.arrow = arrow;
        if (label) {
            tf = new TextField();
            tf.mouseEnabled = false; tf.selectable = false;
            tf.defaultTextFormat = new TextFormat("_sans", sz * 0.34, 0xFFFFFF, true, false, false, null, null, TextFormatAlign.CENTER);
            tf.width = sz; tf.height = sz * 0.5; tf.y = sz * 0.27;
            tf.text = label;
            addChild(tf);
        }
        redraw();
    }

    public function setOn(v:Boolean):void { on = v; redraw(); }

    private function redraw():void {
        graphics.clear();
        graphics.lineStyle(2, 0xFFFFFF, 0.6);
        graphics.beginFill(on ? 0xFFAA1E : 0x141622, on ? 0.9 : 0.6);
        graphics.drawRoundRect(0, 0, sz, sz, sz * 0.24, sz * 0.24);
        graphics.endFill();
        if (arrow > 0) {
            var c:Number = sz / 2, r:Number = sz * 0.22;
            graphics.lineStyle();
            graphics.beginFill(on ? 0x000000 : 0xFFFFFF, 0.9);
            switch (arrow) {
                case 1: graphics.moveTo(c - r, c); graphics.lineTo(c + r * 0.8, c - r); graphics.lineTo(c + r * 0.8, c + r); break;
                case 2: graphics.moveTo(c + r, c); graphics.lineTo(c - r * 0.8, c - r); graphics.lineTo(c - r * 0.8, c + r); break;
                case 3: graphics.moveTo(c, c - r); graphics.lineTo(c - r, c + r * 0.8); graphics.lineTo(c + r, c + r * 0.8); break;
                case 4: graphics.moveTo(c, c + r); graphics.lineTo(c - r, c - r * 0.8); graphics.lineTo(c + r, c - r * 0.8); break;
            }
            graphics.endFill();
        }
        if (tf) tf.textColor = on ? 0x000000 : 0xFFFFFF;
    }
}
