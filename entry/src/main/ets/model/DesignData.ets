import { BasePlan, ItemKind, PlacedItem, Scheme } from './DesignTypes';

/** 静态数据：3 张底图、8 类物件、3 份预置方案 */
export class DesignData {
  static readonly MAX_ITEMS: number = 30;
  static readonly MAX_NAME_LENGTH: number = 20;
  static readonly MIN_SCALE: number = 0.5;
  static readonly MAX_SCALE: number = 2.0;
  static readonly OVERLAP_EPS: number = 0.02;

  static readonly PLANS: BasePlan[] = [
    {
      id: 'PLAN_DORM',
      name: '学生宿舍',
      description: '4.2 × 5.4 m 的宿舍房间，适合单人床、书桌和收纳家具。',
      width: 4.2,
      height: 5.4,
      floorColor: '#EEF3F8',
      wallColor: '#21364A',
      doorStart: 2.0,
      doorWidth: 0.9
    },
    {
      id: 'PLAN_BOOTH',
      name: '社团展位',
      description: '5.0 × 4.0 m 的开放式展位，适合展架、洽谈桌和绿植。',
      width: 5.0,
      height: 4.0,
      floorColor: '#F8F1E7',
      wallColor: '#3A2F25',
      doorStart: 1.8,
      doorWidth: 1.4
    },
    {
      id: 'PLAN_EVENT',
      name: '小型活动角',
      description: '7.0 × 5.0 m 的活动区域，适合沙发、分享桌和多把椅子。',
      width: 7.0,
      height: 5.0,
      floorColor: '#EEF4EC',
      wallColor: '#223A31',
      doorStart: 2.9,
      doorWidth: 1.2
    }
  ];

  static readonly KINDS: ItemKind[] = [
    {
      id: 'bed', name: '单人床', width: 1.2, height: 2.0,
      fill: '#DCE7F4', stroke: '#5C7C98', category: '宿舍家具'
    },
    {
      id: 'desk', name: '书桌', width: 1.2, height: 0.6,
      fill: '#F3E3CF', stroke: '#A67C4F', category: '桌类'
    },
    {
      id: 'chair', name: '椅子', width: 0.5, height: 0.5,
      fill: '#E4E9EE', stroke: '#7B8997', category: '座椅'
    },
    {
      id: 'wardrobe', name: '衣柜', width: 1.2, height: 0.6,
      fill: '#EBD9C5', stroke: '#9A7B5C', category: '收纳'
    },
    {
      id: 'bookshelf', name: '书架', width: 0.9, height: 0.35,
      fill: '#EFDAC0', stroke: '#96714A', category: '收纳'
    },
    {
      id: 'plant', name: '绿植', width: 0.55, height: 0.55,
      fill: '#DCEFE2', stroke: '#3E7C5A', category: '装饰'
    },
    {
      id: 'display', name: '展架', width: 1.0, height: 0.45,
      fill: '#E7E1F3', stroke: '#74619F', category: '展陈'
    },
    {
      id: 'sofa', name: '沙发', width: 1.4, height: 0.8,
      fill: '#F4D8CF', stroke: '#B46956', category: '座椅'
    }
  ];

  static plan(id: string): BasePlan | undefined {
    for (let i = 0; i < DesignData.PLANS.length; i++) {
      if (DesignData.PLANS[i].id === id) {
        return DesignData.PLANS[i];
      }
    }
    return undefined;
  }

  static kind(id: string): ItemKind | undefined {
    for (let i = 0; i < DesignData.KINDS.length; i++) {
      if (DesignData.KINDS[i].id === id) {
        return DesignData.KINDS[i];
      }
    }
    return undefined;
  }

  private static makeItem(id: string, kindId: string, x: number, y: number): PlacedItem {
    let kind = DesignData.kind(kindId);
    if (kind === undefined) {
      kind = DesignData.KINDS[0];
    }
    return PlacedItem.create(id, kind, x, y);
  }

  static seedSchemes(now: number): Scheme[] {
    let schemes: Scheme[] = [];

    let dorm = new Scheme();
    dorm.id = 'S_DORM_SEED';
    dorm.name = '宿舍·阅读角';
    dorm.planId = 'PLAN_DORM';
    dorm.items = [
      DesignData.makeItem('D1', 'bed', 0.75, 1.15),
      DesignData.makeItem('D2', 'desk', 3.35, 0.55),
      DesignData.makeItem('D3', 'chair', 3.35, 1.2),
      DesignData.makeItem('D4', 'wardrobe', 3.55, 4.75),
      DesignData.makeItem('D5', 'plant', 0.55, 4.85),
      DesignData.makeItem('D6', 'bookshelf', 1.45, 4.95)
    ];
    dorm.createdAt = now - 280000;
    dorm.updatedAt = now - 60000;
    schemes.push(dorm);

    let booth = new Scheme();
    booth.id = 'S_BOOTH_SEED';
    booth.name = '社团展位·招新角';
    booth.planId = 'PLAN_BOOTH';
    booth.items = [
      DesignData.makeItem('B1', 'display', 0.9, 0.9),
      DesignData.makeItem('B2', 'desk', 2.5, 1.4),
      DesignData.makeItem('B3', 'chair', 2.2, 2.15),
      DesignData.makeItem('B4', 'chair', 2.95, 2.15),
      DesignData.makeItem('B5', 'plant', 4.4, 0.75),
      DesignData.makeItem('B6', 'display', 4.1, 2.9)
    ];
    booth.createdAt = now - 260000;
    booth.updatedAt = now - 120000;
    schemes.push(booth);

    let event = new Scheme();
    event.id = 'S_EVENT_SEED';
    event.name = '活动角·分享会';
    event.planId = 'PLAN_EVENT';
    event.items = [
      DesignData.makeItem('E1', 'sofa', 1.25, 1.0),
      DesignData.makeItem('E2', 'desk', 3.5, 1.2),
      DesignData.makeItem('E3', 'chair', 2.95, 2.0),
      DesignData.makeItem('E4', 'chair', 3.55, 2.0),
      DesignData.makeItem('E5', 'chair', 4.15, 2.0),
      DesignData.makeItem('E6', 'plant', 6.0, 0.85),
      DesignData.makeItem('E7', 'bookshelf', 1.0, 3.6),
      DesignData.makeItem('E8', 'display', 5.9, 3.9)
    ];
    event.createdAt = now - 240000;
    event.updatedAt = now - 180000;
    schemes.push(event);

    return schemes;
  }
}
