import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { PlacedItem, Scheme } from '../model/DesignTypes';
import { DesignData } from '../model/DesignData';
import { DesignCodec } from './DesignCodec';

/**
 * RDB 方案库：schemes 表保存命名方案全部字段。
 * 读取时校验底图和物件，损坏的行被忽略，不影响其余方案。
 */
export class SchemeRepository {
  private static readonly DB_NAME: string = 'fangcun_studio.db';
  private static readonly TABLE: string = 'schemes';
  private static store: relationalStore.RdbStore | null = null;

  static async init(context: common.Context): Promise<boolean> {
    try {
      const config: relationalStore.StoreConfig = {
        name: SchemeRepository.DB_NAME,
        securityLevel: relationalStore.SecurityLevel.S1
      };
      SchemeRepository.store = await relationalStore.getRdbStore(context, config);
      await SchemeRepository.store.executeSql(
        'CREATE TABLE IF NOT EXISTS schemes (' +
          'id TEXT PRIMARY KEY, ' +
          'name TEXT NOT NULL, ' +
          'plan_id TEXT NOT NULL, ' +
          'items_json TEXT NOT NULL, ' +
          'created_at INTEGER NOT NULL, ' +
          'updated_at INTEGER NOT NULL)'
      );
      return true;
    } catch (error) {
      SchemeRepository.store = null;
      return false;
    }
  }

  static isReady(): boolean {
    return SchemeRepository.store !== null;
  }

  private static parseRow(resultSet: relationalStore.ResultSet): Scheme | null {
    let id = resultSet.getString(resultSet.getColumnIndex('id'));
    let name = resultSet.getString(resultSet.getColumnIndex('name'));
    let planId = resultSet.getString(resultSet.getColumnIndex('plan_id'));
    let plan = DesignData.plan(planId);
    if (plan === undefined || name.length === 0) {
      return null;
    }
    let itemsJson = resultSet.getString(resultSet.getColumnIndex('items_json'));
    let items: PlacedItem[] | null = DesignCodec.itemsFromJson(itemsJson);
    if (items === null) {
      return null;
    }
    if (!DesignCodec.itemsValidForPlan(plan, items)) {
      return null;
    }
    let scheme = new Scheme();
    scheme.id = id;
    scheme.name = name;
    scheme.planId = planId;
    scheme.items = items;
    scheme.createdAt = resultSet.getLong(resultSet.getColumnIndex('created_at'));
    scheme.updatedAt = resultSet.getLong(resultSet.getColumnIndex('updated_at'));
    return scheme;
  }

  static async list(): Promise<Scheme[]> {
    if (SchemeRepository.store === null) {
      return [];
    }
    let result: Scheme[] = [];
    let resultSet: relationalStore.ResultSet | null = null;
    try {
      let predicates = new relationalStore.RdbPredicates(SchemeRepository.TABLE);
      predicates.orderByDesc('updated_at');
      predicates.limitAs(50);
      resultSet = await SchemeRepository.store.query(predicates, [
        'id', 'name', 'plan_id', 'items_json', 'created_at', 'updated_at'
      ]);
      while (resultSet.goToNextRow()) {
        let scheme = SchemeRepository.parseRow(resultSet);
        if (scheme !== null) {
          result.push(scheme);
        }
      }
      return result;
    } catch (error) {
      return result;
    } finally {
      if (resultSet !== null) {
        resultSet.close();
      }
    }
  }

  static async get(id: string): Promise<Scheme | null> {
    if (SchemeRepository.store === null) {
      return null;
    }
    let resultSet: relationalStore.ResultSet | null = null;
    try {
      let predicates = new relationalStore.RdbPredicates(SchemeRepository.TABLE);
      predicates.equalTo('id', id);
      resultSet = await SchemeRepository.store.query(predicates, [
        'id', 'name', 'plan_id', 'items_json', 'created_at', 'updated_at'
      ]);
      if (resultSet.goToNextRow()) {
        return SchemeRepository.parseRow(resultSet);
      }
      return null;
    } catch (error) {
      return null;
    } finally {
      if (resultSet !== null) {
        resultSet.close();
      }
    }
  }

  private static bucketOf(scheme: Scheme): relationalStore.ValuesBucket {
    return {
      'id': scheme.id,
      'name': scheme.name,
      'plan_id': scheme.planId,
      'items_json': DesignCodec.itemsToJson(scheme.items),
      'created_at': scheme.createdAt,
      'updated_at': scheme.updatedAt
    };
  }

  static async insert(scheme: Scheme): Promise<boolean> {
    if (SchemeRepository.store === null) {
      return false;
    }
    try {
      await SchemeRepository.store.insert(SchemeRepository.TABLE, SchemeRepository.bucketOf(scheme),
        relationalStore.ConflictResolution.ON_CONFLICT_REPLACE);
      return true;
    } catch (error) {
      return false;
    }
  }

  static async update(scheme: Scheme): Promise<boolean> {
    if (SchemeRepository.store === null) {
      return false;
    }
    try {
      let predicates = new relationalStore.RdbPredicates(SchemeRepository.TABLE);
      predicates.equalTo('id', scheme.id);
      await SchemeRepository.store.update(SchemeRepository.bucketOf(scheme), predicates);
      return true;
    } catch (error) {
      return false;
    }
  }

  static async remove(id: string): Promise<boolean> {
    if (SchemeRepository.store === null) {
      return false;
    }
    try {
      let predicates = new relationalStore.RdbPredicates(SchemeRepository.TABLE);
      predicates.equalTo('id', id);
      await SchemeRepository.store.delete(predicates);
      return true;
    } catch (error) {
      return false;
    }
  }
}
