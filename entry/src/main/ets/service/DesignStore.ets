import { common } from '@kit.AbilityKit';
import { DesignData } from '../model/DesignData';
import {
  BasePlan, ConflictReport, EditorDraft, PlacedItem, PointResult, SaveResult, ScaleResult, Scheme
} from '../model/DesignTypes';
import { DesignCodec } from './DesignCodec';
import { DesignPreferences } from './DesignPreferences';
import { ItemHistory } from './ItemHistory';
import { LayoutEngine } from './LayoutEngine';
import { SchemeRepository } from './SchemeRepository';

/**
 * 编辑器与方案库的共享状态。
 * 草稿保存在 Preferences，方案库保存在 RDB，历史栈只驻留内存。
 */
export class DesignStore {
  private static schemes: Scheme[] = [];
  private static lastDraft: EditorDraft | null = null;
  private static current: EditorDraft = new EditorDraft();
  private static active: boolean = false;
  private static selectedId: string = '';
  private static history: ItemHistory = new ItemHistory();
  private static gestureBase: PlacedItem[] | null = null;
  private static gestureBaseItem: PlacedItem | null = null;
  private static edgeHit: boolean = false;
  private static feedback: string = '';
  private static ready: boolean = false;
  private static revision: number = 0;
  private static idCounter: number = 0;

  static async init(context: common.Context): Promise<boolean> {
    if (DesignStore.ready) {
      return true;
    }
    let prefsReady = await DesignPreferences.init(context);
    let rdbReady = await SchemeRepository.init(context);
    if (rdbReady) {
      DesignStore.schemes = await SchemeRepository.list();
      let seeded = prefsReady ? await DesignPreferences.isSeeded() : false;
      if (!seeded && DesignStore.schemes.length === 0) {
        let seeds = DesignData.seedSchemes(Date.now());
        for (let i = 0; i < seeds.length; i++) {
          await SchemeRepository.insert(seeds[i]);
        }
        if (prefsReady) {
          await DesignPreferences.setSeeded();
        }
        DesignStore.schemes = await SchemeRepository.list();
      }
    }
    if (prefsReady) {
      let text = await DesignPreferences.loadDraft();
      if (text.length > 0) {
        let draft = DesignCodec.draftFromJson(text);
        if (draft !== null) {
          DesignStore.lastDraft = draft;
        } else {
          await DesignPreferences.clearDraft();
        }
      }
    }
    DesignStore.ready = true;
    DesignStore.sync();
    return true;
  }

  static isReady(): boolean {
    return DesignStore.ready;
  }

  static isEditing(): boolean {
    return DesignStore.active;
  }

  static sync(): void {
    DesignStore.revision = DesignStore.revision + 1;
    AppStorage.setOrCreate<number>('designRev', DesignStore.revision);
    AppStorage.setOrCreate<number>('schemeCount', DesignStore.schemes.length);
    AppStorage.setOrCreate<boolean>('draftDirty', DesignStore.hasDirtyDraft());
  }

  static schemesList(): Scheme[] {
    return DesignStore.schemes;
  }

  static findScheme(id: string): Scheme | null {
    for (let i = 0; i < DesignStore.schemes.length; i++) {
      if (DesignStore.schemes[i].id === id) {
        return DesignStore.schemes[i];
      }
    }
    return null;
  }

  static getDraftInfo(): EditorDraft | null {
    return DesignStore.lastDraft;
  }

  static hasDirtyDraft(): boolean {
    return DesignStore.lastDraft !== null && DesignStore.lastDraft.dirty;
  }

  static activePlan(): BasePlan | undefined {
    if (!DesignStore.active) {
      return undefined;
    }
    return DesignData.plan(DesignStore.current.planId);
  }

  static activeSchemeName(): string {
    return DesignStore.current.schemeName;
  }

  static activeSchemeId(): string {
    return DesignStore.current.schemeId;
  }

  static activeDirty(): boolean {
    return DesignStore.active && DesignStore.current.dirty;
  }

  static activeItems(): PlacedItem[] {
    return DesignStore.current.items;
  }

  static activeItemCount(): number {
    return DesignStore.current.items.length;
  }

  static selectedItemId(): string {
    return DesignStore.selectedId;
  }

  static selectedItem(): PlacedItem | null {
    if (DesignStore.selectedId.length === 0) {
      return null;
    }
    for (let i = 0; i < DesignStore.current.items.length; i++) {
      if (DesignStore.current.items[i].id === DesignStore.selectedId) {
        return DesignStore.current.items[i];
      }
    }
    return null;
  }

  static canUndo(): boolean {
    return DesignStore.history.canUndo();
  }

  static canRedo(): boolean {
    return DesignStore.history.canRedo();
  }

  static undoDepth(): number {
    return DesignStore.history.undoCount();
  }

  static redoDepth(): number {
    return DesignStore.history.redoCount();
  }

  static edgeWasHit(): boolean {
    return DesignStore.edgeHit;
  }

  static getFeedback(): string {
    return DesignStore.feedback;
  }

  static takeFeedback(): string {
    let text = DesignStore.feedback;
    DesignStore.feedback = '';
    return text;
  }

  static conflictReport(): ConflictReport {
    let plan = DesignStore.activePlan();
    if (plan === undefined) {
      return ConflictReport.create();
    }
    return LayoutEngine.conflictReport(plan, DesignStore.current.items);
  }

  static overlapCount(): number {
    return DesignStore.conflictReport().overlaps.length;
  }

  private static nextSchemeId(): string {
    DesignStore.idCounter++;
    return `S${Date.now()}_${DesignStore.idCounter}`;
  }

  private static nextItemId(): string {
    DesignStore.idCounter++;
    return `I${Date.now()}_${DesignStore.idCounter}`;
  }

  private static async persistDraft(): Promise<boolean> {
    if (!DesignPreferences.isReady()) {
      DesignStore.feedback = '草稿存储未就绪，修改不会被保存';
      return false;
    }
    // 先更新内存中的草稿摘要，保证返回首页时"继续编辑"横幅立即出现；
    // 若后续写盘失败，保留当前编辑内容并给出提示。
    DesignStore.lastDraft = EditorDraft.clone(DesignStore.current);
    let ok = await DesignPreferences.saveDraft(DesignCodec.draftToJson(DesignStore.current));
    if (!ok) {
      DesignStore.feedback = '草稿保存失败，请检查存储空间';
    }
    return ok;
  }

  private static async reloadSchemes(): Promise<void> {
    DesignStore.schemes = await SchemeRepository.list();
  }

  private static fixSelection(): void {
    if (DesignStore.selectedId.length === 0) {
      return;
    }
    let exists = false;
    for (let i = 0; i < DesignStore.current.items.length; i++) {
      if (DesignStore.current.items[i].id === DesignStore.selectedId) {
        exists = true;
        break;
      }
    }
    if (!exists) {
      DesignStore.selectedId = '';
    }
  }

  private static markDirty(): void {
    DesignStore.current.dirty = true;
    DesignStore.current.updatedAt = Date.now();
  }

  static async startNew(planId: string, name: string): Promise<boolean> {
    let plan = DesignData.plan(planId);
    let trimmed = name.trim();
    if (plan === undefined) {
      DesignStore.feedback = '底图不存在';
      return false;
    }
    if (trimmed.length === 0 || trimmed.length > DesignData.MAX_NAME_LENGTH) {
      DesignStore.feedback = `方案名称需为 1–${DesignData.MAX_NAME_LENGTH} 个字符`;
      return false;
    }
    let draft = new EditorDraft();
    draft.version = 1;
    draft.schemeId = '';
    draft.schemeName = trimmed;
    draft.planId = planId;
    draft.items = [];
    draft.dirty = true;
    draft.updatedAt = Date.now();
    DesignStore.current = draft;
    DesignStore.active = true;
    DesignStore.selectedId = '';
    DesignStore.history.clear();
    DesignStore.gestureBase = null;
    DesignStore.gestureBaseItem = null;
    DesignStore.edgeHit = false;
    DesignStore.feedback = '';
    await DesignStore.persistDraft();
    DesignStore.sync();
    return true;
  }

  static async openScheme(id: string): Promise<boolean> {
    let scheme = await SchemeRepository.get(id);
    if (scheme === null) {
      DesignStore.feedback = '方案不存在或已损坏';
      return false;
    }
    let draft = new EditorDraft();
    draft.version = 1;
    draft.schemeId = scheme.id;
    draft.schemeName = scheme.name;
    draft.planId = scheme.planId;
    draft.items = ItemHistory.cloneItems(scheme.items);
    draft.dirty = false;
    draft.updatedAt = Date.now();
    DesignStore.current = draft;
    DesignStore.active = true;
    DesignStore.selectedId = '';
    DesignStore.history.clear();
    DesignStore.gestureBase = null;
    DesignStore.gestureBaseItem = null;
    DesignStore.edgeHit = false;
    DesignStore.feedback = '';
    await DesignPreferences.clearDraft();
    DesignStore.lastDraft = null;
    DesignStore.sync();
    return true;
  }

  static resumeDraft(): boolean {
    if (DesignStore.lastDraft === null) {
      return false;
    }
    DesignStore.current = EditorDraft.clone(DesignStore.lastDraft);
    DesignStore.active = true;
    DesignStore.selectedId = '';
    DesignStore.history.clear();
    DesignStore.gestureBase = null;
    DesignStore.gestureBaseItem = null;
    DesignStore.edgeHit = false;
    DesignStore.feedback = '';
    DesignStore.sync();
    return true;
  }

  static async renameActive(name: string): Promise<boolean> {
    if (!DesignStore.active) {
      return false;
    }
    DesignStore.current.schemeName = name;
    DesignStore.markDirty();
    await DesignStore.persistDraft();
    DesignStore.sync();
    return true;
  }

  static selectAt(x: number, y: number): string {
    if (!DesignStore.active) {
      return '';
    }
    DesignStore.selectedId = LayoutEngine.hitTest(DesignStore.current.items, x, y);
    DesignStore.edgeHit = false;
    return DesignStore.selectedId;
  }

  static isPointOnSelected(x: number, y: number): boolean {
    if (!DesignStore.active || DesignStore.selectedId.length === 0) {
      return false;
    }
    return LayoutEngine.hitTest(DesignStore.current.items, x, y) === DesignStore.selectedId;
  }

  static async addItem(kindId: string): Promise<boolean> {
    if (!DesignStore.active) {
      return false;
    }
    let plan = DesignStore.activePlan();
    let kind = DesignData.kind(kindId);
    if (plan === undefined || kind === undefined) {
      DesignStore.feedback = '物件类型或底图无效';
      return false;
    }
    if (DesignStore.current.items.length >= DesignData.MAX_ITEMS) {
      DesignStore.feedback = `最多放置 ${DesignData.MAX_ITEMS} 个物件`;
      return false;
    }
    let placement = LayoutEngine.findPlacement(plan, DesignStore.current.items, kind.width, kind.height);
    let item = PlacedItem.create(DesignStore.nextItemId(), kind, placement.x, placement.y);
    DesignStore.history.record(DesignStore.current.items);
    DesignStore.current.items.push(item);
    DesignStore.selectedId = item.id;
    DesignStore.edgeHit = false;
    DesignStore.markDirty();
    DesignStore.feedback = placement.clamped ? '没有找到空闲位置，新物件暂放在中央，请检查重叠' : '';
    await DesignStore.persistDraft();
    DesignStore.sync();
    return true;
  }

  static async deleteSelected(): Promise<boolean> {
    if (!DesignStore.active || DesignStore.selectedId.length === 0) {
      return false;
    }
    let next: PlacedItem[] = [];
    let removed = false;
    for (let i = 0; i < DesignStore.current.items.length; i++) {
      if (DesignStore.current.items[i].id === DesignStore.selectedId) {
        removed = true;
      } else {
        next.push(DesignStore.current.items[i]);
      }
    }
    if (!removed) {
      DesignStore.selectedId = '';
      return false;
    }
    DesignStore.history.record(DesignStore.current.items);
    DesignStore.current.items = next;
    DesignStore.selectedId = '';
    DesignStore.edgeHit = false;
    DesignStore.markDirty();
    DesignStore.feedback = '';
    await DesignStore.persistDraft();
    DesignStore.sync();
    return true;
  }

  static async scaleSelected(factor: number): Promise<boolean> {
    if (!DesignStore.active) {
      return false;
    }
    let item = DesignStore.selectedItem();
    let plan = DesignStore.activePlan();
    if (item === null || plan === undefined) {
      return false;
    }
    let target = item.scale * factor;
    let result: ScaleResult = LayoutEngine.clampScale(plan, item, target);
    if (Math.abs(result.scale - item.scale) < LayoutEngine.EPSILON) {
      if (result.clamped) {
        DesignStore.feedback = target < DesignData.MIN_SCALE
          ? '已经缩到最小，不能继续缩小' : '缩放已到上限，物件不能超出底图';
      }
      return false;
    }
    DesignStore.history.record(DesignStore.current.items);
    item.scale = result.scale;
    DesignStore.edgeHit = false;
    DesignStore.markDirty();
    DesignStore.feedback = result.clamped
      ? (target < DesignData.MIN_SCALE ? '已经缩到最小，不能继续缩小' : '缩放已到上限，物件不能超出底图')
      : '';
    await DesignStore.persistDraft();
    DesignStore.sync();
    return true;
  }

  static async undo(): Promise<boolean> {
    if (!DesignStore.active) {
      return false;
    }
    let previous = DesignStore.history.undo(DesignStore.current.items);
    if (previous === null) {
      return false;
    }
    DesignStore.current.items = previous;
    DesignStore.fixSelection();
    DesignStore.edgeHit = false;
    DesignStore.markDirty();
    DesignStore.feedback = '';
    await DesignStore.persistDraft();
    DesignStore.sync();
    return true;
  }

  static async redo(): Promise<boolean> {
    if (!DesignStore.active) {
      return false;
    }
    let next = DesignStore.history.redo(DesignStore.current.items);
    if (next === null) {
      return false;
    }
    DesignStore.current.items = next;
    DesignStore.fixSelection();
    DesignStore.edgeHit = false;
    DesignStore.markDirty();
    DesignStore.feedback = '';
    await DesignStore.persistDraft();
    DesignStore.sync();
    return true;
  }

  static beginGesture(): boolean {
    if (!DesignStore.active) {
      return false;
    }
    let item = DesignStore.selectedItem();
    if (item === null) {
      return false;
    }
    DesignStore.gestureBase = ItemHistory.cloneItems(DesignStore.current.items);
    DesignStore.gestureBaseItem = PlacedItem.clone(item);
    DesignStore.edgeHit = false;
    DesignStore.feedback = '';
    return true;
  }

  static isGestureActive(): boolean {
    return DesignStore.gestureBaseItem !== null;
  }

  private static round3(value: number): number {
    return Math.round(value * 1000) / 1000;
  }

  static dragSelectedBy(deltaX: number, deltaY: number): void {
    if (!DesignStore.active || DesignStore.gestureBaseItem === null) {
      return;
    }
    let plan = DesignStore.activePlan();
    let item = DesignStore.selectedItem();
    if (plan === undefined || item === null) {
      return;
    }
    let targetX = DesignStore.gestureBaseItem.x + deltaX;
    let targetY = DesignStore.gestureBaseItem.y + deltaY;
    let result: PointResult = LayoutEngine.clampCenter(plan, item, targetX, targetY);
    DesignStore.edgeHit = result.clamped;
    item.x = DesignStore.round3(result.x);
    item.y = DesignStore.round3(result.y);
  }

  static scaleSelectedByGesture(multiplier: number): void {
    if (!DesignStore.active || DesignStore.gestureBaseItem === null) {
      return;
    }
    let plan = DesignStore.activePlan();
    let item = DesignStore.selectedItem();
    if (plan === undefined || item === null) {
      return;
    }
    let target = DesignStore.gestureBaseItem.scale * multiplier;
    let result = LayoutEngine.clampScale(plan, item, target);
    DesignStore.edgeHit = result.clamped;
    item.scale = DesignStore.round3(result.scale);
  }

  static endGesture(): boolean {
    if (!DesignStore.active || DesignStore.gestureBase === null) {
      DesignStore.gestureBase = null;
      DesignStore.gestureBaseItem = null;
      return false;
    }
    let beforeJson = DesignCodec.itemsToJson(DesignStore.gestureBase);
    let nowJson = DesignCodec.itemsToJson(DesignStore.current.items);
    let changed = beforeJson !== nowJson;
    if (changed) {
      DesignStore.history.record(DesignStore.gestureBase);
      DesignStore.markDirty();
      DesignStore.persistDraft();
    }
    let overlaps = DesignStore.conflictReport().overlaps.length;
    if (DesignStore.edgeHit) {
      DesignStore.feedback = overlaps > 0
        ? '已贴住空间边界；当前还有重叠，请检查布局'
        : '已贴住空间边界，物件不能移出底图';
    } else if (changed && overlaps > 0) {
      DesignStore.feedback = `当前有 ${overlaps} 处物件重叠，已用红色标出`;
    } else if (changed) {
      DesignStore.feedback = '';
    }
    DesignStore.gestureBase = null;
    DesignStore.gestureBaseItem = null;
    DesignStore.sync();
    return changed;
  }

  static async saveScheme(): Promise<SaveResult> {
    if (!DesignStore.active) {
      return SaveResult.create(false, 'NO_ACTIVE', '编辑器未打开', '');
    }
    let name = DesignStore.current.schemeName.trim();
    if (name.length === 0) {
      return SaveResult.create(false, 'NAME_EMPTY', '请先填写方案名称', '');
    }
    if (name.length > DesignData.MAX_NAME_LENGTH) {
      return SaveResult.create(false, 'NAME_TOO_LONG', `方案名称不能超过 ${DesignData.MAX_NAME_LENGTH} 个字符`, '');
    }
    let plan = DesignStore.activePlan();
    if (plan === undefined) {
      return SaveResult.create(false, 'NO_PLAN', '底图不存在', '');
    }
    let now = Date.now();
    let existing = DesignStore.findScheme(DesignStore.current.schemeId);
    let scheme = new Scheme();
    scheme.id = DesignStore.current.schemeId.length > 0
      ? DesignStore.current.schemeId : DesignStore.nextSchemeId();
    scheme.name = name;
    scheme.planId = plan.id;
    scheme.items = ItemHistory.cloneItems(DesignStore.current.items);
    scheme.createdAt = existing !== null ? existing.createdAt : now;
    scheme.updatedAt = now;
    let ok = await SchemeRepository.insert(scheme);
    if (!ok) {
      return SaveResult.create(false, 'SAVE_FAILED', '方案保存失败，请重试', '');
    }
    DesignStore.current.schemeId = scheme.id;
    DesignStore.current.schemeName = name;
    DesignStore.current.dirty = false;
    DesignStore.current.updatedAt = now;
    DesignStore.edgeHit = false;
    DesignStore.feedback = '方案已保存';
    await DesignStore.reloadSchemes();
    await DesignPreferences.clearDraft();
    DesignStore.lastDraft = null;
    DesignStore.sync();
    return SaveResult.create(true, 'OK', '方案已保存', scheme.id);
  }

  static async deleteScheme(id: string): Promise<boolean> {
    let ok = await SchemeRepository.remove(id);
    if (!ok) {
      return false;
    }
    if (DesignStore.lastDraft !== null && DesignStore.lastDraft.schemeId === id) {
      await DesignPreferences.clearDraft();
      DesignStore.lastDraft = null;
    }
    await DesignStore.reloadSchemes();
    DesignStore.sync();
    return true;
  }
}

