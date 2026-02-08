import { TimeEntry } from '../../types/timeEntry';
import { Project } from '../../types/project';
import { FederalHoliday } from '../../types/holiday';

const DB_NAME = 'WorkHoursTracker';
const DB_VERSION = 1;

// Object store names
export const STORES = {
  TIME_ENTRIES: 'timeEntries',
  PROJECTS: 'projects',
  HOLIDAYS: 'holidays',
} as const;

let dbInstance: IDBDatabase | null = null;

/**
 * Initialize the IndexedDB database
 */
export async function initDatabase(): Promise<IDBDatabase> {
  if (dbInstance) {
    return dbInstance;
  }

  return new Promise((resolve, reject) => {
    const request = indexedDB.open(DB_NAME, DB_VERSION);

    request.onerror = () => {
      reject(new Error('Failed to open IndexedDB'));
    };

    request.onsuccess = () => {
      dbInstance = request.result;
      resolve(dbInstance);
    };

    request.onupgradeneeded = (event) => {
      const db = (event.target as IDBOpenDBRequest).result;

      // Create timeEntries object store
      if (!db.objectStoreNames.contains(STORES.TIME_ENTRIES)) {
        const timeEntriesStore = db.createObjectStore(STORES.TIME_ENTRIES, {
          keyPath: 'id',
        });
        timeEntriesStore.createIndex('date', 'date', { unique: false });
        timeEntriesStore.createIndex('projectId', 'projectId', { unique: false });
        timeEntriesStore.createIndex('type', 'type', { unique: false });
        timeEntriesStore.createIndex('isDeleted', 'isDeleted', { unique: false });
      }

      // Create projects object store
      if (!db.objectStoreNames.contains(STORES.PROJECTS)) {
        db.createObjectStore(STORES.PROJECTS, {
          keyPath: 'id',
        });
      }

      // Create holidays object store
      if (!db.objectStoreNames.contains(STORES.HOLIDAYS)) {
        const holidaysStore = db.createObjectStore(STORES.HOLIDAYS, {
          keyPath: 'id',
        });
        holidaysStore.createIndex('year', 'year', { unique: false });
        holidaysStore.createIndex('date', 'date', { unique: false });
      }
    };
  });
}

/**
 * Generic function to add data to a store
 */
export async function addToStore<T>(
  storeName: string,
  data: T
): Promise<void> {
  const db = await initDatabase();
  return new Promise((resolve, reject) => {
    const transaction = db.transaction(storeName, 'readwrite');
    const store = transaction.objectStore(storeName);
    const request = store.add(data);

    request.onsuccess = () => resolve();
    request.onerror = () => reject(new Error('Failed to add data to store'));
  });
}

/**
 * Generic function to update data in a store
 */
export async function updateInStore<T>(
  storeName: string,
  data: T
): Promise<void> {
  const db = await initDatabase();
  return new Promise((resolve, reject) => {
    const transaction = db.transaction(storeName, 'readwrite');
    const store = transaction.objectStore(storeName);
    const request = store.put(data);

    request.onsuccess = () => resolve();
    request.onerror = () => reject(new Error('Failed to update data in store'));
  });
}

/**
 * Generic function to delete data from a store
 */
export async function deleteFromStore(
  storeName: string,
  id: string
): Promise<void> {
  const db = await initDatabase();
  return new Promise((resolve, reject) => {
    const transaction = db.transaction(storeName, 'readwrite');
    const store = transaction.objectStore(storeName);
    const request = store.delete(id);

    request.onsuccess = () => resolve();
    request.onerror = () => reject(new Error('Failed to delete data from store'));
  });
}

/**
 * Generic function to get data by ID from a store
 */
export async function getFromStore<T>(
  storeName: string,
  id: string
): Promise<T | undefined> {
  const db = await initDatabase();
  return new Promise((resolve, reject) => {
    const transaction = db.transaction(storeName, 'readonly');
    const store = transaction.objectStore(storeName);
    const request = store.get(id);

    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(new Error('Failed to get data from store'));
  });
}

/**
 * Generic function to get all data from a store
 */
export async function getAllFromStore<T>(
  storeName: string
): Promise<T[]> {
  const db = await initDatabase();
  return new Promise((resolve, reject) => {
    const transaction = db.transaction(storeName, 'readonly');
    const store = transaction.objectStore(storeName);
    const request = store.getAll();

    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(new Error('Failed to get all data from store'));
  });
}

/**
 * Get data from store by index
 */
export async function getByIndex<T>(
  storeName: string,
  indexName: string,
  value: string | number
): Promise<T[]> {
  const db = await initDatabase();
  return new Promise((resolve, reject) => {
    const transaction = db.transaction(storeName, 'readonly');
    const store = transaction.objectStore(storeName);
    const index = store.index(indexName);
    const request = index.getAll(value);

    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(new Error('Failed to get data by index'));
  });
}

// ============================================
// TimeEntry specific functions
// ============================================

export async function addTimeEntry(entry: TimeEntry): Promise<void> {
  return addToStore(STORES.TIME_ENTRIES, entry);
}

export async function updateTimeEntry(entry: TimeEntry): Promise<void> {
  return updateInStore(STORES.TIME_ENTRIES, entry);
}

export async function deleteTimeEntry(id: string): Promise<void> {
  return deleteFromStore(STORES.TIME_ENTRIES, id);
}

export async function getTimeEntry(id: string): Promise<TimeEntry | undefined> {
  return getFromStore<TimeEntry>(STORES.TIME_ENTRIES, id);
}

export async function getAllTimeEntries(): Promise<TimeEntry[]> {
  return getAllFromStore<TimeEntry>(STORES.TIME_ENTRIES);
}

export async function getTimeEntriesByDate(date: string): Promise<TimeEntry[]> {
  return getByIndex<TimeEntry>(STORES.TIME_ENTRIES, 'date', date);
}

export async function getTimeEntriesByProject(projectId: string): Promise<TimeEntry[]> {
  return getByIndex<TimeEntry>(STORES.TIME_ENTRIES, 'projectId', projectId);
}

/**
 * Get non-deleted time entries within a date range
 */
export async function getTimeEntriesInRange(
  startDate: string,
  endDate: string
): Promise<TimeEntry[]> {
  const allEntries = await getAllTimeEntries();
  return allEntries.filter(
    (entry) =>
      !entry.isDeleted &&
      entry.date >= startDate &&
      entry.date <= endDate
  );
}

// ============================================
// Project specific functions
// ============================================

export async function addProject(project: Project): Promise<void> {
  return addToStore(STORES.PROJECTS, project);
}

export async function updateProject(project: Project): Promise<void> {
  return updateInStore(STORES.PROJECTS, project);
}

export async function deleteProject(id: string): Promise<void> {
  return deleteFromStore(STORES.PROJECTS, id);
}

export async function getProject(id: string): Promise<Project | undefined> {
  return getFromStore<Project>(STORES.PROJECTS, id);
}

export async function getAllProjects(): Promise<Project[]> {
  return getAllFromStore<Project>(STORES.PROJECTS);
}

export async function getActiveProjects(): Promise<Project[]> {
  const projects = await getAllProjects();
  return projects.filter((p) => p.isActive);
}

// ============================================
// Holiday specific functions
// ============================================

export async function addHoliday(holiday: FederalHoliday): Promise<void> {
  return addToStore(STORES.HOLIDAYS, holiday);
}

export async function updateHoliday(holiday: FederalHoliday): Promise<void> {
  return updateInStore(STORES.HOLIDAYS, holiday);
}

export async function getHoliday(id: string): Promise<FederalHoliday | undefined> {
  return getFromStore<FederalHoliday>(STORES.HOLIDAYS, id);
}

export async function getAllHolidays(): Promise<FederalHoliday[]> {
  return getAllFromStore<FederalHoliday>(STORES.HOLIDAYS);
}

export async function getHolidaysByYear(year: number): Promise<FederalHoliday[]> {
  return getByIndex<FederalHoliday>(STORES.HOLIDAYS, 'year', year);
}

export async function getHolidayByDate(date: string): Promise<FederalHoliday | undefined> {
  const holidays = await getByIndex<FederalHoliday>(STORES.HOLIDAYS, 'date', date);
  return holidays[0];
}

// ============================================
// Utility functions
// ============================================

/**
 * Clear all data from the database (for testing/reset)
 */
export async function clearAllData(): Promise<void> {
  const db = await initDatabase();
  return new Promise((resolve, reject) => {
    const transaction = db.transaction(
      [STORES.TIME_ENTRIES, STORES.PROJECTS, STORES.HOLIDAYS],
      'readwrite'
    );

    transaction.objectStore(STORES.TIME_ENTRIES).clear();
    transaction.objectStore(STORES.PROJECTS).clear();
    transaction.objectStore(STORES.HOLIDAYS).clear();

    transaction.oncomplete = () => resolve();
    transaction.onerror = () => reject(new Error('Failed to clear data'));
  });
}

/**
 * Export all data (for backup)
 */
export async function exportAllData() {
  const timeEntries = await getAllTimeEntries();
  const projects = await getAllProjects();
  const holidays = await getAllHolidays();

  return {
    timeEntries,
    projects,
    holidays,
    exportDate: new Date().toISOString(),
  };
}
