import { TimeEntry } from '../../types/timeEntry';
import { calculateDuration } from '../../utils/dateHelpers';

/**
 * Calculate total hours from time entries
 * @param entries Array of time entries
 * @returns Total hours (decimal)
 */
export function calculateTotalHours(entries: TimeEntry[]): number {
  const totalMinutes = entries.reduce((sum, entry) => sum + entry.duration, 0);
  return totalMinutes / 60;
}

/**
 * Calculate total hours excluding holidays
 * @param entries Array of time entries
 * @returns Total billable hours (decimal)
 */
export function calculateBillableHours(entries: TimeEntry[]): number {
  const billableEntries = entries.filter((entry) => entry.type !== 'holiday');
  return calculateTotalHours(billableEntries);
}

/**
 * Calculate total holiday hours
 * @param entries Array of time entries
 * @returns Total holiday hours (decimal)
 */
export function calculateHolidayHours(entries: TimeEntry[]): number {
  const holidayEntries = entries.filter((entry) => entry.type === 'holiday');
  return calculateTotalHours(holidayEntries);
}

/**
 * Group entries by date
 * @param entries Array of time entries
 * @returns Map of date to entries
 */
export function groupEntriesByDate(
  entries: TimeEntry[]
): Map<string, TimeEntry[]> {
  const grouped = new Map<string, TimeEntry[]>();

  entries.forEach((entry) => {
    const existing = grouped.get(entry.date) || [];
    grouped.set(entry.date, [...existing, entry]);
  });

  return grouped;
}

/**
 * Group entries by project
 * @param entries Array of time entries
 * @returns Map of projectId to entries
 */
export function groupEntriesByProject(
  entries: TimeEntry[]
): Map<string | null, TimeEntry[]> {
  const grouped = new Map<string | null, TimeEntry[]>();

  entries.forEach((entry) => {
    const existing = grouped.get(entry.projectId) || [];
    grouped.set(entry.projectId, [...existing, entry]);
  });

  return grouped;
}

/**
 * Calculate average hours per day
 * @param entries Array of time entries
 * @returns Average hours per day (decimal)
 */
export function calculateAverageHoursPerDay(entries: TimeEntry[]): number {
  if (entries.length === 0) return 0;

  const uniqueDates = new Set(entries.map((e) => e.date));
  const totalHours = calculateTotalHours(entries);

  return totalHours / uniqueDates.size;
}

/**
 * Calculate completion percentage for a time period
 * @param actualHours Actual hours worked
 * @param targetHours Target hours (e.g., 40 for a week)
 * @returns Completion percentage
 */
export function calculateCompletionPercentage(
  actualHours: number,
  targetHours: number
): number {
  if (targetHours === 0) return 0;
  return (actualHours / targetHours) * 100;
}

/**
 * Calculate duration from start/end times
 * Wrapper around dateHelpers.calculateDuration for consistency
 */
export function calculateEntryDuration(startTime: Date, endTime: Date): number {
  return calculateDuration(startTime, endTime);
}
