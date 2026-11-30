package golden.ui;

#if FEATURE_HAXEUI
import haxe.ui.themes.ThemeManager;

/**
 * Golden Engine look for FNF's HaxeUI screens (Chart Editor menubar, menus, toolboxes, dialogs, playbar,
 * and FNF's classic debug editors): HaxeUI's 'dark' theme with Golden colours — dark purple surfaces, purple
 * controls, a purple gradient menubar and gold (#F5C542) for selection — after the Codename Engine chart editor
 * look the user chose (2026-11-29). Only theme colours change; no component, layout or behaviour changes.
 *
 * Called once at startup, right after `Toolkit.theme = 'dark'` (Main.hx).
 */
class GoldenHaxeUITheme
{
  static final VARS:Map<String, String> = [
    'normal-background-color-start' => '#3a2a52',
    'normal-background-color-end' => '#2e2142',
    'normal-border-color' => '#160e20',
    'normal-text-color' => '#e6e0f0',
    'hover-background-color-start' => '#4e3870',
    'hover-background-color-end' => '#402d5e',
    'hover-text-color' => '#ffffff',
    'hover-border-color' => '#160e20',
    'down-background-color-start' => '#2a1d3d',
    'down-background-color-end' => '#22172f',
    'down-text-color' => '#f5c542',
    'down-border-color' => '#160e20',
    'disabled-background-color-start' => '#2a2433',
    'disabled-background-color-end' => '#241e2c',
    'disabled-text-color' => '#6a6275',
    'disabled-border-color' => '#1a1422',
    'selection-background-color' => '#f5c542',
    'selection-text-color' => '#1a1024',
    'selection-background-color-hover' => '#6b5216',
    'accent-color' => '#7a52b5',
    'accent-color-darker' => '#5e3c91',
    'accent-color-lighter' => '#4c3670',
    'accent-gradient-start' => '#7a52b5',
    'accent-gradient-end' => '#5e3c91',
    'default-background-color' => '#1b1424',
    'secondary-background-color' => '#2a1f38',
    'tertiary-background-color' => '#221a2e',
    'solid-background-color' => '#2a1f38',
    'solid-background-color-alt' => '#1e1729',
    'solid-background-color-hover' => '#34264a',
    'solid-background-color-down' => '#22182f',
    'solid-background-color-disabled' => '#241d2e',
    'lighter-text-color' => '#9a8fb0',
    'modal-background-color' => '#0d0a12',
    'scrollbar-background-color' => '#1b1424',
    'scrollbar-button-color' => '#4c3670',
    'contrast-background-color' => '#e6e0f0',
    'dialog-title-color' => '#f5c542',
    'tooltip-background-color' => '#2a1f38'
  ];

  /** Extra rules on top of the theme (CSS is global in HaxeUI; `#menubar` is the Chart Editor's menubar). */
  static final CSS:String = '
    #menubar {
      background-color: #6a45a6;
      background-color-end: #3b2163;
      background-gradient-style: vertical;
      border-bottom-width: 1px;
      border-bottom-color: #f5c542;
      filter: none;
    }
    #menubar .menubar-button, #menubar .menubar-button-no-children {
      background-opacity: 0;
      color: #ffffff;
    }
    #menubar .menubar-button:hover, #menubar .menubar-button-no-children:hover {
      background-opacity: 1;
      background-color: #8a63c5;
      color: #ffffff;
    }
    #menubar .menubar-button:down {
      background-opacity: 1;
      background-color: #2a1d3d;
      color: #f5c542;
    }
    #menubar .label { color: #ffffff; }
    .link { color: #c9a9ff; }
    .link:hover { color: #f5c542; }
    .link:down { color: #e0b830; }
    .goldenLaneLabel, .goldenLaneLabel:hover, .goldenLaneLabel:down {
      background-color: none;
      background-opacity: 0;
      border: none;
      color: #ffffff;
      filter: none;
    }
    .goldenLaneLabel:hover { color: #f5c542; }
    .goldenSnapCurrent {
      background-color: #f5c542;
      color: #1a1024;
      border: 1px solid #1a1024;
    }
  ';

  static var applied:Bool = false;

  public static function apply():Void
  {
    if (applied) return;
    applied = true;
    var name = haxe.ui.Toolkit.theme;
    for (k => v in VARS)
      ThemeManager.instance.setThemeVar(name, k, v);
    ThemeManager.instance.applyTheme(name);
    ThemeManager.instance.addStyleString(CSS);
    trace('[GOLDEN] HaxeUI theme: Golden colours on "$name"');
  }
}
#end
