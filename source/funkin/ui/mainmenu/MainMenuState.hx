package funkin.ui.mainmenu;

import flixel.addons.transition.FlxTransitionableState;
#if FEATURE_DEBUG_MENU
import funkin.ui.debug.DebugMenuSubState;
#end
import flixel.FlxObject;
import flixel.FlxSubState;
import flixel.FlxSprite;
import flixel.effects.FlxFlicker;
import flixel.math.FlxPoint;
import flixel.util.typeLimit.NextState;
import flixel.util.FlxColor;
import flixel.tweens.FlxEase;
import funkin.graphics.FunkinCamera;
import funkin.audio.FunkinSound;
import funkin.util.SwipeUtil;
import funkin.util.InputUtil;
import flixel.tweens.FlxTween;
import funkin.ui.MusicBeatState;
import funkin.ui.UIStateMachine;
import funkin.ui.UIStateMachine.UIState;
import flixel.util.FlxTimer;
import funkin.ui.AtlasMenuList.AtlasMenuItem;
import funkin.ui.freeplay.FreeplayState;
import funkin.ui.MenuList.MenuTypedList;
import funkin.ui.MenuList.MenuListItem;
import funkin.ui.title.TitleState;
import funkin.ui.story.StoryMenuState;
import funkin.ui.Prompt;
import funkin.util.WindowUtil;
import funkin.mobile.ui.FunkinButton;
import funkin.util.MathUtil;
import funkin.util.TouchUtil;
import funkin.api.newgrounds.Referral;
import funkin.ui.mainmenu.UpgradeSparkle;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
#if FEATURE_DISCORD_RPC
import funkin.api.discord.DiscordClient;
#end
#if FEATURE_NEWGROUNDS
import funkin.api.newgrounds.NewgroundsClient;
#end
#if mobile
import funkin.mobile.input.ControlsHandler;
import funkin.mobile.util.InAppPurchasesUtil;
#end

@:nullSafety
class MainMenuState extends MusicBeatState
{
  var menuItems:Null<MenuTypedList<AtlasMenuItem>>;
  var bg:Null<FlxSprite>;
  var magenta:FlxSprite;
  // Golden Engine: images / sprites / overlays from the Main Menu Editor, behind the entries
  var goldenBackLayers:Array<FlxSprite> = [];
  var camFollow:FlxObject;
  #if mobile
  var gyroPan:Null<FlxPoint>;
  #end
  var overrideMusic:Bool = false;
  var uiStateMachine:UIStateMachine = new UIStateMachine();
  var canInteract(get, never):Bool;

  function get_canInteract():Bool
  {
    return uiStateMachine.canInteract();
  }

  static var rememberedSelectedIndex:Int = 0;

  // this should never be false on non-mobile targets.
  var hasUpgraded:Bool = false;
  var upgradeSparkles:FlxTypedSpriteGroup<UpgradeSparkle>;

  public function new(_overrideMusic:Bool = false)
  {
    super();
    overrideMusic = _overrideMusic;

    // Start in Entering state during screen fade in
    uiStateMachine.transition(EnteringMainMenu);

    upgradeSparkles = new FlxTypedSpriteGroup<UpgradeSparkle>();
    magenta = new FlxSprite(Paths.image('menuBGMagenta'));
    camFollow = new FlxObject(0, 0, 1, 1);

    // TODO: enabling and disabling keys is a lil quirky,
    // we should move towards unifying the UI and it's inputs into this UIStateMachine managed system
    FlxG.keys.enabled = true;
  }

  override function create():Void
  {
    #if FEATURE_DISCORD_RPC
    DiscordClient.instance.setPresence({state: "In the Menus", details: null});
    #end

    FlxG.cameras.reset(new FunkinCamera('mainMenu'));

    transIn = FlxTransitionableState.defaultTransIn;
    transOut = FlxTransitionableState.defaultTransOut;

    #if FEATURE_MOBILE_IAP
    trace("hasInitialized: " + InAppPurchasesUtil.hasInitialized);
    if (InAppPurchasesUtil.hasInitialized) Preferences.noAds = InAppPurchasesUtil.isPurchased(InAppPurchasesUtil.UPGRADE_PRODUCT_ID);
    // If the user is faster than their shit wifi, it gets the saved noAds instead.
    hasUpgraded = Preferences.noAds;
    #else
    // just to make sure its never accidentally turned off
    hasUpgraded = true;
    #end

    if (!overrideMusic) playMenuMusic();

    // We want the state to always be able to begin with being able to accept inputs and show the anims of the menu items.
    persistentUpdate = true;
    persistentDraw = true;

    bg = new FlxSprite(Paths.image('menuBG'));
    bg.scrollFactor.x = #if !mobile 0 #else 0.17 #end; // we want a lil x scroll on mobile
    bg.scrollFactor.y = 0.17;
    bg.setGraphicSize(Std.int(FlxG.width * 1.2));
    bg.updateHitbox();
    bg.screenCenter();
    golden.GoldenMainMenu.clearCache();
    golden.GoldenMainMenu.applyBackground(bg); // Golden Engine: Main Menu Editor background
    add(bg);
    var goldenLogo = golden.GoldenMainMenu.logo();
    if (goldenLogo != null) add(goldenLogo);
    // Golden Engine: Main Menu Editor images, sprites and overlays (behind the entries)
    goldenBackLayers = golden.GoldenMainMenu.layers(false);
    for (l in goldenBackLayers)
      add(l);

    add(camFollow);

    golden.GoldenMainMenu.applyFlash(magenta); // Golden Engine: Main Menu Editor flash picture
    magenta.scrollFactor.copyFrom(bg.scrollFactor);
    magenta.setGraphicSize(Std.int(bg.width));
    magenta.updateHitbox();
    magenta.x = bg.x;
    magenta.y = bg.y;
    magenta.visible = false;

    if (Preferences.flashingLights) add(magenta);

    menuItems = new MenuTypedList<AtlasMenuItem>();
    add(menuItems);
    // Golden Engine: Main Menu Editor layers set "in front of the entries"
    for (l in golden.GoldenMainMenu.layers(true))
      add(l);

    menuItems.onChange.add(onMenuItemChange);
    menuItems.onAcceptPress.add(_ ->
    {
      FlxFlicker.flicker(magenta, 1.1, 0.15, false, true);
      uiStateMachine.transition(Interacting);
    });

    menuItems.enabled = true;

    createMenuItem('storymode', 'mainmenu/storymode', () ->
    {
      FlxG.signals.preStateSwitch.addOnce(() ->
      {
        funkin.FunkinMemory.clearFreeplay();
        funkin.FunkinMemory.purgeCache();
      });
      startExitState(() -> new StoryMenuState());
    });

    createMenuItem('freeplay', 'mainmenu/freeplay', function()
    {
      persistentDraw = true;
      persistentUpdate = false;
      rememberedSelectedIndex = menuItems?.selectedIndex ?? 0;
      // Freeplay has its own custom transition
      FlxTransitionableState.skipNextTransIn = true;
      FlxTransitionableState.skipNextTransOut = true;

      // Since CUTOUT_WIDTH is static it might retain some old inccrect values so we update it before loading freeplay
      FreeplayState.CUTOUT_WIDTH = funkin.ui.FullScreenScaleMode.gameCutoutSize.x / 1.5;

      #if FEATURE_DEBUG_FUNCTIONS
      // Debug function: Hold SHIFT when selecting Freeplay to swap character without the char select menu
      var targetCharacter:Null<String> = FlxG.keys.pressed.SHIFT ? (FreeplayState.rememberedCharacterId == "pico" ? "bf" : "pico") : FreeplayState.rememberedCharacterId;
      #else
      var targetCharacter:Null<String> = FreeplayState.rememberedCharacterId;
      #end

      if (!hasUpgraded)
      {
        for (i in 0...upgradeSparkles.length)
        {
          upgradeSparkles.members[i].cancelSparkle();
        }
      }

      openSubState(new FreeplayState({
        character: targetCharacter
      }));
    });

    #if sys
    // Golden Engine: Mod Manager and Editors entries (see golden.ui.ModManagerState).
    createMenuItem('mods', 'mainmenu/mods', function()
    {
      startExitState(() -> new golden.ui.ModManagerState());
    });
    #if FEATURE_DEBUG_MENU
    createMenuItem('editors', 'mainmenu/editors', openEditors, true);
    #end
    #end

    if (hasUpgraded)
    {
      #if FEATURE_OPEN_URL
      // In order to prevent popup blockers from triggering,
      // we need to open the link as an immediate result of a keypress event,
      // so we can't wait for the flicker animation to complete.
      var hasPopupBlocker:Bool = #if web true #else false #end;
      createMenuItem('merch', 'mainmenu/merch', selectMerch, hasPopupBlocker);
      #end
    }
    else
    {
      add(upgradeSparkles);

      createMenuItem('upgrade', 'mainmenu/upgrade', function()
      {
        #if FEATURE_MOBILE_IAP
        InAppPurchasesUtil.purchase(InAppPurchasesUtil.UPGRADE_PRODUCT_ID, FlxG.resetState);
        uiStateMachine.transition(Idle);
        #end
      });
    }

    if (#if mobile ControlsHandler.usingExternalInputDevice #else true #end)
    {
      createMenuItem('options', 'mainmenu/options', function()
      {
        startExitState(() -> new funkin.ui.options.OptionsState());
      });
    }

    createMenuItem('credits', 'mainmenu/credits', function()
    {
      startExitState(() -> new funkin.ui.credits.CreditsState());
    });

    // Golden Engine: Main Menu Editor order/visibility and custom entries.
    applyGoldenMenuConfig();

    // Reset position of menu items.
    // Golden Engine: tighter spacing when the extra Mods/Editors entries are present (camera follows the selection).
    var goldenSpacing:Float = golden.GoldenMainMenu.config?.spacing ?? 0;
    final spacing:Float = goldenSpacing > 0 ? goldenSpacing : (menuItems.length > 5 ? 140 : 160);
    final goldenOffsetX:Float = golden.GoldenMainMenu.config?.offsetX ?? 0;
    final top:Float = (FlxG.height - (spacing * (menuItems.length - 1))) / 2;

    for (index => menuItem in menuItems)
    {
      menuItem.x = FlxG.width / 2 + goldenOffsetX;
      menuItem.y = top + spacing * index + (golden.GoldenMainMenu.config?.offsetY ?? 0.0); // Golden Engine: Item Move in the Main Menu Editor
      menuItem.scrollFactor.x = #if !mobile 0.0 #else 0.4 #end; // we want a lil scroll on mobile, for the cute gyro effect
      // This one affects how much the menu items move when you scroll between them.
      menuItem.scrollFactor.y = 0.4;

      golden.GoldenMainMenu.styleItem(menuItem, menuItem.name); // Golden Engine: moved/resized/recoloured in the Main Menu Editor

      if (index == 1) camFollow.setPosition(menuItem.getGraphicMidpoint().x, menuItem.getGraphicMidpoint().y);
    }

    // Golden Engine: Golden menu look (slanted buttons on a dark panel, options gear top-right).
    if (golden.ui.GoldenMenuTheme.enabled()) setupGoldenTheme();
    else
      logClassicItems();

    menuItems.selectItem(Std.int(Math.min(rememberedSelectedIndex, menuItems.length - 1)));

    if (!hasUpgraded)
    {
      // the upgrade item
      var targetItem = menuItems.members[2];
      for (_ in 0...8)
      {
        var sparkle:UpgradeSparkle = new UpgradeSparkle(targetItem.x - (targetItem.width / 2), targetItem.y - (targetItem.height / 2), targetItem.width,
          targetItem.height, FlxG.random.bool(80));
        upgradeSparkles.add(sparkle);

        sparkle.scrollFactor.x = 0.0;
        sparkle.scrollFactor.y = 0.4;
      }

      subStateClosed.add(_ ->
      {
        for (i in 0...upgradeSparkles.length)
        {
          upgradeSparkles.members[i].restartSparkle();
        }
      });
    }

    resetCamStuff();

    // reset camera when debug menu is closed
    subStateClosed.add(_ -> resetCamStuff(false));

    subStateOpened.add((sub:FlxSubState) ->
    {
      if (Std.isOfType(sub, FreeplayState))
      {
        FlxTimer.wait(0.5, () ->
        {
          magenta.visible = false;
        });
      }
    });

    // FlxG.camera.setScrollBounds(bg.x, bg.x + bg.width, bg.y, bg.y + bg.height * 1.2);

    #if mobile
    gyroPan = new FlxPoint();

    camFollow.y = bg.getGraphicMidpoint().y;

    // TODO: This is absolutely disgusting but what the hell sure, fix it later -Zack
    addBackButton(FlxG.width - 230, FlxG.height - 200, FlxColor.WHITE, goBack, 1.0);

    if (!ControlsHandler.usingExternalInputDevice)
    {
      addOptionsButton(35, FlxG.height - 210, goOptions);
    }

    backButton?.onConfirmStart.add(() ->
    {
      uiStateMachine.transition(Interacting);
      trace('BACK: Interact Start');
    });

    optionsButton?.onConfirmStart.add(() ->
    {
      uiStateMachine.transition(Interacting);
      trace('OPTIONS: Interact Start');
    });
    #end

    super.create();

    // This has to come AFTER!
    initLeftWatermarkText();
  }

  function initLeftWatermarkText():Void
  {
    if (leftWatermarkText == null) return;

    leftWatermarkText.text = golden.GoldenVersion.label(); // Golden Engine: engine + FNF version

    #if FEATURE_NEWGROUNDS
    if (NewgroundsClient.instance.isLoggedIn())
    {
      leftWatermarkText.text += ' | Newgrounds: Logged in as ${NewgroundsClient.instance.user?.name}';
    }
    #end
  }

  function playMenuMusic():Void
  {
    FunkinSound.playMusic('freakyMenu', {
      overrideExisting: true,
      restartTrack: false,
      // Continue playing this music between states, until a different music track gets played.
      persist: true
    });
  }

  function resetCamStuff(snap:Bool = true):Void
  {
    if (goldenTheme)
    {
      goldenFixedCamera();
      return;
    }
    FlxG.camera.follow(camFollow, null, 0.06);

    if (snap) FlxG.camera.snapToTarget();
  }

  function createMenuItem(name:String, atlas:String, callback:Void->Void, fireInstantly:Bool = false):Void
  {
    if (menuItems == null) return;

    var item:AtlasMenuItem = new AtlasMenuItem(name, Paths.getSparrowAtlas(atlas), callback);
    item.fireInstantly = fireInstantly;
    item.ID = menuItems.length;
    item.scrollFactor.set();

    // Set the offset of the item so the sprite is centered on the origin.
    item.centered = true;
    item.changeAnim('idle');
    menuItems.addItem(name, item);
  }

  var goldenTheme:Bool = false;
  var goldenSelectSource:String = 'keyboard';
  var goldenIntro:Null<Void->Void> = null;

  /**
   * Golden Engine: the Golden menu look (see golden.ui.GoldenMenuTheme). The FNF entries keep working
   * exactly as before (same callbacks, keyboard and mouse); only their pictures and places change.
   * Options becomes the gear in the top-right corner (still reachable with the arrow keys); entries that
   * are not in the design (credits, merch) are hidden unless the Main Menu Editor lists them as visible.
   */
  @:nullSafety(Off)
  function goldenFixedCamera():Void
  {
    // Golden look: a fixed screen, nothing scrolls
    FlxG.camera.follow(null);
    FlxG.camera.scroll.set();
  }

  @:nullSafety(Off)
  function setupGoldenTheme():Void
  {
    if (menuItems == null) return;
    goldenTheme = true;
    var T = golden.ui.GoldenMenuTheme;
    var c:Dynamic = golden.GoldenMainMenu.config;
    var listed:Array<Dynamic> = c?.items ?? [];
    for (m in menuItems.members.copy())
    {
      if (m == null) continue;
      var shownByEditor = listed.exists(o -> o.id == m.name && o.visible != false);
      if (m.name == 'options' || T.DEFAULT_VISIBLE.contains(m.name) || m.name.startsWith('golden-custom') || shownByEditor) continue;
      @:privateAccess menuItems.byName.remove(m.name);
      menuItems.remove(m, true);
      m.kill();
    }
    // design order (Story Mode, Freeplay, Editor, Mods) unless the Main Menu Editor set an order
    if (listed.length == 0)
    {
      var ordered = menuItems.members.copy();
      ordered.sort((a, b) ->
      {
        var ia = a == null ? 99 : T.DEFAULT_VISIBLE.indexOf(a.name), ib = b == null ? 99 : T.DEFAULT_VISIBLE.indexOf(b.name);
        return (ia < 0 ? 50 : ia) - (ib < 0 ? 50 : ib);
      });
      for (m in menuItems.members.copy())
        menuItems.remove(m, true);
      for (m in ordered)
        if (m != null) menuItems.add(m);
    }
    // options last in the list, so Down from the last button reaches the gear
    var opt = menuItems.members.find(m -> m != null && m.name == 'options');
    if (opt != null)
    {
      menuItems.remove(opt, true);
      menuItems.add(opt);
    }
    var idx = 0;
    for (m in menuItems.members)
      if (m != null) m.ID = idx++;

    // scene: built by golden.ui.GoldenMenuScene from data/golden/mainmenu.json, the SAME builder the Main
    // Menu Editor uses for its preview (one menu system). Layers go behind the buttons, in the saved order.
    var built = golden.ui.GoldenMenuScene.build(c);
    if (bg != null)
    {
      remove(bg, true);
      bg.destroy();
    }
    bg = built.sprites.get('background');
    magenta.visible = false;
    magenta.alpha = 0;
    var behind = members.indexOf(menuItems);
    for (o in built.ordered)
      insert(behind++, o.obj);
    // Main Menu Editor layers behind the entries go above the scene; a custom flash picture flashes over them
    for (l in goldenBackLayers)
    {
      remove(l, true);
      insert(members.indexOf(menuItems), l);
    }
    if (golden.GoldenMainMenu.flashKey() != null && members.contains(magenta))
    {
      magenta.setGraphicSize(FlxG.width, FlxG.height);
      magenta.updateHitbox();
      magenta.setPosition(0, 0);
      magenta.scrollFactor.set();
      magenta.alpha = 1;
      remove(magenta, true);
      insert(members.indexOf(menuItems), magenta);
    }
    var scene:Array<FlxSprite> = [for (id in ['background', 'bench']) if (built.sprites.exists(id)) built.sprites.get(id)];
    var benchSprite:Null<FlxSprite> = built.sprites.get('bench');
    var panel = built.sprites.get('panel');
    var logoGear:Null<FlxSprite> = built.sprites.get('logoGear');
    var logo = built.sprites.get('logo');
    var bgKey:Null<String> = built.bgPicture ? 'picture' : null;
    var benchKey:Null<String> = built.benchPicture ? 'picture' : null;
    var logoKey:Null<String> = built.logoPicture ? 'picture' : null;
    var lightLayers = built.lightLayers;

    // buttons
    var buttons:Array<FlxSprite> = [];
    var row = 0;
    var gear:Null<FlxSprite> = null;
    for (m in menuItems.members)
    {
      if (m == null) continue;
      if (m.name == 'options')
      {
        var gp = golden.ui.GoldenMenuScene.gearPlace(c);
        retheme(m, golden.ui.GoldenMenuScene.gearFrames(gp.size));
        m.setPosition(gp.x, gp.y);
        gear = m;
        continue;
      }
      var st = golden.GoldenMainMenu.styleFor(m.name);
      retheme(m, T.buttonFrames(m.name, golden.ui.GoldenMenuScene.buttonLabel(c, m.name)));
      var bo = golden.ui.GoldenMenuScene.buttonOrigin(c);
      m.setPosition(bo.x, bo.y + T.BUTTON_STEP * row);
      if (st != null)
      {
        m.x += st.dx ?? 0.0;
        m.y += st.dy ?? 0.0;
      }
      buttons.push(m);
      row++;
    }
    // where each entry ends up (after the intro), for automated tests that click by name
    for (m in menuItems.members)
      if (m != null) golden.editor.EditorUI.mapLog('menu:${m.name}', m.x, m.y, m.width, m.height);
    trace('[GOLDEN] Golden main menu: ${buttons.length} buttons (' + [for (b in buttons) cast(b, AtlasMenuItem).name].join(', ') + ')'
      + ', gear ${gear != null}, background ${bgKey != null ? "picture" : "drawn glow (no background.png yet)"}, bench ${benchKey != null}, logo ${logoKey != null ? "picture" : "lettering"}'
      + ', logo gear ${logoGear != null}, light layers $lightLayers (combined into the background)');
    resetCamStuff();
    // the intro starts on the first frame that is actually shown (after loading), so none of it is skipped
    var longIntro = golden.ui.GoldenMenuTheme.fromTitle;
    golden.ui.GoldenMenuTheme.fromTitle = false;
    var parts:golden.ui.GoldenMenuTheme.IntroParts = {
      bg: bg,
      layers: scene.filter(sp -> sp != bg && sp != benchSprite),
      bench: benchSprite,
      panel: panel,
      logoGear: logoGear,
      logo: logo,
      buttons: buttons,
      gear: gear
    };
    golden.ui.GoldenMenuTheme.prepareIntro(parts);
    goldenIntro = () -> golden.ui.GoldenMenuTheme.playIntro(parts, longIntro);
  }

  @:nullSafety(Off)
  function retheme(m:AtlasMenuItem, frames:flixel.graphics.frames.FlxAtlasFrames):Void
  {
    m.frames = frames;
    m.animation.addByPrefix('idle', '${m.name} idle', 24);
    m.animation.addByPrefix('selected', '${m.name} selected', 24);
    m.centered = false;
    m.scale.set(1, 1);
    m.color = FlxColor.WHITE;
    m.changeAnim('idle');
    m.updateHitbox();
    m.offset.set();
    m.scrollFactor.set();
  }

  /** Golden Engine: apply data/golden/mainmenu.json (order, visibility, custom entries). */
  function applyGoldenMenuConfig():Void
  {
    var c:Dynamic = golden.GoldenMainMenu.config;
    if (c == null || menuItems == null) return;
    var customs:Array<Dynamic> = c.custom ?? [];
    for (i in 0...customs.length)
    {
      var e = customs[i];
      var name = 'golden-custom$i';
      var atlas:String = e.atlas ?? '';
      var frames = atlas != '' && Assets.exists(Paths.file('images/$atlas.xml')) ? Paths.getSparrowAtlas(atlas) : golden.GoldenMainMenu.labelFrames(name, Std.string(e.label ?? 'ENTRY'), e.textColor, e.selectedColor, e.outlineColor);
      var item = new AtlasMenuItem(name, frames, golden.GoldenMainMenu.actionFor(e.action));
      item.scrollFactor.set();
      item.centered = true;
      item.changeAnim('idle');
      menuItems.addItem(name, item);
    }
    var order:Array<Dynamic> = c.items ?? [];
    if (order.length > 0)
    {
      var all = menuItems.members.copy();
      var sorted:Array<AtlasMenuItem> = [];
      for (o in order)
      {
        var it:Null<AtlasMenuItem> = all.find(m -> m != null && m.name == o.id);
        if (it == null) continue;
        all.remove(it);
        if (o.visible == false)
        {
          @:privateAccess menuItems.byName.remove(o.id);
          it.kill();
          continue;
        }
        sorted.push(it);
      }
      for (rest in all)
        if (rest != null) sorted.push(rest); // entries not listed keep their place at the end
      for (m in menuItems.members.copy())
        menuItems.remove(m, true);
      var idx = 0;
      for (it in sorted)
      {
        if (it == null) continue;
        it.ID = idx++;
        menuItems.add(it);
      }
    }
    trace('[GOLDEN] Main menu entries: ' + [for (m in menuItems.members) m.name].join(', '));
  }

  var buttonGrp:Array<FlxSprite> = [];

  function createMenuButtion(name:String, atlas:String, callback:Void->Void):Void
  {
    var item:FunkinButton = new FunkinButton(Math.round(FlxG.width * 0.8), Math.round(FlxG.height * 0.7));
    item.makeGraphic(250, 250, FlxColor.BLUE);
    item.onDown.add(callback);
    buttonGrp.push(item);
  }

  override function closeSubState():Void
  {
    magenta.visible = false;

    // when we are in Transition (fade in on new FlxState) we don't really care about substate closing
    // this fixes issue when Entering w/ fade -> interacting -> fade ends, so it transitions to Idle on our substate end here
    if (!(subState is flixel.addons.transition.Transition))
    {
      uiStateMachine.transition(Idle);

      #if FEATURE_TOUCH_CONTROLS
      // we want to reset our backButton + optionsButton if we are returning to the main menu from a substate like freeplay
      // however, we dont want to trigger these resets if we are entering the state

      backButton?.animation.play('idle');
      backButton?.resetCallbacks();

      optionsButton?.animation.play('idle');
      optionsButton?.resetCallbacks();
      #end
    }

    super.closeSubState();
  }

  function onMenuItemChange(selected:MenuListItem)
  {
    // Golden Engine: every selection change, with what caused it (tests and bug reports read this)
    trace('[GOLDEN] Main menu selection -> ${selected.name} (at ${FlxG.game.ticks} ms, by ${goldenSelectSource})');
    goldenSelectSource = 'keyboard';
    if (#if mobile ControlsHandler.usingExternalInputDevice #else true #end) camFollow.setPosition(selected.getGraphicMidpoint().x,
      selected.getGraphicMidpoint().y);
  }

  #if FEATURE_OPEN_URL
  function selectDonate()
  {
    WindowUtil.openURL(Constants.URL_ITCH);
  }

  function selectMerch()
  {
    Referral.doMerchReferral();
    uiStateMachine.transition(Idle);
  }
  #end

  public function openPrompt(prompt:Prompt, onClose:Void->Void):Void
  {
    uiStateMachine.transition(Interacting);
    persistentUpdate = false;

    prompt.closeCallback = function()
    {
      // in our closeSubstate override, we set the uiStateMachine, so no need to set here
      if (onClose != null) onClose();
    }

    openSubState(prompt);
  }

  function startExitState(state:NextState):Void
  {
    if (menuItems == null) return;

    uiStateMachine.transition(Exiting); // Start fade out
    rememberedSelectedIndex = menuItems.selectedIndex;

    // the fadeout duration for the initial alpha tweens, not the screen wipe fadeout!
    var fadeOutDuration:Float = 0.4;
    menuItems.forEach(item ->
    {
      if (rememberedSelectedIndex != item.ID) FlxTween.tween(item, {alpha: 0}, fadeOutDuration, {ease: FlxEase.quadOut});
      else
        item.visible = false;
    });

    #if mobile
    if (optionsButton != null) FlxTween.tween(optionsButton, {alpha: 0}, fadeOutDuration, {ease: FlxEase.quadOut});
    if (backButton != null) FlxTween.tween(backButton, {alpha: 0}, fadeOutDuration, {ease: FlxEase.quadOut});
    #end

    FlxTimer.wait(fadeOutDuration, () ->
    {
      trace('Exiting MainMenuState...');
      FlxG.switchState(state);
    });
  }

  var classicLoggedScroll:Float = -99999;

  /**
   * Golden Engine: classic layout — where each entry is ON SCREEN (the camera scrolls with the selection, so
   * the entries' world positions are not where they are drawn). Logged again whenever the camera has moved,
   * for tests that click entries by name.
   */
  function logClassicItems():Void
  {
    if (golden.ui.GoldenMenuTheme.enabled() || !golden.editor.EditorUI.uiMapOn()) return;
    var items = menuItems;
    if (items == null) return;
    var sy = FlxG.camera.scroll.y;
    if (Math.abs(sy - classicLoggedScroll) < 2) return;
    classicLoggedScroll = sy;
    for (m in items.members)
      if (m != null)
      {
        var r = m.getScreenBounds(null, FlxG.camera);
        golden.editor.EditorUI.mapLog('menu:${m.name}', r.x, r.y, r.width, r.height);
      }
  }

  override function update(elapsed:Float):Void
  {
    if (menuItems != null) logClassicItems();
    if (goldenIntro != null)
    {
      var start = goldenIntro;
      goldenIntro = null;
      start();
    }
    super.update(elapsed);

    Conductor.instance.update();

    #if mobile
    if (gyroPan != null && bg != null && !ControlsHandler.usingExternalInputDevice)
    {
      gyroPan.add(FlxG.gyroscope.pitch * -1.25, FlxG.gyroscope.roll * -1.25);

      // our pseudo damping
      gyroPan.x = MathUtil.smoothLerpPrecision(gyroPan.x, 0, elapsed, 2.5);
      gyroPan.y = MathUtil.smoothLerpPrecision(gyroPan.y, 0, elapsed, 2.5);

      // how far away from bg mid do we want to pan via gyroPan
      camFollow.x = bg.getGraphicMidpoint().x - gyroPan.x;
      camFollow.y = bg.getGraphicMidpoint().y - gyroPan.y;
    }
    #end

    if ((FlxG.sound.music?.volume ?? 1.0) < 0.8)
    {
      FlxG.sound.music.volume += 0.5 * elapsed;
    }
    handleInputs();

    if (menuItems != null) menuItems.busy = !canInteract;

    #if mobile
    if (optionsButton != null)
    {
      optionsButton.active = canInteract || optionsButton.confirming;
      optionsButton.enabled = optionsButton.active;
    }
    if (backButton != null)
    {
      backButton.active = canInteract || backButton.confirming;
      backButton.enabled = backButton.active;
    }
    #end
  }

  function handleInputs():Void
  {
    if (!canInteract) return;

    #if FEATURE_DEBUG_MENU
    // Open the debug menu, defaults to ` / ~
    // This includes stuff like the Chart Editor, so it should be present on all builds.
    if (controls.DEBUG_MENU)
    {
      persistentUpdate = false;
      uiStateMachine.transition(Interacting);

      // Cancel the currently flickering menu item because it's about to call a state switch
      if (menuItems != null && menuItems.busy) menuItems.cancelAccept();

      FlxG.state.openSubState(new DebugMenuSubState());
    }
    #end

    #if FEATURE_DEBUG_FUNCTIONS
    // Ctrl+Alt+Shift+P = Character Unlock screen
    // Ctrl+Alt+Shift+W = Meet requirements for Pico Unlock
    // Ctrl+Alt+Shift+M = Revoke requirements for Pico Unlock
    // Ctrl+Alt+Shift+R = Score/Rank conflict test
    // Ctrl+Alt+Shift+N = Mark all characters as not seen
    // Ctrl+Alt+Shift+E = Dump save data
    // Ctrl+Alt+Shift+L = Force crash and create a log dump

    if (InputUtil.allPressedWithDebounce([CONTROL, ALT, SHIFT, P]))
    {
      FlxG.switchState(() -> new funkin.ui.charSelect.CharacterUnlockState('pico'));
    }

    if (InputUtil.allPressedWithDebounce([CONTROL, ALT, SHIFT, W]))
    {
      FunkinSound.playOnce(Paths.sound('confirmMenu'));
      // Give the user a score of 1 point on Weekend 1 story mode (Easy difficulty).
      // This makes the level count as cleared and displays the songs in Freeplay.
      funkin.save.Save.instance.setLevelScore('weekend1', 'easy', {
        score: 1,
        tallies: {
          sick: 0,
          good: 0,
          bad: 0,
          shit: 0,
          missed: 0,
          combo: 0,
          maxCombo: 0,
          totalNotesHit: 0,
          totalNotes: 0,
        }
      });
    }

    if (InputUtil.allPressedWithDebounce([CONTROL, ALT, SHIFT, M]))
    {
      FunkinSound.playOnce(Paths.sound('confirmMenu'));
      // Give the user a score of 0 points on Weekend 1 story mode (all difficulties).
      // This makes the level count as uncleared and no longer displays the songs in Freeplay.
      for (diff in ['easy', 'normal', 'hard'])
      {
        funkin.save.Save.instance.setLevelScore('weekend1', diff, {
          score: 0,
          tallies: {
            sick: 0,
            good: 0,
            bad: 0,
            shit: 0,
            missed: 0,
            combo: 0,
            maxCombo: 0,
            totalNotesHit: 0,
            totalNotes: 0,
          }
        });
      }
    }

    if (InputUtil.allPressedWithDebounce([CONTROL, ALT, SHIFT, R]))
    {
      // Give the user a hypothetical overridden score,
      // and see if we can maintain that golden P rank.
      funkin.save.Save.instance.setSongScore('tutorial', 'easy', {
        score: 1234567,
        tallies: {
          sick: 0,
          good: 0,
          bad: 0,
          shit: 1,
          missed: 0,
          combo: 0,
          maxCombo: 0,
          totalNotesHit: 1,
          totalNotes: 10,
        }
      });
    }

    if (InputUtil.allPressedWithDebounce([CONTROL, ALT, SHIFT, N]))
    {
      @:privateAccess
      {
        funkin.save.Save.instance.data.unlocks.charactersSeen = ["bf"];
        funkin.save.Save.instance.oldChar.value = false;
      }
    }

    if (InputUtil.allPressedWithDebounce([CONTROL, ALT, SHIFT, E]))
    {
      funkin.save.Save.instance.debug_dumpSaveJsonSave();
    }
    #end

    if (controls.BACK_P) goBack();

    #if !mobile
    handleMouse(); // Golden Engine
    #end
  }

  #if !mobile
  /**
   * Golden Engine: desktop mouse navigation. Moving the mouse shows the cursor; hovering an entry
   * selects it, clicking the selected entry accepts it, the wheel moves the selection.
   * Keyboard and controller navigation are unchanged.
   */
  var goldenMouseX:Int = -1;
  var goldenMouseY:Int = -1;

  function handleMouse():Void
  {
    // Flixel's justMoved also fires when the CAMERA moves (it compares world positions); the classic menu's
    // camera follows the selection, so hovering one entry would select the next one under the pointer, and
    // so on. Only a real pointer movement on screen counts.
    var moved = goldenMouseX >= 0 && (FlxG.mouse.gameX != goldenMouseX || FlxG.mouse.gameY != goldenMouseY);
    goldenMouseX = FlxG.mouse.gameX;
    goldenMouseY = FlxG.mouse.gameY;
    if (FlxG.mouse.justReleased && golden.editor.EditorUI.uiMapOn())
      trace('[GOLDEN] Main menu: mouse click at ${FlxG.mouse.viewX},${FlxG.mouse.viewY} (visible ${FlxG.mouse.visible}, busy ${menuItems?.busy}, can interact ${canInteract})');
    if (menuItems == null || menuItems.busy || !canInteract) return;
    if (moved) FlxG.mouse.visible = true;
    if (!FlxG.mouse.visible) return;
    if (FlxG.mouse.wheel != 0)
    {
      var next = (menuItems.selectedIndex - FlxG.mouse.wheel + menuItems.length) % menuItems.length;
      goldenSelectSource = 'mouse wheel';
      menuItems.selectItem(next);
      FunkinSound.playOnce(Paths.sound('scrollMenu'), 0.4);
      return;
    }
    for (i in 0...menuItems.length)
    {
      var item = menuItems.members[i];
      if (item == null || !item.visible || !item.available) continue;
      // classic layout: where the entry is DRAWN (FNF centres menu pictures with an offset, so the plain hit
      // box is half an entry off to the bottom-right). The Golden look sizes its hit boxes to its buttons.
      var over = golden.ui.GoldenMenuTheme.enabled() ? FlxG.mouse.overlaps(item, FlxG.camera) : item.getScreenBounds(null, FlxG.camera)
        .containsXY(FlxG.mouse.viewX, FlxG.mouse.viewY);
      if (!over) continue;
      if (i != menuItems.selectedIndex && moved)
      {
        goldenSelectSource = 'mouse hover at ${FlxG.mouse.viewX},${FlxG.mouse.viewY}';
        menuItems.selectItem(i);
        FunkinSound.playOnce(Paths.sound('scrollMenu'), 0.4);
      }
      else if (i == menuItems.selectedIndex && FlxG.mouse.justReleased)
      {
        menuItems.accept();
      }
      break;
    }
  }
  #end

  #if FEATURE_DEBUG_MENU
  /**
   * Golden Engine: the Editors entry. Editors are part of Developer Mode; if it is off, ask to turn it on
   * (the choice is saved), so the entry is never a dead button.
   */
  function openEditors():Void
  {
    var open = function()
    {
      persistentUpdate = false;
      // Golden Engine: remember the entry like the other ways out of the menu do (startExitState), so
      // coming back from the Editors hub keeps "Editor" selected instead of the previous entry.
      rememberedSelectedIndex = menuItems?.selectedIndex ?? 0;
      uiStateMachine.transition(Interacting);
      // Golden Engine: the Editors hub (Golden + FNF editors). The upstream debug menu stays on ` (backquote).
      FlxG.switchState(() -> new golden.editor.EditorHubState());
    };
    if (golden.GoldenSettings.developerMode)
    {
      open();
      return;
    }
    uiStateMachine.transition(Interacting);
    persistentUpdate = false;
    openSubState(new golden.ui.GoldenDialogs.GoldenConfirmSubState('The editors are part of Developer Mode.\n\nTurn Developer Mode on now? (You can turn it off in Options > Golden Engine.)',
      function()
      {
        golden.GoldenSettings.developerMode = true;
        FlxTimer.wait(0.05, open);
      }));
  }
  #end

  function goOptions():Void
  {
    trace("OPTIONS: Interact complete.");
    startExitState(() -> new funkin.ui.options.OptionsState());
  }

  function goBack():Void
  {
    uiStateMachine.transition(Exiting);
    rememberedSelectedIndex = menuItems?.selectedIndex ?? 0;
    FunkinSound.playOnce(Paths.sound('cancelMenu'));

    FlxG.switchState(() -> new TitleState());
  }
}
