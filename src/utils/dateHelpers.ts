import { format, parseISO, startOfWeek, endOfWeek, startOfMonth, endOfMonth } from 'date-fns';

/**
 * Format a Date object to YYYY-MM-DD string
 */
export function formatDateToString(date: Date): string {
  return format(date, 'yyyy-MM-dd');
}

/**
 * Format a Date object to display time
 */
export function formatTime(date: Date, format12h: boolean = true): string {
  return format(date, format12h ? 'h:mm a' : 'HH:mm');
}

/**
 * Format a Date object to display date and time
 */
export function formatDateTime(date: Date, format12h: boolean = true): string {
  return format(date, format12h ? 'MMM d, yyyy h:mm a' : 'MMM d, yyyy HH:mm');
}

/**
 * Parse a YYYY-MM-DD string to Date object
 */
export function parseDateString(dateStr: string): Date {
  return parseISO(dateStr + 'T00:00:00');
}

/**
 * Get today's date as YYYY-MM-DD string
 */
export function getTodayString(): string {
  return formatDateToString(new Date());
}

/**
 * Calculate duration in minutes between two dates
 */
export function calculateDuration(start: Date, end: Date): number {
  const diffMs = end.getTime() - start.getTime();
  return Math.floor(diffMs / 1000 / 60); // Convert to minutes
}

/**
 * Format minutes to hours and minutes display
 */
export function formatDuration(minutes: number): string {
  const hours = Math.floor(minutes / 60);
  const mins = minutes % 60;

  if (hours === 0) {
    return `${mins}m`;
  }

  if (mins === 0) {
    return `${hours}h`;
  }

  return `${hours}h ${mins}m`;
}

/**
 * Format minutes to decimal hours
 */
export function formatDurationToDecimalHours(minutes: number): string {
  const hours = minutes / 60;
  return hours.toFixed(2);
}

/**
 * Convert decimal hours to minutes
 */
export function decimalHoursToMinutes(hours: number): number {
  return Math.round(hours * 60);
}

/**
 * Get the start and end of the current week
 */
export function getCurrentWeekRange(startDay: 0 | 1 = 0): { start: string; end: string } {
  const now = new Date();
  const start = startOfWeek(now, { weekStartsOn: startDay });
  const end = endOfWeek(now, { weekStartsOn: startDay });

  return {
    start: formatDateToString(start),
    end: formatDateToString(end),
  };
}

/**
 * Get the start and end of the current month
 */
export function getCurrentMonthRange(): { start: string; end: string } {
  const now = new Date();
  const start = startOfMonth(now);
  const end = endOfMonth(now);

  return {
    start: formatDateToString(start),
    end: formatDateToString(end),
  };
}

/**
 * Format elapsed seconds to HH:MM:SS
 */
export function formatElapsedTime(seconds: number): string {
  const hours = Math.floor(seconds / 3600);
  const minutes = Math.floor((seconds % 3600) / 60);
  const secs = seconds % 60;

  return [hours, minutes, secs]
    .map((val) => val.toString().padStart(2, '0'))
    .join(':');
}

/**
 * Parse time string (HH:MM) to Date object for today
 */
export function parseTimeString(timeStr: string, baseDate: Date = new Date()): Date {
  const [hours, minutes] = timeStr.split(':').map(Number);
  const date = new Date(baseDate);
  date.setHours(hours, minutes, 0, 0);
  return date;
}

/**
 * Generate a simple UUID v4
 */
export function generateId(): string {
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (c) => {
    const r = (Math.random() * 16) | 0;
    const v = c === 'x' ? r : (r & 0x3) | 0x8;
    return v.toString(16);
  });
}
