import { PlacedItem } from '../model/DesignTypes';

/**
 * 编辑历史：保存物件列表的快照，提供撤销与重做。
 * 与界面和持久化无关，可在单元测试中直接驱动。
 */
export class ItemHistory {
  private static readonly LIMIT: number = 50;
  private past: PlacedItem[][] = [];
  private future: PlacedItem[][] = [];

  static cloneItems(items: PlacedItem[]): PlacedItem[] {
    let copy: PlacedItem[] = [];
    for (let i = 0; i < items.length; i++) {
      copy.push(PlacedItem.clone(items[i]));
    }
    return copy;
  }

  canUndo(): boolean {
    return this.past.length > 0;
  }

  canRedo(): boolean {
    return this.future.length > 0;
  }

  undoCount(): number {
    return this.past.length;
  }

  redoCount(): number {
    return this.future.length;
  }

  /** 记录一次修改前的状态，同时清空重做栈 */
  record(before: PlacedItem[]): void {
    this.past.push(ItemHistory.cloneItems(before));
    if (this.past.length > ItemHistory.LIMIT) {
      this.past.splice(0, 1);
    }
    this.future = [];
  }

  /** 用当前状态换取上一个快照；没有可撤销内容时返回 null */
  undo(current: PlacedItem[]): PlacedItem[] | null {
    if (this.past.length === 0) {
      return null;
    }
    let previous = this.past[this.past.length - 1];
    this.past.splice(this.past.length - 1, 1);
    this.future.push(ItemHistory.cloneItems(current));
    if (this.future.length > ItemHistory.LIMIT) {
      this.future.splice(0, 1);
    }
    return ItemHistory.cloneItems(previous);
  }

  /** 用当前状态换取下一个快照；没有可重做内容时返回 null */
  redo(current: PlacedItem[]): PlacedItem[] | null {
    if (this.future.length === 0) {
      return null;
    }
    let next = this.future[this.future.length - 1];
    this.future.splice(this.future.length - 1, 1);
    this.past.push(ItemHistory.cloneItems(current));
    if (this.past.length > ItemHistory.LIMIT) {
      this.past.splice(0, 1);
    }
    return ItemHistory.cloneItems(next);
  }

  clear(): void {
    this.past = [];
    this.future = [];
  }
}
