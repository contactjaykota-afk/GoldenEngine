package golden;

/**
 * Golden Engine — dialogue made in the Dialogue Editor that plays before a song.
 *
 * `data/golden/songdialogue.json` (in a mod):
 *
 *   { "bopeebo": { "conversation": "my-intro", "storyOnly": false } }
 *
 * PlayState starts the conversation (FNF's own data/dialogue/conversations/<id>.json, played by
 * funkin.play.cutscene.dialogue.Conversation) instead of the countdown; the countdown starts when the
 * dialogue ends, exactly as with the week 6 song scripts. Songs without an entry are unchanged.
 */
class GoldenDialogue
{
  static var cache:Null<Dynamic> = null;

  public static function clearCache():Void
    cache = null;

  /** Every song → conversation link (empty object when there is no file). */
  public static function links():Dynamic
  {
    if (cache != null) return cache;
    cache = {};
    var p = Paths.json('golden/songdialogue');
    if (Assets.exists(p))
    {
      try
        cache = haxe.Json.parse(Assets.getText(p))
      catch (e:Dynamic)
        trace('[GOLDEN] Invalid $p: $e');
    }
    return cache;
  }

  /** The conversation to play before this song, or null. `variation` "default" uses the song id alone. */
  public static function forSong(songId:Null<String>, ?variation:String, storyMode:Bool = false):Null<String>
  {
    if (songId == null) return null;
    var l = links();
    var e:Dynamic = null;
    if (variation != null && variation != '' && variation != 'default') e = Reflect.field(l, '$songId-$variation');
    if (e == null) e = Reflect.field(l, songId);
    if (e == null) return null;
    var id:String = e.conversation ?? '';
    if (id == '') return null;
    if (e.storyOnly == true && !storyMode) return null;
    if (!funkin.data.dialogue.ConversationRegistry.instance.hasEntry(id))
    {
      trace('[GOLDEN] Song "$songId": dialogue "$id" not found');
      return null;
    }
    return id;
  }
}
