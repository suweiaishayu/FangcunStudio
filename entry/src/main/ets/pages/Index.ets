import { common } from '@kit.AbilityKit';
import { promptAction, router } from '@kit.ArkUI';
import { Theme } from '../common/Theme';
import { SchemePreview } from '../components/SchemePreview';
import { EmptyHint, Tag } from '../components/UiKit';
import { DesignData } from '../model/DesignData';
import { EditorDraft, Scheme } from '../model/DesignTypes';
import { DesignStore } from '../service/DesignStore';

@Entry
@Component
struct Index {
  @State ready: boolean = false;
  @StorageLink('designRev') designRev: number = 0;
  @StorageLink('schemeCount') schemeCount: number = 0;
  @StorageLink('draftDirty') draftDirty: boolean = false;

  aboutToAppear(): void {
    let context = getContext(this) as common.UIAbilityContext;
    DesignStore.init(context).then(() => {
      this.ready = true;
      DesignStore.sync();
    });
  }

  onPageShow(): void {
    if (this.ready) {
      DesignStore.sync();
    }
  }

  private planName(planId: string): string {
    let plan = DesignData.plan(planId);
    return plan === undefined ? '未知底图' : plan.name;
  }

  private formatTime(ts: number): string {
    let d = new Date(ts);
    let m = d.getMonth() + 1;
    let day = d.getDate();
    let hh = d.getHours();
    let mm = d.getMinutes();
    let mText = m < 10 ? `0${m}` : `${m}`;
    let dText = day < 10 ? `0${day}` : `${day}`;
    let hText = hh < 10 ? `0${hh}` : `${hh}`;
    let minText = mm < 10 ? `0${mm}` : `${mm}`;
    return `${mText}-${dText} ${hText}:${minText}`;
  }

  private draftInfo(): EditorDraft | null {
    return DesignStore.getDraftInfo();
  }

  private draftTitle(): string {
    let draft = this.draftInfo();
    if (draft === null) {
      return '';
    }
    return draft.schemeName.trim().length > 0 ? draft.schemeName : '未命名草稿';
  }

  private draftSubtitle(): string {
    let draft = this.draftInfo();
    if (draft === null) {
      return '';
    }
    return `${this.planName(draft.planId)} · ${draft.items.length} 个物件`;
  }

  private doOpen(id: string): void {
    DesignStore.openScheme(id).then((ok: boolean) => {
      if (ok) {
        router.pushUrl({ url: Theme.PAGE_EDITOR });
      } else {
        let msg = DesignStore.takeFeedback();
        promptAction.showToast({ message: msg.length > 0 ? msg : '方案打开失败' });
      }
    });
  }

  private openScheme(id: string): void {
    if (DesignStore.hasDirtyDraft()) {
      AlertDialog.show({
        title: '覆盖草稿？',
        message: '当前有未保存的编辑草稿，打开其他方案会覆盖它。',
        autoCancel: true,
        alignment: DialogAlignment.Center,
        primaryButton: {
          value: '取消',
          action: () => {
          }
        },
        secondaryButton: {
          value: '继续打开',
          fontColor: Theme.ORANGE,
          action: () => {
            this.doOpen(id);
          }
        }
      });
      return;
    }
    this.doOpen(id);
  }

  private createNew(): void {
    if (DesignStore.hasDirtyDraft()) {
      AlertDialog.show({
        title: '覆盖草稿？',
        message: '当前有未保存的编辑草稿，新建空间会覆盖它。',
        autoCancel: true,
        alignment: DialogAlignment.Center,
        primaryButton: {
          value: '取消',
          action: () => {
          }
        },
        secondaryButton: {
          value: '继续新建',
          fontColor: Theme.ORANGE,
          action: () => {
            router.pushUrl({ url: Theme.PAGE_NEW });
          }
        }
      });
      return;
    }
    router.pushUrl({ url: Theme.PAGE_NEW });
  }

  private resume(): void {
    if (DesignStore.resumeDraft()) {
      router.pushUrl({ url: Theme.PAGE_EDITOR });
    }
  }

  private confirmDelete(scheme: Scheme): void {
    AlertDialog.show({
      title: '删除方案',
      message: `确定删除「${scheme.name}」吗？删除后无法恢复。`,
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
        fontColor: Theme.RED,
        action: () => {
          this.removeScheme(scheme.id);
        }
      }
    });
  }

  private removeScheme(id: string): void {
    DesignStore.deleteScheme(id).then((ok: boolean) => {
      promptAction.showToast({ message: ok ? '方案已删除' : '删除失败，请重试' });
    });
  }

  @Builder
  schemeCard(scheme: Scheme) {
    Row() {
      SchemePreview({ scheme: scheme })

      Column() {
        Row() {
          Text(scheme.name)
            .fontSize(16)
            .fontColor(Theme.INK)
            .fontWeight(FontWeight.Medium)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          Tag({ text: `${scheme.items.length} 件`, bg: Theme.SURFACE_LOW, fg: Theme.SUB, fontSize: 9 })
        }
        .width('100%')

        Text(`${this.planName(scheme.planId)} · 最近修改 ${this.formatTime(scheme.updatedAt)}`)
          .fontSize(10)
          .fontColor(Theme.SUB)
          .margin({ top: 7 })
          .maxLines(2)

        Row() {
          Button('打开编辑')
            .height(32)
            .fontSize(11)
            .fontColor('#FFFFFF')
            .backgroundColor(Theme.NAVY)
            .borderRadius(9)
            .onClick(() => {
              this.openScheme(scheme.id);
            })
          Blank()
          Text('删除')
            .fontSize(11)
            .fontColor(Theme.RED)
            .padding({ left: 8, top: 6, bottom: 6 })
            .onClick(() => {
              this.confirmDelete(scheme);
            })
        }
        .width('100%')
        .margin({ top: 10 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 12 })
    }
    .width('100%')
    .padding(14)
    .backgroundColor(Theme.SURFACE)
    .borderRadius(18)
    .border({ width: 1, color: Theme.LINE })
    .margin({ bottom: 12 })
  }

  build() {
    Column() {
      Column() {
        Row() {
          Column() {
            Text('FANGCUN STUDIO')
              .fontSize(8)
              .fontColor(Theme.MUTED)
              .letterSpacing(1.8)
            Text('方寸造物')
              .fontSize(28)
              .fontColor(Theme.INK)
              .fontWeight(FontWeight.Bold)
              .letterSpacing(2)
              .margin({ top: 4 })
            Text('在方寸之间，布置想要的生活。')
              .fontSize(11)
              .fontColor(Theme.SUB)
              .margin({ top: 5 })
          }
          .alignItems(HorizontalAlign.Start)

          Blank()

          Image($r('app.media.app_icon'))
            .width(54)
            .height(54)
            .borderRadius(16)
        }
        .width('100%')

        Row({ space: 8 }) {
          Tag({ text: `底图 ${DesignData.PLANS.length}`, bg: Theme.NAVY_SOFT, fg: Theme.NAVY, fontSize: 9 })
          Tag({ text: `物件 ${DesignData.KINDS.length}`, bg: Theme.ORANGE_SOFT, fg: Theme.ORANGE, fontSize: 9 })
          Tag({ text: `方案 ${this.schemeCount}`, bg: Theme.GREEN_SOFT, fg: Theme.GREEN, fontSize: 9 })
        }
        .width('100%')
        .margin({ top: 14 })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 18, bottom: 14 })
      .backgroundColor(Theme.SURFACE)
      .border({ width: { bottom: 1 }, color: Theme.LINE })

      if (this.ready) {
        Scroll() {
          Column() {
            if (this.draftDirty && this.draftInfo() !== null) {
              Row() {
                Column() {
                  Row() {
                    Text('●')
                      .fontSize(8)
                      .fontColor(Theme.ORANGE)
                    Text('上次编辑还在')
                      .fontSize(10)
                      .fontColor(Theme.ORANGE)
                      .margin({ left: 5 })
                  }
                  Text(this.draftTitle())
                    .fontSize(16)
                    .fontColor(Theme.INK)
                    .fontWeight(FontWeight.Medium)
                    .margin({ top: 6 })
                  Text(this.draftSubtitle())
                    .fontSize(10)
                    .fontColor(Theme.SUB)
                    .margin({ top: 4 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Button('继续编辑')
                  .height(36)
                  .fontSize(12)
                  .fontColor('#FFFFFF')
                  .backgroundColor(Theme.ORANGE)
                  .borderRadius(10)
                  .onClick(() => {
                    this.resume();
                  })
              }
              .width('100%')
              .padding(14)
              .backgroundColor(Theme.ORANGE_SOFT)
              .borderRadius(16)
              .border({ width: 1, color: '#EBC9B5' })
              .margin({ bottom: 16 })
            }

            Row() {
              Column() {
                Text('我的空间方案')
                  .fontSize(18)
                  .fontColor(Theme.INK)
                  .fontWeight(FontWeight.Bold)
                Text('打开方案继续编辑，或新建一个空间')
                  .fontSize(10)
                  .fontColor(Theme.SUB)
                  .margin({ top: 4 })
              }
              .alignItems(HorizontalAlign.Start)

              Blank()

              Button('新建方案')
                .height(36)
                .fontSize(12)
                .fontColor('#FFFFFF')
                .backgroundColor(Theme.NAVY)
                .borderRadius(10)
                .onClick(() => {
                  this.createNew();
                })
            }
            .width('100%')
            .margin({ bottom: 12 })

            if (this.schemeCount === 0) {
              Column() {
                EmptyHint({
                  glyph: '□',
                  title: '还没有空间方案',
                  detail: '选一张底图，添加几个物件，保存成第一份可重新编辑的方案。'
                })
                Button('新建第一个方案')
                  .height(44)
                  .fontSize(13)
                  .fontColor('#FFFFFF')
                  .backgroundColor(Theme.NAVY)
                  .borderRadius(12)
                  .onClick(() => {
                    this.createNew();
                  })
              }
              .width('100%')
            } else {
              ForEach(DesignStore.schemesList(), (scheme: Scheme) => {
                this.schemeCard(scheme)
              }, (scheme: Scheme) => `${scheme.id}_${scheme.updatedAt}_${this.designRev}`)
            }

            Text('方案保存在本机 RDB；未保存的修改会保留在草稿里，退出应用后仍可继续。')
              .fontSize(10)
              .fontColor(Theme.MUTED)
              .lineHeight(17)
              .width('100%')
              .textAlign(TextAlign.Center)
              .margin({ top: 4, bottom: 8 })
          }
          .width('100%')
          .padding({ left: 18, right: 18, top: 18, bottom: 26 })
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      } else {
        Column() {
          LoadingProgress()
            .width(36)
            .height(36)
            .color(Theme.NAVY)
          Text('正在载入方案库与草稿…')
            .fontSize(12)
            .fontColor(Theme.SUB)
            .margin({ top: 14 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.BG)
  }
}
