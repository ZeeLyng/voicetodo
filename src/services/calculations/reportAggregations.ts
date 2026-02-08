import { TimeEntry } from '../../types/timeEntry';
import { Project } from '../../types/project';
import { ReportData, ProjectBreakdown, DailyBreakdown } from '../../types/report';
import {
  calculateTotalHours,
  calculateBillableHours,
  calculateHolidayHours,
  groupEntriesByDate,
  groupEntriesByProject,
} from './timeCalculations';
import { FederalHoliday } from '../../types/holiday';

/**
 * Generate a complete report from time entries
 * @param entries Time entries
 * @param projects Available projects
 * @param holidays Federal holidays
 * @returns Complete report data
 */
export function generateReport(
  entries: TimeEntry[],
  projects: Project[],
  holidays: FederalHoliday[]
): ReportData {
  const totalHours = calculateTotalHours(entries);
  const billableHours = calculateBillableHours(entries);
  const holidayHours = calculateHolidayHours(entries);

  const projectBreakdown = generateProjectBreakdown(entries, projects);
  const dailyBreakdown = generateDailyBreakdown(entries, holidays);

  return {
    totalHours,
    billableHours,
    holidayHours,
    projectBreakdown,
    dailyBreakdown,
  };
}

/**
 * Generate project breakdown for report
 * @param entries Time entries
 * @param projects Available projects
 * @returns Array of project breakdowns
 */
export function generateProjectBreakdown(
  entries: TimeEntry[],
  projects: Project[]
): ProjectBreakdown[] {
  const grouped = groupEntriesByProject(entries);
  const totalHours = calculateTotalHours(entries);

  const breakdown: ProjectBreakdown[] = [];

  // Create a map of projectId to project for quick lookup
  const projectMap = new Map(projects.map((p) => [p.id, p]));

  grouped.forEach((projectEntries, projectId) => {
    const project = projectId ? projectMap.get(projectId) : null;
    const hours = calculateTotalHours(projectEntries);
    const percentage = totalHours > 0 ? (hours / totalHours) * 100 : 0;

    breakdown.push({
      projectId: projectId || 'unassigned',
      projectName: project?.name || 'Unassigned',
      projectColor: project?.color || '#999999',
      hours,
      percentage,
    });
  });

  // Sort by hours descending
  return breakdown.sort((a, b) => b.hours - a.hours);
}

/**
 * Generate daily breakdown for report
 * @param entries Time entries
 * @param holidays Federal holidays
 * @returns Array of daily breakdowns
 */
export function generateDailyBreakdown(
  entries: TimeEntry[],
  holidays: FederalHoliday[]
): DailyBreakdown[] {
  const grouped = groupEntriesByDate(entries);
  const holidayDates = new Set(holidays.map((h) => h.date));

  const breakdown: DailyBreakdown[] = [];

  grouped.forEach((dayEntries, date) => {
    const hours = calculateTotalHours(dayEntries);
    const entriesCount = dayEntries.length;
    const isHoliday = holidayDates.has(date);

    breakdown.push({
      date,
      hours,
      entries: entriesCount,
      isHoliday,
    });
  });

  // Sort by date ascending
  return breakdown.sort((a, b) => a.date.localeCompare(b.date));
}

/**
 * Generate weekly summary
 * @param entries Time entries
 * @param weekStartDay Week start day (0=Sunday, 1=Monday)
 * @returns Map of week start date to total hours
 */
export function generateWeeklySummary(
  entries: TimeEntry[],
  weekStartDay: 0 | 1 = 0
): Map<string, number> {
  const weeklySummary = new Map<string, number>();

  entries.forEach((entry) => {
    const entryDate = new Date(entry.date + 'T00:00:00');
    const dayOfWeek = entryDate.getDay();

    // Calculate days to subtract to get to week start
    let daysToSubtract = dayOfWeek - weekStartDay;
    if (daysToSubtract < 0) {
      daysToSubtract += 7;
    }

    // Get week start date
    const weekStart = new Date(entryDate);
    weekStart.setDate(weekStart.getDate() - daysToSubtract);
    const weekStartStr = weekStart.toISOString().split('T')[0];

    // Add hours to week
    const currentHours = weeklySummary.get(weekStartStr) || 0;
    weeklySummary.set(weekStartStr, currentHours + entry.duration / 60);
  });

  return weeklySummary;
}

/**
 * Generate monthly summary
 * @param entries Time entries
 * @returns Map of month (YYYY-MM) to total hours
 */
export function generateMonthlySummary(
  entries: TimeEntry[]
): Map<string, number> {
  const monthlySummary = new Map<string, number>();

  entries.forEach((entry) => {
    const month = entry.date.substring(0, 7); // YYYY-MM

    const currentHours = monthlySummary.get(month) || 0;
    monthlySummary.set(month, currentHours + entry.duration / 60);
  });

  return monthlySummary;
}
