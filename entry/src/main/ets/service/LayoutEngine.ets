import { BasePlan, Bounds, ConflictReport, OverlapInfo, PlacedItem, PointResult, ScaleResult } from '../model/DesignTypes';
import { DesignData } from '../model/DesignData';

/**
 * 空间几何规则：包围盒、重叠、边界、缩放上限、点击命中和空闲位置。
 * 纯函数式实现，不依赖 UI、Canvas 和持久化，可直接单元测试。
 */
export class LayoutEngine {
  static readonly EPSILON: number = 0.000001;

  static boundsOf(item: PlacedItem): Bounds {
    let w = item.width * item.scale;
    let h = item.height * item.scale;
    return Bounds.create(item.x - w / 2, item.y - h / 2, w, h);
  }

  static insidePlan(plan: BasePlan, bounds: Bounds): boolean {
    return bounds.x >= -LayoutEngine.EPSILON
      && bounds.y >= -LayoutEngine.EPSILON
      && bounds.x + bounds.w <= plan.width + LayoutEngine.EPSILON
      && bounds.y + bounds.h <= plan.height + LayoutEngine.EPSILON;
  }

  static outOfBounds(plan: BasePlan, items: PlacedItem[]): string[] {
    let result: string[] = [];
    for (let i = 0; i < items.length; i++) {
      if (!LayoutEngine.insidePlan(plan, LayoutEngine.boundsOf(items[i]))) {
        result.push(items[i].id);
      }
    }
    return result;
  }

  static overlapOfBounds(a: Bounds, b: Bounds): Bounds | null {
    let left = Math.max(a.x, b.x);
    let top = Math.max(a.y, b.y);
    let right = Math.min(a.x + a.w, b.x + b.w);
    let bottom = Math.min(a.y + a.h, b.y + b.h);
    let w = right - left;
    let h = bottom - top;
    if (w > DesignData.OVERLAP_EPS && h > DesignData.OVERLAP_EPS) {
      return Bounds.create(left, top, w, h);
    }
    return null;
  }

  static overlaps(items: PlacedItem[]): OverlapInfo[] {
    let result: OverlapInfo[] = [];
    for (let i = 0; i < items.length; i++) {
      for (let j = i + 1; j < items.length; j++) {
        let inter = LayoutEngine.overlapOfBounds(LayoutEngine.boundsOf(items[i]), LayoutEngine.boundsOf(items[j]));
        if (inter !== null) {
          let info = new OverlapInfo();
          info.aId = items[i].id;
          info.aName = items[i].name;
          info.bId = items[j].id;
          info.bName = items[j].name;
          info.x = inter.x;
          info.y = inter.y;
          info.w = inter.w;
          info.h = inter.h;
          info.area = inter.w * inter.h;
          result.push(info);
        }
      }
    }
    return result;
  }

  static conflictReport(plan: BasePlan, items: PlacedItem[]): ConflictReport {
    let report = ConflictReport.create();
    report.outOfBounds = LayoutEngine.outOfBounds(plan, items);
    report.overlaps = LayoutEngine.overlaps(items);
    return report;
  }

  static hitTest(items: PlacedItem[], x: number, y: number): string {
    for (let i = items.length - 1; i >= 0; i--) {
      let b = LayoutEngine.boundsOf(items[i]);
      if (x >= b.x && x <= b.x + b.w && y >= b.y && y <= b.y + b.h) {
        return items[i].id;
      }
    }
    return '';
  }

  /**
   * 把物件中心夹到底图内。若目标位置被边界限制，clamped 为 true。
   * 物件缩放后仍保持中心不变，因此边界反馈和坐标计算都可以在此完成。
   */
  static clampCenter(plan: BasePlan, item: PlacedItem, x: number, y: number): PointResult {
    let halfW = item.width * item.scale / 2;
    let halfH = item.height * item.scale / 2;
    let minX = halfW;
    let maxX = plan.width - halfW;
    let minY = halfH;
    let maxY = plan.height - halfH;
    let clampedX: number = x;
    let clampedY: number = y;
    let clamped = false;

    if (minX > maxX) {
      clampedX = plan.width / 2;
      clamped = true;
    } else if (x < minX) {
      clampedX = minX;
      clamped = true;
    } else if (x > maxX) {
      clampedX = maxX;
      clamped = true;
    }

    if (minY > maxY) {
      clampedY = plan.height / 2;
      clamped = true;
    } else if (y < minY) {
      clampedY = minY;
      clamped = true;
    } else if (y > maxY) {
      clampedY = maxY;
      clamped = true;
    }
    return PointResult.create(clampedX, clampedY, clamped);
  }

  /**
   * 计算最大允许缩放：全局上限 2.0、物件中心到左右可扩展半径、到上下可扩展半径三者取小。
   * target 低于 0.5 或高于最大允许值时强制夹紧并标记 clamped。
   */
  static clampScale(plan: BasePlan, item: PlacedItem, target: number): ScaleResult {
    let availX = Math.min(item.x, plan.width - item.x);
    let availY = Math.min(item.y, plan.height - item.y);
    let maxByX = item.width > 0 ? (availX * 2) / item.width : DesignData.MAX_SCALE;
    let maxByY = item.height > 0 ? (availY * 2) / item.height : DesignData.MAX_SCALE;
    let upper = Math.min(DesignData.MAX_SCALE, Math.min(maxByX, maxByY));
    if (upper < DesignData.MIN_SCALE) {
      upper = DesignData.MIN_SCALE;
    }
    let clamped = target < DesignData.MIN_SCALE || target > upper + LayoutEngine.EPSILON;
    let finalScale = Math.max(DesignData.MIN_SCALE, Math.min(target, upper));
    return ScaleResult.create(finalScale, clamped);
  }

  private static overlapsAny(bounds: Bounds, items: PlacedItem[]): boolean {
    for (let i = 0; i < items.length; i++) {
      if (LayoutEngine.overlapOfBounds(bounds, LayoutEngine.boundsOf(items[i])) !== null) {
        return true;
      }
    }
    return false;
  }

  /**
   * 从左上到右下按 0.25 m 步长寻找第一个不越界、不重叠的位置。
   * 找不到时返回底图中心并标记 clamped，由界面提示用户检查重叠。
   */
  static findPlacement(plan: BasePlan, items: PlacedItem[], kindWidth: number, kindHeight: number): PointResult {
    let margin = 0.2;
    let step = 0.25;
    let halfW = kindWidth / 2;
    let halfH = kindHeight / 2;
    let startX = halfW + margin;
    let startY = halfH + margin;
    let endX = plan.width - halfW - margin;
    let endY = plan.height - halfH - margin;
    if (startX <= endX && startY <= endY) {
      let y = startY;
      while (y <= endY + LayoutEngine.EPSILON) {
        let x = startX;
        while (x <= endX + LayoutEngine.EPSILON) {
          let candidate = Bounds.create(x - halfW, y - halfH, kindWidth, kindHeight);
          if (LayoutEngine.insidePlan(plan, candidate) && !LayoutEngine.overlapsAny(candidate, items)) {
            return PointResult.create(x, y, false);
          }
          x += step;
        }
        y += step;
      }
    }
    return PointResult.create(plan.width / 2, plan.height / 2, true);
  }

  static findPlacementForKind(plan: BasePlan, items: PlacedItem[], kindId: string): PointResult {
    let kind = DesignData.kind(kindId);
    if (kind === undefined) {
      return PointResult.create(plan.width / 2, plan.height / 2, true);
    }
    return LayoutEngine.findPlacement(plan, items, kind.width, kind.height);
  }
}
