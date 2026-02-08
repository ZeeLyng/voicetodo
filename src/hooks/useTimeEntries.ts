import { useState, useEffect } from 'react';
import { TimeEntry } from '../types/timeEntry';
import * as db from '../services/storage/indexedDB';
import { generateId, getTodayString } from '../utils/dateHelpers';
import { validateTimeEntry } from '../utils/validators';

type NewTimeEntry = Omit<TimeEntry, 'id' | 'createdAt' | 'updatedAt' | 'isDeleted'>;
type EntryResult = { success: boolean; error?: string; entry?: TimeEntry };
type OperationResult = { success: boolean; error?: string };

export function useTimeEntries() {
  const [entries, setEntries] = useState<TimeEntry[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    loadEntries();
  }, []);

  const loadEntries = async () => {
    try {
      setLoading(true);
      const allEntries = await db.getAllTimeEntries();
      const activeEntries = allEntries.filter((e) => !e.isDeleted);
      setEntries(activeEntries);
      setError(null);
    } catch (err) {
      setError('Failed to load time entries');
      console.error('Error loading entries:', err);
    } finally {
      setLoading(false);
    }
  };

  const addEntry = async (entryData: NewTimeEntry): Promise<EntryResult> => {
    try {
      const validation = validateTimeEntry(entryData);
      if (!validation.valid) {
        return { success: false, error: validation.errors.join(', ') };
      }

      const now = new Date();
      const newEntry: TimeEntry = {
        ...entryData,
        id: generateId(),
        createdAt: now,
        updatedAt: now,
        isDeleted: false,
      };

      await db.addTimeEntry(newEntry);
      setEntries((prev) => [...prev, newEntry]);

      return { success: true, entry: newEntry };
    } catch (err) {
      console.error('Error adding entry:', err);
      return { success: false, error: 'Failed to add time entry' };
    }
  };

  const updateEntry = async (id: string, updates: Partial<TimeEntry>): Promise<OperationResult> => {
    try {
      const existingEntry = entries.find((e) => e.id === id);
      if (!existingEntry) {
        return { success: false, error: 'Entry not found' };
      }

      const updatedEntry: TimeEntry = {
        ...existingEntry,
        ...updates,
        id,
        updatedAt: new Date(),
      };

      const validation = validateTimeEntry(updatedEntry);
      if (!validation.valid) {
        return { success: false, error: validation.errors.join(', ') };
      }

      await db.updateTimeEntry(updatedEntry);
      setEntries((prev) => prev.map((e) => (e.id === id ? updatedEntry : e)));

      return { success: true };
    } catch (err) {
      console.error('Error updating entry:', err);
      return { success: false, error: 'Failed to update time entry' };
    }
  };

  const deleteEntry = async (id: string): Promise<OperationResult> => {
    try {
      const entry = entries.find((e) => e.id === id);
      if (!entry) {
        return { success: false, error: 'Entry not found' };
      }

      const deletedEntry: TimeEntry = {
        ...entry,
        isDeleted: true,
        updatedAt: new Date(),
      };

      await db.updateTimeEntry(deletedEntry);
      setEntries((prev) => prev.filter((e) => e.id !== id));

      return { success: true };
    } catch (err) {
      console.error('Error deleting entry:', err);
      return { success: false, error: 'Failed to delete time entry' };
    }
  };

  const getEntriesByDate = (date: string): TimeEntry[] => {
    return entries.filter((e) => e.date === date);
  };

  const getEntriesInRange = (startDate: string, endDate: string): TimeEntry[] => {
    return entries.filter((e) => e.date >= startDate && e.date <= endDate);
  };

  const getEntriesByProject = (projectId: string): TimeEntry[] => {
    return entries.filter((e) => e.projectId === projectId);
  };

  const getTodayEntries = (): TimeEntry[] => {
    return getEntriesByDate(getTodayString());
  };

  return {
    entries,
    loading,
    error,
    addEntry,
    updateEntry,
    deleteEntry,
    getEntriesByDate,
    getEntriesInRange,
    getEntriesByProject,
    getTodayEntries,
    reload: loadEntries,
  };
}
