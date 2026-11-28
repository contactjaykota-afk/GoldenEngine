package golden.editor.stage;

import funkin.data.stage.StageData;
import funkin.play.stage.Stage;

/**
 * Golden Engine — a real FNF Stage built from in-memory stage data (the Stage Editor's document), so the
 * editor preview uses exactly the same prop/character placement code as gameplay.
 *
 * FNF's Stage loads its data through a static registry lookup in the constructor, so the preview is
 * constructed with an existing stage id and its data is then replaced before the stage is built.
 */
class GoldenPreviewStage extends Stage
{
  public function new(id:String, data:StageData)
  {
    super('mainStage');
    // `id` and `_data` are final in the registry entry; they are plain fields at runtime.
    Reflect.setField(this, 'id', id);
    Reflect.setField(this, '_data', data);
  }
}
