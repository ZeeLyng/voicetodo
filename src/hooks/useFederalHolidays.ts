import { useState, useEffect } from 'react';
import { FederalHoliday } from '../types/holiday';
import { TimeEntry } from '../types/timeEntry';
import * as db from '../services/storage/indexedDB';
import { getCurrentYearHolidays, isHoliday } from '../services/holidays/federalHolidays';
import { getSettings } from '../services/storage/localStorage';
import { generateId } from '../utils/dateHelpers';

export function useFederalHolidays() {
  const [holidays, setHolidays] = useState<FederalHoliday[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    initializeHolidays();
  }, []);

  const initializeHolidays = async () => {
    try {
      setLoading(true);

      // Calculate holidays for current year and adjacent years
      const calculatedHolidays = getCurrentYearHolidays();

      // Check if holidays already exist in database
      const existingHolidays = await db.getAllHolidays();

      // Add new holidays that don't exist yet
      const existingDates = new Set(existingHolidays.map((h) => h.date));
      const newHolidays = calculatedHolidays.filter(
        (h) => !existingDates.has(h.date)
      );

      for (const holiday of newHolidays) {
        await db.addHoliday(holiday);
      }

      // Load all holidays
      const allHolidays = await db.getAllHolidays();
      setHolidays(allHolidays);

      // Auto-create holiday entries if enabled in settings
      const settings = getSettings();
      if (settings.autoCreateHolidayEntries) {
        await autoCreateHolidayEntries(allHolidays);
      }

      setError(null);
    } catch (err) {
      setError('Failed to initialize holidays');
      console.error('Error initializing holidays:', err);
    } finally {
      setLoading(false);
    }
  };

  const autoCreateHolidayEntries = async (
    holidaysToProcess: FederalHoliday[]
  ) => {
    try {
      const settings = getSettings();
      const holidayHours = settings.holidayHours || 8;

      for (const holiday of holidaysToProcess) {
        // Check if a time entry already exists for this date
        const existingEntries = await db.getTimeEntriesByDate(holiday.date);
        const hasHolidayEntry = existingEntries.some(
          (e) => e.type === 'holiday' && !e.isDeleted
        );

        // Only create if no holiday entry exists
        if (!hasHolidayEntry) {
          const holidayEntry: TimeEntry = {
            id: generateId(),
            type: 'holiday',
            startTime: new Date(holiday.date + 'T00:00:00'),
            endTime: new Date(holiday.date + 'T00:00:00'),
            duration: holidayHours * 60, // Convert hours to minutes
            projectId: null,
            taskId: null,
            description: `${holiday.name} (Federal Holiday)`,
            date: holiday.date,
            createdAt: new Date(),
            updatedAt: new Date(),
            isDeleted: false,
          };

          await db.addTimeEntry(holidayEntry);

          // Mark holiday as auto-created
          await db.updateHoliday({
            ...holiday,
            autoCreated: true,
          });
        }
      }
    } catch (err) {
      console.error('Error auto-creating holiday entries:', err);
    }
  };

  const checkIfHoliday = (date: string): FederalHoliday | undefined => {
    return isHoliday(date, holidays);
  };

  const getHolidaysByYear = (year: number): FederalHoliday[] => {
    return holidays.filter((h) => h.year === year);
  };

  const refreshHolidays = async () => {
    await initializeHolidays();
  };

  return {
    holidays,
    loading,
    error,
    checkIfHoliday,
    getHolidaysByYear,
    refreshHolidays,
  };
}
