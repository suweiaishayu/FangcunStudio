import { Theme } from '../common/Theme';
import { DesignData } from '../model/DesignData';
import { BasePlan, ItemKind, PlacedItem, Scheme } from '../model/DesignTypes';

/** 方案列表缩略预览：用 ArkUI 布局画出底图和物件矩形，不依赖额外 Canvas */
@Component
export struct SchemePreview {
  @Prop scheme: Scheme = new Scheme();

  private readonly outerW: number = 110;
  private readonly outerH: number = 86;

  private planWidth(): number {
    let plan = DesignData.plan(this.scheme.planId);
    return plan === undefined ? 1 : plan.width;
  }

  private planHeight(): number {
    let plan = DesignData.plan(this.scheme.planId);
    return plan === undefined ? 1 : plan.height;
  }

  private planFloor(): string {
    let plan = DesignData.plan(this.scheme.planId);
    return plan === undefined ? Theme.SURFACE_LOW : plan.floorColor;
  }

  private planWall(): string {
    let plan = DesignData.plan(this.scheme.planId);
    return plan === undefined ? Theme.LINE : plan.wallColor;
  }

  private previewScale(): number {
    let sw = (this.outerW - 10) / this.planWidth();
    let sh = (this.outerH - 10) / this.planHeight();
    return Math.min(sw, sh);
  }

  private itemFill(kindId: string): string {
    let kind: ItemKind | undefined = DesignData.kind(kindId);
    return kind === undefined ? Theme.SURFACE_LOW : kind.fill;
  }

  private itemStroke(kindId: string): string {
    let kind: ItemKind | undefined = DesignData.kind(kindId);
    return kind === undefined ? Theme.MUTED : kind.stroke;
  }

  private itemRadius(kindId: string): number {
    if (kindId === 'plant') {
      return 20;
    }
    if (kindId === 'chair') {
      return 5;
    }
    return 2;
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (DesignData.plan(this.scheme.planId) !== undefined) {
        Stack() {
          ForEach(this.scheme.items, (item: PlacedItem) => {
            Row()
              .width(item.width * item.scale * this.previewScale())
              .height(item.height * item.scale * this.previewScale())
              .position({
                x: (item.x - item.width * item.scale / 2) * this.previewScale(),
                y: (item.y - item.height * item.scale / 2) * this.previewScale()
              })
              .backgroundColor(this.itemFill(item.kind))
              .border({ width: 1, color: this.itemStroke(item.kind) })
              .borderRadius(this.itemRadius(item.kind))
          }, (item: PlacedItem) => item.id)
        }
        .width(this.planWidth() * this.previewScale())
        .height(this.planHeight() * this.previewScale())
        .backgroundColor(this.planFloor())
        .border({ width: 1.5, color: this.planWall() })
        .clip(true)
      }
    }
    .width(this.outerW)
    .height(this.outerH)
    .backgroundColor(Theme.SURFACE_LOW)
    .borderRadius(12)
  }
}

/** 底图缩略标签，用于新建方案页 */
@Component
export struct PlanThumb {
  @Prop plan: BasePlan = new BasePlan();
  @Prop boxW: number = 74;
  @Prop boxH: number = 62;

  private thumbScale(): number {
    let sw = (this.boxW - 10) / this.plan.width;
    let sh = (this.boxH - 10) / this.plan.height;
    return Math.min(sw, sh);
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Row()
        .width(this.plan.width * this.thumbScale())
        .height(this.plan.height * this.thumbScale())
        .backgroundColor(this.plan.floorColor)
        .border({ width: 1.5, color: this.plan.wallColor })
        .borderRadius(4)
    }
    .width(this.boxW)
    .height(this.boxH)
    .backgroundColor(Theme.SURFACE_LOW)
    .borderRadius(10)
  }
}

