import { describe, it, expect } from '@ohos/hypium';
import { Bounds, EditorDraft, ItemKind, PlacedItem } from '../../../main/ets/model/DesignTypes';
import { DesignData } from '../../../main/ets/model/DesignData';
import { DesignCodec } from '../../../main/ets/service/DesignCodec';
import { ItemHistory } from '../../../main/ets/service/ItemHistory';
import { LayoutEngine } from '../../../main/ets/service/LayoutEngine';

function planDorm() {
  return DesignData.PLANS[0];
}

function kindOf(id: string): ItemKind {
  let kind = DesignData.kind(id);
  if (kind === undefined) {
    return DesignData.KINDS[0];
  }
  return kind;
}

function makeItem(id: string, kindId: string, x: number, y: number, scale: number = 1): PlacedItem {
  let item = PlacedItem.create(id, kindOf(kindId), x, y);
  item.scale = scale;
  return item;
}

export default function layoutEngineTest() {
  describe('LayoutEngine', () => {
    it('T01_normal_overlap_detected', 0, () => {
      let plan = planDorm();
      let a = makeItem('A', 'desk', 1.2, 1.2);
      let b = makeItem('B', 'chair', 1.5, 1.2);
      let overlaps = LayoutEngine.overlaps([a, b]);
      expect(overlaps.length).assertEqual(1);
      expect(overlaps[0].aId).assertEqual('A');
      expect(overlaps[0].bId).assertEqual('B');
      expect(overlaps[0].area > 0).assertTrue();
      expect(LayoutEngine.outOfBounds(plan, [a, b]).length).assertEqual(0);
    });

    it('T02_boundary_touching_edges_not_overlap', 0, () => {
      let a = makeItem('A', 'chair', 1.0, 1.0);
      let b = makeItem('B', 'chair', 1.5, 1.0);
      expect(LayoutEngine.overlaps([a, b]).length).assertEqual(0);
      let c = makeItem('C', 'chair', 1.5, 1.5);
      expect(LayoutEngine.overlaps([a, c]).length).assertEqual(0);
    });

    it('T03_boundary_overlap_below_epsilon_ignored', 0, () => {
      let a = makeItem('A', 'chair', 1.0, 1.0);
      let b = makeItem('B', 'chair', 1.49, 1.0);
      expect(LayoutEngine.overlaps([a, b]).length).assertEqual(0);
      let c = makeItem('C', 'chair', 1.47, 1.0);
      expect(LayoutEngine.overlaps([a, c]).length).assertEqual(1);
    });

    it('T04_normal_seed_schemes_are_valid', 0, () => {
      let schemes = DesignData.seedSchemes(1000000);
      expect(schemes.length).assertEqual(3);
      for (let i = 0; i < schemes.length; i++) {
        let scheme = schemes[i];
        let plan = DesignData.plan(scheme.planId);
        expect(plan !== undefined).assertTrue();
        if (plan !== undefined) {
          expect(LayoutEngine.outOfBounds(plan, scheme.items).length).assertEqual(0);
          expect(LayoutEngine.overlaps(scheme.items).length).assertEqual(0);
        }
      }
    });

    it('T05_normal_hit_test_returns_topmost', 0, () => {
      let a = makeItem('A', 'desk', 1.5, 1.5);
      let b = makeItem('B', 'chair', 1.5, 1.5);
      expect(LayoutEngine.hitTest([a, b], 1.5, 1.5)).assertEqual('B');
      expect(LayoutEngine.hitTest([a, b], 0.2, 0.2)).assertEqual('');
    });

    it('T06_normal_find_placement_avoids_existing', 0, () => {
      let plan = planDorm();
      let bed = makeItem('BED', 'bed', 0.75, 1.15);
      let placed = LayoutEngine.findPlacement(plan, [bed], 0.5, 0.5);
      expect(placed.clamped).assertFalse();
      let chair = PlacedItem.create('NEW', kindOf('chair'), placed.x, placed.y);
      expect(LayoutEngine.outOfBounds(plan, [bed, chair]).length).assertEqual(0);
      expect(LayoutEngine.overlaps([bed, chair]).length).assertEqual(0);
    });

    it('T07_boundary_find_placement_when_full_falls_back_center', 0, () => {
      let plan = planDorm();
      let placed = LayoutEngine.findPlacement(plan, [], 5.0, 5.0);
      expect(placed.clamped).assertTrue();
      expect(placed.x).assertEqual(plan.width / 2);
      expect(placed.y).assertEqual(plan.height / 2);
    });

    it('T08_normal_clamp_center_inside_no_clamp', 0, () => {
      let plan = planDorm();
      let desk = makeItem('D', 'desk', 1.0, 1.0);
      let result = LayoutEngine.clampCenter(plan, desk, 1.2, 1.2);
      expect(result.clamped).assertFalse();
      expect(result.x).assertEqual(1.2);
      expect(result.y).assertEqual(1.2);
    });

    it('T09_boundary_clamp_center_to_edges', 0, () => {
      let plan = planDorm();
      let desk = makeItem('D', 'desk', 1.0, 1.0);
      let result = LayoutEngine.clampCenter(plan, desk, 99, -5);
      expect(result.clamped).assertTrue();
      expect(result.x).assertEqual(plan.width - 0.6);
      expect(result.y).assertEqual(0.3);
      expect(LayoutEngine.insidePlan(plan, Bounds.create(result.x - 0.6, result.y - 0.3, 1.2, 0.6))).assertTrue();
    });

    it('T10_normal_scale_clamp_allows_intended', 0, () => {
      let plan = planDorm();
      let desk = makeItem('D', 'desk', 2.0, 2.0);
      let result = LayoutEngine.clampScale(plan, desk, 1.2);
      expect(result.clamped).assertFalse();
      expect(result.scale).assertEqual(1.2);
    });

    it('T11_boundary_scale_clamp_upper', 0, () => {
      let plan = planDorm();
      let bed = makeItem('B', 'bed', 1.0, 1.0);
      let result = LayoutEngine.clampScale(plan, bed, 2.0);
      expect(result.clamped).assertTrue();
      expect(result.scale).assertEqual(1.0);
    });

    it('T12_boundary_scale_clamp_lower', 0, () => {
      let plan = planDorm();
      let bed = makeItem('B', 'bed', 2.0, 2.0);
      let result = LayoutEngine.clampScale(plan, bed, 0.1);
      expect(result.clamped).assertTrue();
      expect(result.scale).assertEqual(DesignData.MIN_SCALE);
    });

    it('T13_normal_out_of_bounds_empty_for_valid_layout', 0, () => {
      let plan = planDorm();
      let desk = makeItem('D', 'desk', 0.6, 0.3);
      expect(LayoutEngine.outOfBounds(plan, [desk]).length).assertEqual(0);
      expect(LayoutEngine.conflictReport(plan, [desk]).overlaps.length).assertEqual(0);
    });

    it('T14_boundary_out_of_bounds_detects', 0, () => {
      let plan = planDorm();
      let desk = makeItem('D', 'desk', 0.2, 0.3);
      let ids = LayoutEngine.outOfBounds(plan, [desk]);
      expect(ids.length).assertEqual(1);
      expect(ids[0]).assertEqual('D');
    });

    it('T15_normal_history_undo', 0, () => {
      let history = new ItemHistory();
      let before = [makeItem('A', 'chair', 1.0, 1.0)];
      let after = [makeItem('A', 'chair', 2.0, 2.0)];
      history.record(before);
      expect(history.canUndo()).assertTrue();
      let previous = history.undo(after);
      expect(previous !== null).assertTrue();
      expect(previous![0].x).assertEqual(1.0);
      expect(history.canRedo()).assertTrue();
    });

    it('T16_normal_history_redo_and_clear', 0, () => {
      let history = new ItemHistory();
      let a = [makeItem('A', 'chair', 1.0, 1.0)];
      let b = [makeItem('A', 'chair', 2.0, 2.0)];
      history.record(a);
      let previous = history.undo(b);
      expect(previous !== null).assertTrue();
      let next = history.redo(a);
      expect(next !== null).assertTrue();
      expect(next![0].x).assertEqual(2.0);
      history.record(a);
      expect(history.canRedo()).assertFalse();
    });

    it('T17_exception_history_empty_returns_null', 0, () => {
      let history = new ItemHistory();
      expect(history.undo([]) === null).assertTrue();
      expect(history.redo([]) === null).assertTrue();
      history.clear();
      expect(history.canUndo()).assertFalse();
      expect(history.canRedo()).assertFalse();
    });

    it('T18_normal_draft_json_round_trip', 0, () => {
      let draft = new EditorDraft();
      draft.schemeId = 'S_TEST';
      draft.schemeName = '测试方案';
      draft.planId = 'PLAN_DORM';
      draft.items = [makeItem('I1', 'desk', 1.2, 1.2), makeItem('I2', 'chair', 2.2, 2.2, 0.8)];
      draft.dirty = true;
      draft.updatedAt = 123456;
      let text = DesignCodec.draftToJson(draft);
      let restored = DesignCodec.draftFromJson(text);
      expect(restored !== null).assertTrue();
      expect(restored!.planId).assertEqual('PLAN_DORM');
      expect(restored!.schemeName).assertEqual('测试方案');
      expect(restored!.items.length).assertEqual(2);
      expect(restored!.items[1].scale).assertEqual(0.8);
      expect(restored!.dirty).assertTrue();
    });

    it('T19_exception_draft_bad_json_and_version', 0, () => {
      expect(DesignCodec.draftFromJson('') === null).assertTrue();
      expect(DesignCodec.draftFromJson('{bad') === null).assertTrue();
      let draft = new EditorDraft();
      draft.planId = 'PLAN_DORM';
      draft.items = [];
      draft.schemeName = 'v';
      let wrongVersion = DesignCodec.draftToJson(draft).replace('"version":1', '"version":2');
      expect(DesignCodec.draftFromJson(wrongVersion) === null).assertTrue();
    });

    it('T20_exception_draft_unknown_plan', 0, () => {
      let draft = new EditorDraft();
      draft.planId = 'PLAN_DORM';
      draft.items = [];
      draft.schemeName = '未知底图';
      let text = DesignCodec.draftToJson(draft).replace('PLAN_DORM', 'PLAN_UNKNOWN');
      expect(DesignCodec.draftFromJson(text) === null).assertTrue();
    });

    it('T21_exception_draft_out_of_bounds_item', 0, () => {
      let draft = new EditorDraft();
      draft.planId = 'PLAN_DORM';
      draft.schemeName = '越界草稿';
      draft.items = [makeItem('I1', 'bed', 0.1, 0.1)];
      expect(DesignCodec.draftFromJson(DesignCodec.draftToJson(draft)) === null).assertTrue();
    });

    it('T22_exception_invalid_item_fields', 0, () => {
      let raw = makeItem('BAD', 'desk', 1, 1);
      raw.kind = 'none';
      expect(DesignCodec.itemsFromJson(JSON.stringify([raw])) === null).assertTrue();
      let badScale = makeItem('I', 'desk', 1.5, 1.5, 2.5);
      expect(DesignCodec.itemsFromJson(JSON.stringify([badScale])) === null).assertTrue();
      let negative = makeItem('I', 'desk', 1.5, 1.5);
      negative.width = -1;
      expect(DesignCodec.itemsFromJson(JSON.stringify([negative])) === null).assertTrue();
    });

    it('T23_exception_draft_too_many_items', 0, () => {
      let draft = new EditorDraft();
      draft.planId = 'PLAN_DORM';
      draft.schemeName = '超限草稿';
      let items: PlacedItem[] = [];
      for (let i = 0; i < DesignData.MAX_ITEMS + 1; i++) {
        items.push(makeItem(`I${i}`, 'chair', 2.0, 2.0));
      }
      draft.items = items;
      expect(DesignCodec.draftFromJson(DesignCodec.draftToJson(draft)) === null).assertTrue();
    });

    it('T24_normal_multiple_overlaps_counted', 0, () => {
      let items = [
        makeItem('A', 'chair', 1.0, 1.0),
        makeItem('B', 'chair', 1.0, 1.0),
        makeItem('C', 'chair', 1.0, 1.0)
      ];
      let overlaps = LayoutEngine.overlaps(items);
      expect(overlaps.length).assertEqual(3);
    });
  });
}
