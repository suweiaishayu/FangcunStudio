import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

/**
 * Preferences：保存编辑器草稿和"是否已写入预置方案"标记。
 * 草稿字符串上限 8000 字符，编辑器最多 30 个物件，结构足够小。
 */
export class DesignPreferences {
  private static readonly STORE_NAME: string = 'fangcun_studio_prefs';
  private static readonly KEY_DRAFT: string = 'draft_v1';
  private static readonly KEY_SEEDED: string = 'seeded_v1';
  private static readonly MAX_DRAFT_CHARS: number = 8000;
  private static pref: preferences.Preferences | null = null;

  static async init(context: common.Context): Promise<boolean> {
    try {
      DesignPreferences.pref = await preferences.getPreferences(context, DesignPreferences.STORE_NAME);
      return true;
    } catch (error) {
      DesignPreferences.pref = null;
      return false;
    }
  }

  static isReady(): boolean {
    return DesignPreferences.pref !== null;
  }

  static async loadDraft(): Promise<string> {
    if (DesignPreferences.pref === null) {
      return '';
    }
    try {
      let value: preferences.ValueType = await DesignPreferences.pref.get(DesignPreferences.KEY_DRAFT, '');
      return typeof value === 'string' ? value : '';
    } catch (error) {
      return '';
    }
  }

  static async saveDraft(json: string): Promise<boolean> {
    if (DesignPreferences.pref === null || json.length > DesignPreferences.MAX_DRAFT_CHARS) {
      return false;
    }
    try {
      await DesignPreferences.pref.put(DesignPreferences.KEY_DRAFT, json);
      await DesignPreferences.pref.flush();
      return true;
    } catch (error) {
      return false;
    }
  }

  static async clearDraft(): Promise<boolean> {
    if (DesignPreferences.pref === null) {
      return false;
    }
    try {
      await DesignPreferences.pref.delete(DesignPreferences.KEY_DRAFT);
      await DesignPreferences.pref.flush();
      return true;
    } catch (error) {
      return false;
    }
  }

  static async isSeeded(): Promise<boolean> {
    if (DesignPreferences.pref === null) {
      return false;
    }
    try {
      let value: preferences.ValueType = await DesignPreferences.pref.get(DesignPreferences.KEY_SEEDED, '');
      return value === '1';
    } catch (error) {
      return false;
    }
  }

  static async setSeeded(): Promise<boolean> {
    if (DesignPreferences.pref === null) {
      return false;
    }
    try {
      await DesignPreferences.pref.put(DesignPreferences.KEY_SEEDED, '1');
      await DesignPreferences.pref.flush();
      return true;
    } catch (error) {
      return false;
    }
  }
}
