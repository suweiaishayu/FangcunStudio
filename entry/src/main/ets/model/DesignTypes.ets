/**
 * 方寸造物 —— 领域模型。
 * 只包含数据结构和纯数据工具，不依赖 UI、Canvas、Preferences 或 RDB。
 */

/** 空间底图 */
export class BasePlan {
  id: string = '';
  name: string = '';
  description: string = '';
  width: number = 1;
  height: number = 1;
  floorColor: string = '#EEF3F8';
  wallColor: string = '#21364A';
  doorStart: number = 1;
  doorWidth: number = 1;
}

/** 物件目录项 */
export class ItemKind {
  id: string = '';
  name: string = '';
  width: number = 1;
  height: number = 1;
  fill: string = '#E4EAF0';
  stroke: string = '#7B8794';
  category: string = '家具';
}

/** 放置在底图中的物件，x/y 为中心点（米） */
export class PlacedItem {
  id: string = '';
  kind: string = '';
  name: string = '';
  x: number = 0;
  y: number = 0;
  width: number = 1;
  height: number = 1;
  scale: number = 1;

  static create(id: string, kind: ItemKind, x: number, y: number): PlacedItem {
    let item = new PlacedItem();
    item.id = id;
    item.kind = kind.id;
    item.name = kind.name;
    item.x = x;
    item.y = y;
    item.width = kind.width;
    item.height = kind.height;
    item.scale = 1;
    return item;
  }

  static clone(src: PlacedItem): PlacedItem {
    let copy = new PlacedItem();
    copy.id = src.id;
    copy.kind = src.kind;
    copy.name = src.name;
    copy.x = src.x;
    copy.y = src.y;
    copy.width = src.width;
    copy.height = src.height;
    copy.scale = src.scale;
    return copy;
  }
}

/** 方案库中的命名方案 */
export class Scheme {
  id: string = '';
  name: string = '';
  planId: string = '';
  items: PlacedItem[] = [];
  createdAt: number = 0;
  updatedAt: number = 0;

  static clone(src: Scheme): Scheme {
    let copy = new Scheme();
    copy.id = src.id;
    copy.name = src.name;
    copy.planId = src.planId;
    copy.items = [];
    for (let i = 0; i < src.items.length; i++) {
      copy.items.push(PlacedItem.clone(src.items[i]));
    }
    copy.createdAt = src.createdAt;
    copy.updatedAt = src.updatedAt;
    return copy;
  }
}

/** 编辑器草稿：还未保存到方案库的当前工作内容 */
export class EditorDraft {
  version: number = 1;
  schemeId: string = '';
  schemeName: string = '';
  planId: string = '';
  items: PlacedItem[] = [];
  dirty: boolean = false;
  updatedAt: number = 0;

  static clone(src: EditorDraft): EditorDraft {
    let copy = new EditorDraft();
    copy.version = src.version;
    copy.schemeId = src.schemeId;
    copy.schemeName = src.schemeName;
    copy.planId = src.planId;
    copy.items = [];
    for (let i = 0; i < src.items.length; i++) {
      copy.items.push(PlacedItem.clone(src.items[i]));
    }
    copy.dirty = src.dirty;
    copy.updatedAt = src.updatedAt;
    return copy;
  }
}

/** 包围盒（米） */
export class Bounds {
  x: number = 0;
  y: number = 0;
  w: number = 0;
  h: number = 0;

  static create(x: number, y: number, w: number, h: number): Bounds {
    let b = new Bounds();
    b.x = x;
    b.y = y;
    b.w = w;
    b.h = h;
    return b;
  }
}

/** 中心点夹紧结果 */
export class PointResult {
  x: number = 0;
  y: number = 0;
  clamped: boolean = false;

  static create(x: number, y: number, clamped: boolean): PointResult {
    let p = new PointResult();
    p.x = x;
    p.y = y;
    p.clamped = clamped;
    return p;
  }
}

/** 缩放夹紧结果 */
export class ScaleResult {
  scale: number = 1;
  clamped: boolean = false;

  static create(scale: number, clamped: boolean): ScaleResult {
    let r = new ScaleResult();
    r.scale = scale;
    r.clamped = clamped;
    return r;
  }
}

/** 两个物件的明显重叠 */
export class OverlapInfo {
  aId: string = '';
  bId: string = '';
  aName: string = '';
  bName: string = '';
  x: number = 0;
  y: number = 0;
  w: number = 0;
  h: number = 0;
  area: number = 0;
}

/** 布局冲突检查结果 */
export class ConflictReport {
  outOfBounds: string[] = [];
  overlaps: OverlapInfo[] = [];

  static create(): ConflictReport {
    return new ConflictReport();
  }
}

/** 保存方案结果 */
export class SaveResult {
  ok: boolean = false;
  code: string = '';
  message: string = '';
  schemeId: string = '';

  static create(ok: boolean, code: string, message: string, schemeId: string): SaveResult {
    let r = new SaveResult();
    r.ok = ok;
    r.code = code;
    r.message = message;
    r.schemeId = schemeId;
    return r;
  }
}
