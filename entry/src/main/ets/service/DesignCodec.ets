import { BasePlan, EditorDraft, PlacedItem } from '../model/DesignTypes';
import { DesignData } from '../model/DesignData';
import { LayoutEngine } from './LayoutEngine';

/**
 * 草稿和方案物件的 JSON 编解码与数据校验。
 * 数据损坏时返回 null，由上层决定忽略草稿或跳过损坏方案。
 */
export class DesignCodec {
  static parseItem(raw: PlacedItem): PlacedItem | null {
    if (raw === null || raw === undefined) {
      return null;
    }
    if (typeof raw.id !== 'string' || raw.id.length === 0) {
      return null;
    }
    if (typeof raw.kind !== 'string') {
      return null;
    }
    let kind = DesignData.kind(raw.kind);
    if (kind === undefined) {
      return null;
    }
    if (typeof raw.width !== 'number' || typeof raw.height !== 'number'
      || raw.width <= 0 || raw.height <= 0) {
      return null;
    }
    if (typeof raw.x !== 'number' || typeof raw.y !== 'number') {
      return null;
    }
    if (typeof raw.scale !== 'number'
      || raw.scale < DesignData.MIN_SCALE - LayoutEngine.EPSILON
      || raw.scale > DesignData.MAX_SCALE + LayoutEngine.EPSILON) {
      return null;
    }
    let item = new PlacedItem();
    item.id = raw.id;
    item.kind = raw.kind;
    item.name = typeof raw.name === 'string' && raw.name.length > 0 ? raw.name : kind.name;
    item.x = raw.x;
    item.y = raw.y;
    item.width = raw.width;
    item.height = raw.height;
    item.scale = raw.scale;
    return item;
  }

  static itemsFromJson(text: string): PlacedItem[] | null {
    if (text.length === 0) {
      return null;
    }
    try {
      let raw: PlacedItem[] = JSON.parse(text) as PlacedItem[];
      if (!Array.isArray(raw)) {
        return null;
      }
      let items: PlacedItem[] = [];
      for (let i = 0; i < raw.length; i++) {
        let item = DesignCodec.parseItem(raw[i]);
        if (item === null) {
          return null;
        }
        items.push(item);
      }
      return items;
    } catch (error) {
      return null;
    }
  }

  static itemsToJson(items: PlacedItem[]): string {
    return JSON.stringify(items);
  }

  static itemsValidForPlan(plan: BasePlan, items: PlacedItem[]): boolean {
    if (items.length > DesignData.MAX_ITEMS) {
      return false;
    }
    for (let i = 0; i < items.length; i++) {
      if (!LayoutEngine.insidePlan(plan, LayoutEngine.boundsOf(items[i]))) {
        return false;
      }
    }
    return true;
  }

  static draftToJson(draft: EditorDraft): string {
    return JSON.stringify(draft);
  }

  static draftFromJson(text: string): EditorDraft | null {
    if (text.length === 0) {
      return null;
    }
    try {
      let raw: EditorDraft = JSON.parse(text) as EditorDraft;
      if (raw === null || raw === undefined) {
        return null;
      }
      if (raw.version !== 1) {
        return null;
      }
      if (typeof raw.planId !== 'string') {
        return null;
      }
      let plan = DesignData.plan(raw.planId);
      if (plan === undefined) {
        return null;
      }
      if (!Array.isArray(raw.items)) {
        return null;
      }
      let items = DesignCodec.itemsFromJson(JSON.stringify(raw.items));
      if (items === null) {
        return null;
      }
      if (!DesignCodec.itemsValidForPlan(plan, items)) {
        return null;
      }
      let draft = new EditorDraft();
      draft.version = 1;
      draft.schemeId = typeof raw.schemeId === 'string' ? raw.schemeId : '';
      draft.schemeName = typeof raw.schemeName === 'string' ? raw.schemeName : '';
      draft.planId = raw.planId;
      draft.items = items;
      draft.dirty = raw.dirty === true;
      draft.updatedAt = typeof raw.updatedAt === 'number' ? raw.updatedAt : 0;
      return draft;
    } catch (error) {
      return null;
    }
  }
}
