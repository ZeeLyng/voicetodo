import { AppSettings } from '../../types/timeEntry';

const STORAGE_KEYS = {
  SETTINGS: 'wht_settings',
  ACTIVE_TIMER: 'wht_active_timer',
  LAST_SYNC: 'wht_last_sync',
} as const;

// ============================================
// Settings Functions
// ============================================

const DEFAULT_SETTINGS: AppSettings = {
  autoCreateHolidayEntries: true,
  holidayHours: 8,
  defaultProjectId: null,
  weekStartDay: 0,
  timeFormat: '12h',
};

export function getSettings(): AppSettings {
  try {
    const settingsJson = localStorage.getItem(STORAGE_KEYS.SETTINGS);
    if (!settingsJson) {
      return DEFAULT_SETTINGS;
    }
    return { ...DEFAULT_SETTINGS, ...JSON.parse(settingsJson) };
  } catch (error) {
    console.error('Failed to get settings from localStorage:', error);
    return DEFAULT_SETTINGS;
  }
}

export function saveSettings(settings: AppSettings): void {
  try {
    localStorage.setItem(STORAGE_KEYS.SETTINGS, JSON.stringify(settings));
  } catch (error) {
    console.error('Failed to save settings to localStorage:', error);
  }
}

export function updateSettings(partial: Partial<AppSettings>): AppSettings {
  const currentSettings = getSettings();
  const newSettings = { ...currentSettings, ...partial };
  saveSettings(newSettings);
  return newSettings;
}

// ============================================
// Active Timer Functions
// ============================================

export interface ActiveTimerState {
  isRunning: boolean;
  startTime: string;              // ISO string
  elapsedSeconds: number;
  currentProjectId: string | null;
  currentTaskId: string | null;
  description: string;
}

export function getActiveTimer(): ActiveTimerState | null {
  try {
    const timerJson = localStorage.getItem(STORAGE_KEYS.ACTIVE_TIMER);
    if (!timerJson) {
      return null;
    }
    return JSON.parse(timerJson);
  } catch (error) {
    console.error('Failed to get active timer from localStorage:', error);
    return null;
  }
}

export function saveActiveTimer(state: ActiveTimerState): void {
  try {
    localStorage.setItem(STORAGE_KEYS.ACTIVE_TIMER, JSON.stringify(state));
  } catch (error) {
    console.error('Failed to save active timer to localStorage:', error);
  }
}

export function clearActiveTimer(): void {
  try {
    localStorage.removeItem(STORAGE_KEYS.ACTIVE_TIMER);
  } catch (error) {
    console.error('Failed to clear active timer from localStorage:', error);
  }
}

// ============================================
// Last Sync Functions
// ============================================

export function getLastSync(): Date | null {
  try {
    const lastSyncStr = localStorage.getItem(STORAGE_KEYS.LAST_SYNC);
    if (!lastSyncStr) {
      return null;
    }
    return new Date(lastSyncStr);
  } catch (error) {
    console.error('Failed to get last sync from localStorage:', error);
    return null;
  }
}

export function updateLastSync(): void {
  try {
    localStorage.setItem(STORAGE_KEYS.LAST_SYNC, new Date().toISOString());
  } catch (error) {
    console.error('Failed to update last sync in localStorage:', error);
  }
}

// ============================================
// Utility Functions
// ============================================

export function clearAllLocalStorage(): void {
  try {
    Object.values(STORAGE_KEYS).forEach((key) => {
      localStorage.removeItem(key);
    });
  } catch (error) {
    console.error('Failed to clear localStorage:', error);
  }
}

export function exportLocalStorage(): Record<string, any> {
  const data: Record<string, any> = {};
  try {
    Object.values(STORAGE_KEYS).forEach((key) => {
      const value = localStorage.getItem(key);
      if (value) {
        try {
          data[key] = JSON.parse(value);
        } catch {
          data[key] = value;
        }
      }
    });
  } catch (error) {
    console.error('Failed to export localStorage:', error);
  }
  return data;
}
