import { display, promptAction, router } from '@kit.ArkUI';
import { Theme } from '../common/Theme';
import { Tag } from '../components/UiKit';
import { DesignData } from '../model/DesignData';
import { BasePlan, Bounds, ItemKind, PlacedItem } from '../model/DesignTypes';
import { DesignStore } from '../service/DesignStore';
import { LayoutEngine } from '../service/LayoutEngine';

@Entry
@Component
struct EditorPage {
  @State schemeName: string = '';
  @State rev: number = 0;
  @State saving: boolean = false;
  @State showCheck: boolean = false;
  @State checkMessage: string = '';

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private canvasReady: boolean = false;
  private canvasW: number = 0;
  private canvasH: number = 0;
  private originX: number = 0;
  private originY: number = 0;
  private roomW: number = 0;
  private roomH: number = 0;
  private fitScale: number = 1;
  private panActive: boolean = false;
  private pinchActive: boolean = false;
  private downX: number = 0;
  private downY: number = 0;
  private density: number = 3;
  private pulseTimer: number = -1;
  private pulseTick: number = 0;

  aboutToDisappear(): void {
    if (this.pulseTimer >= 0) {
      clearInterval(this.pulseTimer);
      this.pulseTimer = -1;
    }
  }

  aboutToAppear(): void {
    try {
      this.density = display.getDefaultDisplaySync().densityPixels;
    } catch (error) {
      this.density = 3;
    }
    if (!DesignStore.isEditing()) {
      if (!DesignStore.resumeDraft()) {
        router.back();
        return;
      }
    }
    this.schemeName = DesignStore.activeSchemeName();
  }

  // ---------- UI 状态辅助 ----------

  private activeDirty(): boolean {
    return this.rev >= 0 && DesignStore.activeDirty();
  }

  private planLabel(): string {
    if (this.rev < 0) {
      return '';
    }
    let plan = DesignStore.activePlan();
    if (plan === undefined) {
      return '';
    }
    return `${plan.name} · ${plan.width.toFixed(1)} × ${plan.height.toFixed(1)} m · ${DesignStore.activeItemCount()} 件`;
  }

  private itemCountLabel(): string {
    return this.rev >= 0 ? `${DesignStore.activeItemCount()} / ${DesignData.MAX_ITEMS}` : '';
  }

  private hasSelection(): boolean {
    return this.rev >= 0 && DesignStore.selectedItem() !== null;
  }

  private undoEnabled(): boolean {
    return this.rev >= 0 && DesignStore.canUndo();
  }

  private redoEnabled(): boolean {
    return this.rev >= 0 && DesignStore.canRedo();
  }

  private overlapCount(): number {
    if (this.rev < 0) {
      return 0;
    }
    return DesignStore.overlapCount();
  }

  private selectedSummary(): string {
    if (this.rev < 0) {
      return '';
    }
    let item = DesignStore.selectedItem();
    if (item === null) {
      return '点按画布中的物件选择；拖动改位置，双指缩放大小。';
    }
    let w = item.width * item.scale;
    let h = item.height * item.scale;
    return `已选：${item.name} · ${w.toFixed(2)} × ${h.toFixed(2)} m · 缩放 ${Math.round(item.scale * 100)}%`;
  }

  private showFeedback(): void {
    let msg = DesignStore.takeFeedback();
    if (msg.length > 0) {
      promptAction.showToast({ message: msg });
    }
  }

  private refresh(): void {
    this.rev = this.rev + 1;
    this.draw();
    this.startSelectionPulse();
    this.showFeedback();
  }

  private startSelectionPulse(): void {
    if (this.pulseTimer >= 0) {
      clearInterval(this.pulseTimer);
      this.pulseTimer = -1;
    }
    if (DesignStore.selectedItem() === null) {
      this.pulseTick = 0;
      return;
    }
    this.pulseTick = 1;
    this.pulseTimer = setInterval(() => {
      this.pulseTick = this.pulseTick + 1;
      if (this.pulseTick > 16) {
        clearInterval(this.pulseTimer);
        this.pulseTimer = -1;
        this.pulseTick = 0;
      }
      this.draw();
    }, 55);
  }

  private editName(value: string): void {
    this.schemeName = value;
    if (value !== DesignStore.activeSchemeName()) {
      DesignStore.renameActive(value);
      this.rev = this.rev + 1;
    }
  }

  private async addKind(kindId: string): Promise<void> {
    let ok = await DesignStore.addItem(kindId);
    if (ok) {
      this.refresh();
    } else {
      this.showFeedback();
    }
  }

  private async deleteCurrent(): Promise<void> {
    let ok = await DesignStore.deleteSelected();
    if (ok) {
      this.refresh();
    }
  }

  private async scaleBy(factor: number): Promise<void> {
    await DesignStore.scaleSelected(factor);
    this.refresh();
  }

  private async undoEdit(): Promise<void> {
    let ok = await DesignStore.undo();
    if (ok) {
      this.refresh();
    } else {
      this.refresh();
    }
  }

  private async redoEdit(): Promise<void> {
    await DesignStore.redo();
    this.refresh();
  }

  private async saveNow(): Promise<void> {
    if (this.saving) {
      return;
    }
    this.saving = true;
    let result = await DesignStore.saveScheme();
    this.saving = false;
    if (result.ok) {
      this.schemeName = DesignStore.activeSchemeName();
      DesignStore.takeFeedback();
      promptAction.showToast({ message: '方案已保存' });
    } else {
      promptAction.showToast({ message: result.message });
    }
    this.rev = this.rev + 1;
    this.draw();
  }

  private prepareCheck(): void {
    let report = DesignStore.conflictReport();
    let lines: string[] = [];
    if (report.outOfBounds.length > 0) {
      lines.push(`有 ${report.outOfBounds.length} 个物件超出底图范围。`);
    }
    if (report.overlaps.length > 0) {
      lines.push(`发现 ${report.overlaps.length} 处明显重叠：`);
      let max = Math.min(report.overlaps.length, 8);
      for (let i = 0; i < max; i++) {
        let o = report.overlaps[i];
        lines.push(`· ${o.aName} 与 ${o.bName}，重叠 ${o.area.toFixed(2)} ㎡`);
      }
      if (report.overlaps.length > max) {
        lines.push(`……其余 ${report.overlaps.length - max} 处请在画布中查看红色标记。`);
      }
    }
    if (lines.length === 0) {
      lines.push('没有发现重叠或越界。物件都在底图内，布局检查通过。');
    }
    this.checkMessage = lines.join('\n');
    this.showCheck = true;
  }

  // ---------- 画布绘制 ----------

  private fontPx(vp: number): string {
    return `${Math.round(vp * this.density)}px sans-serif`;
  }

  private roundRectPath(x: number, y: number, w: number, h: number, radius: number): void {
    let r = Math.min(radius, Math.min(w / 2, h / 2));
    if (r < 0) {
      r = 0;
    }
    this.ctx.beginPath();
    this.ctx.moveTo(x + r, y);
    this.ctx.lineTo(x + w - r, y);
    this.ctx.quadraticCurveTo(x + w, y, x + w, y + r);
    this.ctx.lineTo(x + w, y + h - r);
    this.ctx.quadraticCurveTo(x + w, y + h, x + w - r, y + h);
    this.ctx.lineTo(x + r, y + h);
    this.ctx.quadraticCurveTo(x, y + h, x, y + h - r);
    this.ctx.lineTo(x, y + r);
    this.ctx.quadraticCurveTo(x, y, x + r, y);
    this.ctx.closePath();
  }

  private fillShape(x: number, y: number, w: number, h: number, radius: number,
    fill: string, stroke: string): void {
    this.fillAndStroke(x, y, w, h, radius, fill, stroke);
  }

  private fillAndStroke(x: number, y: number, w: number, h: number, radius: number,
    fill: string, stroke: string): void {
    this.roundRectPath(x, y, w, h, radius);
    this.ctx.fillStyle = fill;
    this.ctx.fill();
    this.ctx.strokeStyle = stroke;
    this.ctx.lineWidth = 1.4;
    this.ctx.stroke();
  }

  private itemBoundsPx(item: PlacedItem, ox: number, oy: number, scale: number): Bounds {
    let w = item.width * item.scale;
    let h = item.height * item.scale;
    return Bounds.create(
      ox + (item.x - w / 2) * scale,
      oy + (item.y - h / 2) * scale,
      w * scale,
      h * scale
    );
  }

  private labelY(item: PlacedItem, b: Bounds): number {
    if (item.kind === 'bed') {
      return b.y + b.h * 0.66;
    }
    if (item.kind === 'plant') {
      return b.y + b.h * 0.80;
    }
    if (item.kind === 'sofa') {
      return b.y + b.h * 0.54;
    }
    return b.y + b.h * 0.50;
  }

  private drawItemLabel(item: PlacedItem, b: Bounds): void {
    if (b.w < 42 || b.h < 20) {
      return;
    }
    let pillW = item.name.length * 9 + 8;
    let pillH = 15;
    if (pillW > b.w - 2) {
      return;
    }
    let y = this.labelY(item, b);
    let x = b.x + b.w / 2 - pillW / 2;
    this.roundRectPath(x, y - pillH / 2, pillW, pillH, 4);
    this.ctx.fillStyle = 'rgba(255,253,249,0.80)';
    this.ctx.fill();
    this.ctx.fillStyle = '#26394A';
    this.ctx.font = this.fontPx(9);
    this.ctx.textAlign = 'center';
    this.ctx.textBaseline = 'middle';
    this.ctx.fillText(item.name, b.x + b.w / 2, y);
  }

  private drawItem(item: PlacedItem, b: Bounds, warn: boolean): void {
    let kind = DesignData.kind(item.kind);
    let fill = kind === undefined ? Theme.SURFACE_LOW : kind.fill;
    let stroke = kind === undefined ? Theme.MUTED : kind.stroke;
    let x = b.x;
    let y = b.y;
    let w = b.w;
    let h = b.h;
    this.ctx.save();

    // 轻阴影
    this.ctx.fillStyle = 'rgba(31,44,55,0.10)';
    this.roundRectPath(x + 2, y + 3, w, h, Math.min(9, Math.min(w, h) / 4));
    this.ctx.fill();

    if (item.kind === 'bed') {
      this.fillAndStroke(x, y, w, h, Math.min(9, w * 0.12), fill, stroke);
      this.fillAndStroke(x + w * 0.12, y + h * 0.05, w * 0.76, h * 0.22, 6, '#F8FBFE', stroke);
      this.ctx.beginPath();
      this.ctx.moveTo(x + 3, y + h * 0.34);
      this.ctx.lineTo(x + w - 3, y + h * 0.34);
      this.ctx.strokeStyle = stroke;
      this.ctx.lineWidth = 1;
      this.ctx.stroke();
    } else if (item.kind === 'desk') {
      this.fillAndStroke(x, y, w, h, 8, fill, stroke);
      this.ctx.strokeStyle = stroke;
      this.ctx.lineWidth = 1;
      this.ctx.beginPath();
      this.ctx.moveTo(x + w * 0.18, y + h * 0.72);
      this.ctx.lineTo(x + w * 0.82, y + h * 0.72);
      this.ctx.stroke();
    } else if (item.kind === 'chair') {
      this.fillAndStroke(x, y, w, h, Math.min(w, h) / 4, fill, stroke);
      this.ctx.beginPath();
      this.ctx.arc(x + w / 2, y + h / 2, Math.min(w, h) * 0.18, 0, Math.PI * 2);
      this.ctx.strokeStyle = stroke;
      this.ctx.lineWidth = 1;
      this.ctx.stroke();
    } else if (item.kind === 'wardrobe') {
      this.fillAndStroke(x, y, w, h, 7, fill, stroke);
      this.ctx.beginPath();
      this.ctx.moveTo(x + w / 2, y + 4);
      this.ctx.lineTo(x + w / 2, y + h - 4);
      this.ctx.strokeStyle = stroke;
      this.ctx.lineWidth = 1;
      this.ctx.stroke();
      this.ctx.beginPath();
      this.ctx.moveTo(x + w / 2 - 5, y + h * 0.45);
      this.ctx.lineTo(x + w / 2 - 5, y + h * 0.62);
      this.ctx.moveTo(x + w / 2 + 5, y + h * 0.45);
      this.ctx.lineTo(x + w / 2 + 5, y + h * 0.62);
      this.ctx.stroke();
    } else if (item.kind === 'bookshelf') {
      this.fillAndStroke(x, y, w, h, 5, fill, stroke);
      this.ctx.strokeStyle = stroke;
      this.ctx.lineWidth = 1;
      for (let i = 1; i <= 2; i++) {
        let sy = y + h * i / 3;
        this.ctx.beginPath();
        this.ctx.moveTo(x + 4, sy);
        this.ctx.lineTo(x + w - 4, sy);
        this.ctx.stroke();
      }
    } else if (item.kind === 'plant') {
      let radius = Math.min(w, h) * 0.46;
      this.ctx.beginPath();
      this.ctx.arc(x + w / 2, y + h / 2, radius, 0, Math.PI * 2);
      this.ctx.fillStyle = '#8FBF9D';
      this.ctx.fill();
      this.ctx.strokeStyle = stroke;
      this.ctx.lineWidth = 1.4;
      this.ctx.stroke();
      this.ctx.beginPath();
      this.ctx.arc(x + w / 2, y + h / 2, radius * 0.52, 0, Math.PI * 2);
      this.ctx.fillStyle = '#4F8F68';
      this.ctx.fill();
      this.ctx.strokeStyle = 'rgba(255,255,255,0.65)';
      this.ctx.lineWidth = 1;
      this.ctx.beginPath();
      this.ctx.moveTo(x + w / 2 - radius * 0.45, y + h / 2);
      this.ctx.lineTo(x + w / 2 + radius * 0.45, y + h / 2);
      this.ctx.moveTo(x + w / 2, y + h / 2 - radius * 0.45);
      this.ctx.lineTo(x + w / 2, y + h / 2 + radius * 0.45);
      this.ctx.stroke();
    } else if (item.kind === 'display') {
      this.fillAndStroke(x, y, w, h, 6, fill, stroke);
      this.ctx.strokeStyle = stroke;
      this.ctx.lineWidth = 1;
      this.ctx.beginPath();
      this.ctx.moveTo(x + w * 0.14, y + h * 0.28);
      this.ctx.lineTo(x + w * 0.86, y + h * 0.28);
      this.ctx.lineTo(x + w * 0.86, y + h * 0.72);
      this.ctx.lineTo(x + w * 0.14, y + h * 0.72);
      this.ctx.closePath();
      this.ctx.stroke();
      this.ctx.beginPath();
      this.ctx.moveTo(x + w * 0.28, y + h * 0.42);
      this.ctx.lineTo(x + w * 0.52, y + h * 0.42);
      this.ctx.moveTo(x + w * 0.28, y + h * 0.56);
      this.ctx.lineTo(x + w * 0.62, y + h * 0.56);
      this.ctx.stroke();
    } else if (item.kind === 'sofa') {
      this.fillAndStroke(x, y, w, h, 10, fill, stroke);
      this.ctx.strokeStyle = stroke;
      this.ctx.lineWidth = 1;
      this.ctx.beginPath();
      this.ctx.moveTo(x + 10, y + h * 0.34);
      this.ctx.lineTo(x + w - 10, y + h * 0.34);
      this.ctx.moveTo(x + w / 2, y + h * 0.34);
      this.ctx.lineTo(x + w / 2, y + h - 7);
      this.ctx.stroke();
      this.ctx.beginPath();
      this.ctx.moveTo(x + w * 0.10, y + h * 0.34);
      this.ctx.lineTo(x + w * 0.10, y + h - 8);
      this.ctx.moveTo(x + w * 0.90, y + h * 0.34);
      this.ctx.lineTo(x + w * 0.90, y + h - 8);
      this.ctx.stroke();
    } else {
      this.fillAndStroke(x, y, w, h, 6, fill, stroke);
    }

    if (warn) {
      this.roundRectPath(x, y, w, h, 6);
      this.ctx.strokeStyle = Theme.RED;
      this.ctx.lineWidth = 2.2;
      this.ctx.stroke();
    }

    this.drawItemLabel(item, b);
    this.ctx.restore();
  }

  private drawSelection(b: Bounds): void {
    this.ctx.save();
    this.ctx.strokeStyle = Theme.ORANGE;
    this.ctx.lineWidth = 2.2;
    this.ctx.setLineDash([5, 3]);
    this.roundRectPath(b.x, b.y, b.w, b.h, 6);
    this.ctx.stroke();
    this.ctx.setLineDash([]);
    let pulse = this.pulseTick > 0 ? Math.sin((this.pulseTick / 16) * Math.PI) : 0;
    let radius = 3.2 + pulse * 1.3;
    this.ctx.fillStyle = '#FFFFFF';
    this.ctx.strokeStyle = Theme.ORANGE;
    this.ctx.lineWidth = 1.7;
    this.ctx.beginPath();
    this.ctx.arc(b.x, b.y, radius, 0, Math.PI * 2);
    this.ctx.fill();
    this.ctx.stroke();
    this.ctx.beginPath();
    this.ctx.arc(b.x + b.w, b.y, radius, 0, Math.PI * 2);
    this.ctx.fill();
    this.ctx.stroke();
    this.ctx.beginPath();
    this.ctx.arc(b.x, b.y + b.h, radius, 0, Math.PI * 2);
    this.ctx.fill();
    this.ctx.stroke();
    this.ctx.beginPath();
    this.ctx.arc(b.x + b.w, b.y + b.h, radius, 0, Math.PI * 2);
    this.ctx.fill();
    this.ctx.stroke();
    this.ctx.restore();
  }

  private computeFit(plan: BasePlan): void {
    let pad = 28;
    let availW = this.canvasW - pad * 2;
    let availH = this.canvasH - pad * 2;
    if (availW < 1 || availH < 1) {
      this.fitScale = 1;
      return;
    }
    this.fitScale = Math.min(availW / plan.width, availH / plan.height);
    this.roomW = plan.width * this.fitScale;
    this.roomH = plan.height * this.fitScale;
    this.originX = (this.canvasW - this.roomW) / 2;
    this.originY = (this.canvasH - this.roomH) / 2 + 4;
  }

  private drawWalls(plan: BasePlan): void {
    let ox = this.originX;
    let oy = this.originY;
    let rw = this.roomW;
    let rh = this.roomH;
    let wallColor = DesignStore.edgeWasHit() ? Theme.RED : plan.wallColor;
    let doorLeft = ox + plan.doorStart * this.fitScale;
    let doorRight = ox + (plan.doorStart + plan.doorWidth) * this.fitScale;
    if (doorLeft < ox) {
      doorLeft = ox;
    }
    if (doorRight > ox + rw) {
      doorRight = ox + rw;
    }
    this.ctx.strokeStyle = wallColor;
    this.ctx.lineWidth = DesignStore.edgeWasHit() ? 4 : 3;
    this.ctx.beginPath();
    this.ctx.moveTo(ox, oy);
    this.ctx.lineTo(ox + rw, oy);
    this.ctx.moveTo(ox, oy);
    this.ctx.lineTo(ox, oy + rh);
    this.ctx.moveTo(ox + rw, oy);
    this.ctx.lineTo(ox + rw, oy + rh);
    this.ctx.moveTo(ox, oy + rh);
    this.ctx.lineTo(doorLeft, oy + rh);
    this.ctx.moveTo(doorRight, oy + rh);
    this.ctx.lineTo(ox + rw, oy + rh);
    this.ctx.stroke();

    if (DesignStore.edgeWasHit()) {
      this.ctx.strokeStyle = 'rgba(178,74,59,0.35)';
      this.ctx.lineWidth = 7;
      this.ctx.strokeRect(ox - 2, oy - 2, rw + 4, rh + 4);
    }

    if (plan.doorWidth > 0) {
      this.ctx.fillStyle = Theme.SUB;
      this.ctx.font = this.fontPx(9);
      this.ctx.textAlign = 'center';
      this.ctx.textBaseline = 'top';
      this.ctx.fillText('入口', (doorLeft + doorRight) / 2, oy + rh + 6);
    }
  }

  private drawEmptyHint(): void {
    this.ctx.fillStyle = 'rgba(31,44,55,0.42)';
    this.ctx.font = this.fontPx(11);
    this.ctx.textAlign = 'center';
    this.ctx.textBaseline = 'middle';
    this.ctx.fillText('从下方物件库点选物品，开始布置', this.originX + this.roomW / 2,
      this.originY + this.roomH / 2 - 9);
    this.ctx.font = this.fontPx(9);
    this.ctx.fillStyle = 'rgba(31,44,55,0.32)';
    this.ctx.fillText('拖动调整位置，双指缩放大小', this.originX + this.roomW / 2,
      this.originY + this.roomH / 2 + 12);
  }

  private draw(): void {
    if (!this.canvasReady || this.canvasW < 40 || this.canvasH < 40) {
      return;
    }
    let ctx = this.ctx;
    ctx.clearRect(0, 0, this.canvasW, this.canvasH);
    ctx.fillStyle = '#FBF8F1';
    ctx.fillRect(0, 0, this.canvasW, this.canvasH);
    if (!DesignStore.isEditing()) {
      return;
    }
    let plan = DesignStore.activePlan();
    if (plan === undefined) {
      return;
    }
    this.computeFit(plan);
    let ox = this.originX;
    let oy = this.originY;
    let rw = this.roomW;
    let rh = this.roomH;
    let scale = this.fitScale;

    ctx.save();
    ctx.fillStyle = Theme.SUB;
    ctx.font = this.fontPx(10);
    ctx.textAlign = 'left';
    ctx.textBaseline = 'alphabetic';
    ctx.fillText(`${plan.width.toFixed(1)} × ${plan.height.toFixed(1)} m`, ox, oy - 9);

    // 地面与阴影
    ctx.fillStyle = 'rgba(31,44,55,0.10)';
    ctx.fillRect(ox + 4, oy + 5, rw, rh);

    ctx.save();
    ctx.beginPath();
    ctx.rect(ox, oy, rw, rh);
    ctx.clip();
    ctx.fillStyle = plan.floorColor;
    ctx.fillRect(ox, oy, rw, rh);

    // 0.5 m 网格与 1 m 主网格
    let d = 0.5;
    let gridIndex = 1;
    while (d < plan.width - 0.001) {
      let major = gridIndex % 2 === 0;
      ctx.strokeStyle = major ? 'rgba(36,68,95,0.13)' : 'rgba(36,68,95,0.06)';
      ctx.lineWidth = major ? 1 : 0.7;
      ctx.beginPath();
      ctx.moveTo(ox + d * scale, oy);
      ctx.lineTo(ox + d * scale, oy + rh);
      ctx.stroke();
      d += 0.5;
      gridIndex++;
    }
    d = 0.5;
    gridIndex = 1;
    while (d < plan.height - 0.001) {
      let major = gridIndex % 2 === 0;
      ctx.strokeStyle = major ? 'rgba(36,68,95,0.13)' : 'rgba(36,68,95,0.06)';
      ctx.lineWidth = major ? 1 : 0.7;
      ctx.beginPath();
      ctx.moveTo(ox, oy + d * scale);
      ctx.lineTo(ox + rw, oy + d * scale);
      ctx.stroke();
      d += 0.5;
      gridIndex++;
    }

    let items = DesignStore.activeItems();
    if (items.length === 0) {
      this.drawEmptyHint();
    }

    let overlaps = LayoutEngine.overlaps(items);
    let overlapIds: string[] = [];
    for (let i = 0; i < overlaps.length; i++) {
      if (overlapIds.indexOf(overlaps[i].aId) < 0) {
        overlapIds.push(overlaps[i].aId);
      }
      if (overlapIds.indexOf(overlaps[i].bId) < 0) {
        overlapIds.push(overlaps[i].bId);
      }
    }

    for (let i = 0; i < items.length; i++) {
      let b = this.itemBoundsPx(items[i], ox, oy, scale);
      this.drawItem(items[i], b, overlapIds.indexOf(items[i].id) >= 0);
    }

    // 重叠区域
    for (let i = 0; i < overlaps.length; i++) {
      let o = overlaps[i];
      let x = ox + o.x * scale;
      let y = oy + o.y * scale;
      let w = o.w * scale;
      let h = o.h * scale;
      ctx.fillStyle = 'rgba(178,74,59,0.18)';
      ctx.fillRect(x, y, w, h);
      ctx.strokeStyle = 'rgba(178,74,59,0.55)';
      ctx.lineWidth = 1;
      ctx.setLineDash([4, 3]);
      ctx.strokeRect(x, y, w, h);
      ctx.setLineDash([]);
    }

    // 选中框
    let selected = DesignStore.selectedItem();
    if (selected !== null) {
      let b = this.itemBoundsPx(selected, ox, oy, scale);
      this.drawSelection(b);
    }
    ctx.restore();

    // 墙体与入口
    this.drawWalls(plan);
    ctx.restore();
  }

  // ---------- 手势与坐标 ----------

  private toPlanX(px: number): number {
    if (this.fitScale <= 0) {
      return 0;
    }
    return (px - this.originX) / this.fitScale;
  }

  private toPlanY(py: number): number {
    if (this.fitScale <= 0) {
      return 0;
    }
    return (py - this.originY) / this.fitScale;
  }

  private handleTouchDown(x: number, y: number): void {
    if (!DesignStore.isEditing()) {
      return;
    }
    let plan = DesignStore.activePlan();
    if (plan === undefined) {
      return;
    }
    this.computeFit(plan);
    let mx = this.toPlanX(x);
    let my = this.toPlanY(y);
    DesignStore.selectAt(mx, my);
    this.rev = this.rev + 1;
    this.draw();
    this.startSelectionPulse();
  }

  private startPan(): void {
    let plan = DesignStore.activePlan();
    if (plan === undefined) {
      return;
    }
    this.computeFit(plan);
    if (this.pinchActive || !DesignStore.isPointOnSelected(this.toPlanX(this.downX), this.toPlanY(this.downY))) {
      this.panActive = false;
      return;
    }
    if (!DesignStore.isGestureActive()) {
      DesignStore.beginGesture();
    }
    this.panActive = true;
  }

  private updatePan(offsetX: number, offsetY: number): void {
    if (!this.panActive || this.pinchActive || this.fitScale <= 0) {
      return;
    }
    DesignStore.dragSelectedBy(offsetX / this.fitScale, offsetY / this.fitScale);
    this.draw();
  }

  private endPan(): void {
    this.panActive = false;
    if (!this.pinchActive) {
      this.finishGesture();
    }
  }

  private startPinch(): void {
    if (!DesignStore.isEditing() || DesignStore.selectedItemId().length === 0) {
      this.pinchActive = false;
      return;
    }
    let plan = DesignStore.activePlan();
    if (plan === undefined) {
      return;
    }
    this.computeFit(plan);
    this.pinchActive = true;
    if (!DesignStore.isGestureActive()) {
      DesignStore.beginGesture();
    }
  }

  private updatePinch(scale: number): void {
    if (!this.pinchActive || this.fitScale <= 0) {
      return;
    }
    DesignStore.scaleSelectedByGesture(scale);
    this.draw();
  }

  private endPinch(): void {
    this.pinchActive = false;
    if (!this.panActive) {
      this.finishGesture();
    }
  }

  private finishGesture(): void {
    if (!DesignStore.isGestureActive()) {
      return;
    }
    DesignStore.endGesture();
    this.rev = this.rev + 1;
    this.draw();
    this.startSelectionPulse();
    this.showFeedback();
  }

  @Builder
  kindChip(kind: ItemKind) {
    Column() {
      Row()
        .width(34)
        .height(22)
        .backgroundColor(kind.fill)
        .border({ width: 1, color: kind.stroke })
        .borderRadius(kind.id === 'plant' ? 12 : 5)
      Text(kind.name)
        .fontSize(10)
        .fontColor(Theme.INK)
        .margin({ top: 5 })
    }
    .width(62)
    .height(52)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(Theme.SURFACE)
    .borderRadius(12)
    .border({ width: 1, color: Theme.LINE })
    .onClick(() => {
      this.addKind(kind.id);
    })
  }

  build() {
    Stack() {
      Column() {
        Row() {
          Text('‹ 方案库')
            .fontSize(13)
            .fontColor(Theme.SUB)
            .padding({ right: 8, top: 8, bottom: 8 })
            .onClick(() => {
              router.back();
            })

          TextInput({ text: this.schemeName, placeholder: '方案名称' })
            .layoutWeight(1)
            .height(38)
            .fontSize(14)
            .fontColor(Theme.INK)
            .placeholderColor(Theme.MUTED)
            .backgroundColor(Theme.BG)
            .borderRadius(10)
            .margin({ left: 4, right: 8 })
            .maxLength(DesignData.MAX_NAME_LENGTH)
            .onChange((value: string) => {
              this.editName(value);
            })

          Button(this.saving ? '保存中' : '保存')
            .height(36)
            .fontSize(12)
            .fontColor('#FFFFFF')
            .backgroundColor(Theme.NAVY)
            .borderRadius(10)
            .padding({ left: 12, right: 12 })
            .enabled(!this.saving)
            .onClick(() => {
              this.saveNow();
            })
        }
        .width('100%')
        .height(54)
        .padding({ left: 18, right: 18 })

        Row() {
          Text(this.planLabel())
            .fontSize(10)
            .fontColor(Theme.SUB)
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.overlapCount() > 0) {
            Tag({ text: `重叠 ${this.overlapCount()}`, bg: Theme.RED_SOFT, fg: Theme.RED, fontSize: 9 })
          }
          Tag({
            text: this.activeDirty() ? '未保存' : '已保存',
            bg: this.activeDirty() ? Theme.ORANGE_SOFT : Theme.GREEN_SOFT,
            fg: this.activeDirty() ? Theme.ORANGE : Theme.GREEN,
            fontSize: 9
          })
        }
        .width('100%')
        .padding({ left: 20, right: 18, top: 2, bottom: 4 })

        Stack() {
          Canvas(this.ctx)
            .width('100%')
            .height('100%')
            .onReady(() => {
              this.canvasReady = true;
              this.draw();
            })
            .onAreaChange((oldValue: Area, newValue: Area) => {
              let w = Number(newValue.width);
              let h = Number(newValue.height);
              if (w > 0 && h > 0) {
                this.canvasW = w;
                this.canvasH = h;
                this.draw();
              }
            })
            .onTouch((event: TouchEvent) => {
              if (event.type === TouchType.Down && event.touches.length === 1) {
                let t = event.touches[0];
                this.downX = t.x;
                this.downY = t.y;
                this.handleTouchDown(t.x, t.y);
              }
            })
            .gesture(
              GestureGroup(GestureMode.Parallel,
                PanGesture({ fingers: 1, direction: PanDirection.All, distance: 2 })
                  .onActionStart(() => {
                    this.startPan();
                  })
                  .onActionUpdate((event: GestureEvent) => {
                    this.updatePan(event.offsetX, event.offsetY);
                  })
                  .onActionEnd(() => {
                    this.endPan();
                  })
                  .onActionCancel(() => {
                    this.endPan();
                  }),
                PinchGesture({ fingers: 2, distance: 2 })
                  .onActionStart(() => {
                    this.startPinch();
                  })
                  .onActionUpdate((event: GestureEvent) => {
                    this.updatePinch(event.scale);
                  })
                  .onActionEnd(() => {
                    this.endPinch();
                  })
                  .onActionCancel(() => {
                    this.endPinch();
                  })
              )
            )
        }
        .layoutWeight(1)
        .width('auto')
        .margin({ left: 14, right: 14, top: 4, bottom: 6 })
        .backgroundColor('#FBF8F1')
        .borderRadius(18)
        .border({ width: 1, color: Theme.LINE })
        .clip(true)

        Row() {
          Text('物件库')
            .fontSize(12)
            .fontColor(Theme.INK)
            .fontWeight(FontWeight.Medium)
          Text('点按添加')
            .fontSize(9)
            .fontColor(Theme.MUTED)
            .margin({ left: 6 })
          Blank()
          Text(this.itemCountLabel())
            .fontSize(9)
            .fontColor(Theme.MUTED)
        }
        .width('100%')
        .padding({ left: 18, right: 18, top: 2, bottom: 4 })

        Scroll() {
          Row({ space: 8 }) {
            ForEach(DesignData.KINDS, (kind: ItemKind) => {
              this.kindChip(kind)
            }, (kind: ItemKind) => kind.id)
          }
          .padding({ left: 18, right: 18 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
        .height(58)

        Row({ space: 6 }) {
          Button('撤销')
            .layoutWeight(1)
            .height(38)
            .padding({ left: 0, right: 0 })
            .fontSize(11)
            .fontColor(this.undoEnabled() ? Theme.INK : Theme.MUTED)
            .backgroundColor(this.undoEnabled() ? Theme.SURFACE : Theme.SURFACE_LOW)
            .borderRadius(10)
            .border({ width: 1, color: this.undoEnabled() ? Theme.LINE : Theme.SURFACE_LOW })
            .enabled(this.undoEnabled())
            .onClick(() => {
              this.undoEdit();
            })
          Button('重做')
            .layoutWeight(1)
            .height(38)
            .padding({ left: 0, right: 0 })
            .fontSize(11)
            .fontColor(this.redoEnabled() ? Theme.INK : Theme.MUTED)
            .backgroundColor(this.redoEnabled() ? Theme.SURFACE : Theme.SURFACE_LOW)
            .borderRadius(10)
            .border({ width: 1, color: this.redoEnabled() ? Theme.LINE : Theme.SURFACE_LOW })
            .enabled(this.redoEnabled())
            .onClick(() => {
              this.redoEdit();
            })
          Button('缩小')
            .layoutWeight(1)
            .height(38)
            .padding({ left: 0, right: 0 })
            .fontSize(11)
            .fontColor(this.hasSelection() ? Theme.INK : Theme.MUTED)
            .backgroundColor(this.hasSelection() ? Theme.SURFACE : Theme.SURFACE_LOW)
            .borderRadius(10)
            .border({ width: 1, color: this.hasSelection() ? Theme.LINE : Theme.SURFACE_LOW })
            .enabled(this.hasSelection())
            .onClick(() => {
              this.scaleBy(0.9);
            })
          Button('放大')
            .layoutWeight(1)
            .height(38)
            .padding({ left: 0, right: 0 })
            .fontSize(11)
            .fontColor(this.hasSelection() ? Theme.INK : Theme.MUTED)
            .backgroundColor(this.hasSelection() ? Theme.SURFACE : Theme.SURFACE_LOW)
            .borderRadius(10)
            .border({ width: 1, color: this.hasSelection() ? Theme.LINE : Theme.SURFACE_LOW })
            .enabled(this.hasSelection())
            .onClick(() => {
              this.scaleBy(1.1);
            })
          Button('检查')
            .layoutWeight(1)
            .height(38)
            .padding({ left: 0, right: 0 })
            .fontSize(11)
            .fontColor(Theme.INK)
            .backgroundColor(Theme.SURFACE)
            .borderRadius(10)
            .border({ width: 1, color: Theme.LINE })
            .onClick(() => {
              this.prepareCheck();
            })
          Button('删除')
            .layoutWeight(1)
            .height(38)
            .padding({ left: 0, right: 0 })
            .fontSize(11)
            .fontColor(this.hasSelection() ? Theme.RED : Theme.MUTED)
            .backgroundColor(this.hasSelection() ? Theme.SURFACE : Theme.SURFACE_LOW)
            .borderRadius(10)
            .border({ width: 1, color: this.hasSelection() ? Theme.LINE : Theme.SURFACE_LOW })
            .enabled(this.hasSelection())
            .onClick(() => {
              this.deleteCurrent();
            })
        }
        .width('100%')
        .padding({ left: 18, right: 18, top: 4 })

        Text(this.selectedSummary())
          .fontSize(10)
          .fontColor(this.hasSelection() ? Theme.INK : Theme.SUB)
          .lineHeight(16)
          .width('100%')
          .padding({ left: 18, right: 18, top: 8, bottom: 10 })
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Theme.BG)

      if (this.showCheck) {
        Column() {
          Column() {
            Text('布局检查')
              .fontSize(17)
              .fontColor(Theme.INK)
              .fontWeight(FontWeight.Bold)
              .width('100%')
            Text(this.checkMessage)
              .fontSize(12)
              .fontColor(Theme.SUB)
              .lineHeight(21)
              .width('100%')
              .margin({ top: 12 })
            Button('知道了')
              .width('100%')
              .height(42)
              .fontSize(13)
              .fontColor('#FFFFFF')
              .backgroundColor(Theme.NAVY)
              .borderRadius(11)
              .margin({ top: 18 })
              .onClick(() => {
                this.showCheck = false;
              })
          }
          .width('84%')
          .padding(20)
          .backgroundColor(Theme.SURFACE)
          .borderRadius(18)
          .border({ width: 1, color: Theme.LINE })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor('#B31F2C37')
        .transition(TransitionEffect.OPACITY.animation({ duration: 180, curve: Curve.EaseOut }))
      }
    }
    .width('100%')
    .height('100%')
  }
}



