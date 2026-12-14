import { promptAction, router } from '@kit.ArkUI';
import { Theme } from '../common/Theme';
import { PlanThumb } from '../components/SchemePreview';
import { Tag } from '../components/UiKit';
import { DesignData } from '../model/DesignData';
import { BasePlan } from '../model/DesignTypes';
import { DesignStore } from '../service/DesignStore';

@Entry
@Component
struct NewSchemePage {
  @State schemeName: string = '';
  @State selectedPlanId: string = DesignData.PLANS[0].id;
  @State busy: boolean = false;

  private choose(planId: string): void {
    this.selectedPlanId = planId;
  }

  private start(): void {
    if (this.busy) {
      return;
    }
    let name = this.schemeName.trim();
    if (name.length === 0) {
      promptAction.showToast({ message: '请先给方案起个名字' });
      return;
    }
    this.busy = true;
    DesignStore.startNew(this.selectedPlanId, name).then((ok: boolean) => {
      this.busy = false;
      if (ok) {
        router.replaceUrl({ url: Theme.PAGE_EDITOR });
      } else {
        let msg = DesignStore.takeFeedback();
        promptAction.showToast({ message: msg.length > 0 ? msg : '创建失败，请重试' });
      }
    });
  }

  @Builder
  planCard(plan: BasePlan) {
    Row() {
      PlanThumb({ plan: plan })

      Column() {
        Row() {
          Text(plan.name)
            .fontSize(16)
            .fontColor(Theme.INK)
            .fontWeight(FontWeight.Medium)
          Blank()
          if (this.selectedPlanId === plan.id) {
            Tag({ text: '已选', bg: Theme.NAVY_SOFT, fg: Theme.NAVY, fontSize: 9 })
          }
        }
        .width('100%')

        Text(plan.description)
          .fontSize(10)
          .fontColor(Theme.SUB)
          .lineHeight(17)
          .margin({ top: 6 })
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(`${plan.width} m × ${plan.height} m`)
          .fontSize(10)
          .fontColor(Theme.NAVY)
          .fontWeight(FontWeight.Medium)
          .margin({ top: 8 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 12 })
    }
    .width('100%')
    .padding(14)
    .backgroundColor(Theme.SURFACE)
    .borderRadius(16)
    .border({
      width: this.selectedPlanId === plan.id ? 2 : 1,
      color: this.selectedPlanId === plan.id ? Theme.NAVY : Theme.LINE
    })
    .margin({ bottom: 10 })
    .onClick(() => {
      this.choose(plan.id);
    })
  }

  build() {
    Column() {
      Row() {
        Text('取消')
          .fontSize(14)
          .fontColor(Theme.SUB)
          .padding({ top: 8, bottom: 8, right: 8 })
          .onClick(() => {
            router.back();
          })
        Text('新建空间')
          .fontSize(18)
          .fontColor(Theme.INK)
          .fontWeight(FontWeight.Medium)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        Text('')
          .fontSize(14)
          .width(40)
      }
      .width('100%')
      .height(54)
      .padding({ left: 18, right: 18 })

      Scroll() {
        Column() {
          Text('先给方案命名，再选择一张空间底图。进入编辑器后，从物件库里点选物件即可开始布置。')
            .fontSize(11)
            .fontColor(Theme.SUB)
            .lineHeight(19)
            .width('100%')

          Column() {
            Text('方案名称')
              .fontSize(11)
              .fontColor(Theme.SUB)
              .width('100%')
            TextInput({ text: this.schemeName, placeholder: '例如：宿舍·阅读角' })
              .width('100%')
              .height(46)
              .fontSize(14)
              .fontColor(Theme.INK)
              .placeholderColor(Theme.MUTED)
              .backgroundColor(Theme.BG)
              .borderRadius(12)
              .margin({ top: 8 })
              .maxLength(DesignData.MAX_NAME_LENGTH)
              .onChange((value: string) => {
                this.schemeName = value;
              })
            Text(`最多 ${DesignData.MAX_NAME_LENGTH} 个字符`)
              .fontSize(9)
              .fontColor(Theme.MUTED)
              .width('100%')
              .margin({ top: 6 })
          }
          .width('100%')
          .padding(16)
          .backgroundColor(Theme.SURFACE)
          .borderRadius(16)
          .border({ width: 1, color: Theme.LINE })
          .margin({ top: 14 })

          Row() {
            Text('选择底图')
              .fontSize(15)
              .fontColor(Theme.INK)
              .fontWeight(FontWeight.Medium)
            Blank()
            Text(`${DesignData.PLANS.length} 种空间`)
              .fontSize(10)
              .fontColor(Theme.MUTED)
          }
          .width('100%')
          .margin({ top: 18, bottom: 10 })

          ForEach(DesignData.PLANS, (plan: BasePlan) => {
            this.planCard(plan)
          }, (plan: BasePlan) => plan.id)

          Text('底图会决定房间轮廓、入口位置和物件可移动的范围。')
            .fontSize(10)
            .fontColor(Theme.MUTED)
            .lineHeight(17)
            .width('100%')
            .margin({ top: 2 })
        }
        .width('100%')
        .padding({ left: 18, right: 18, top: 8, bottom: 24 })
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)

      Column() {
        Button(this.busy ? '创建中…' : '开始布置')
          .width('100%')
          .height(50)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .backgroundColor(Theme.NAVY)
          .borderRadius(14)
          .enabled(!this.busy)
          .onClick(() => {
            this.start();
          })
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 10, bottom: 18 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.BG)
  }
}
