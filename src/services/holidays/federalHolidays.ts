import { FederalHoliday } from '../../types/holiday';
import { format, getDay, addDays, subDays } from 'date-fns';

/**
 * Get the nth occurrence of a weekday in a month
 * @param year Year
 * @param month Month (0-11)
 * @param weekday Weekday (0=Sunday, 1=Monday, ..., 6=Saturday)
 * @param nth Which occurrence (1=first, 2=second, etc.)
 * @returns Date string in YYYY-MM-DD format
 */
function getNthWeekdayOfMonth(
  year: number,
  month: number,
  weekday: number,
  nth: number
): string {
  const date = new Date(year, month, 1);
  let count = 0;

  // Iterate through the month
  while (date.getMonth() === month) {
    if (getDay(date) === weekday) {
      count++;
      if (count === nth) {
        return format(date, 'yyyy-MM-dd');
      }
    }
    date.setDate(date.getDate() + 1);
  }

  throw new Error(`Could not find ${nth}th ${weekday} of month ${month + 1}/${year}`);
}

/**
 * Get the last occurrence of a weekday in a month
 * @param year Year
 * @param month Month (0-11)
 * @param weekday Weekday (0=Sunday, 1=Monday, ..., 6=Saturday)
 * @returns Date string in YYYY-MM-DD format
 */
function getLastWeekdayOfMonth(
  year: number,
  month: number,
  weekday: number
): string {
  // Start from the last day of the month and work backwards
  const date = new Date(year, month + 1, 0); // Last day of month

  while (date.getMonth() === month) {
    if (getDay(date) === weekday) {
      return format(date, 'yyyy-MM-dd');
    }
    date.setDate(date.getDate() - 1);
  }

  throw new Error(`Could not find last ${weekday} of month ${month + 1}/${year}`);
}

/**
 * Apply weekend observance rules
 * If a holiday falls on Saturday, it's observed on Friday
 * If a holiday falls on Sunday, it's observed on Monday
 * @param dateStr Date string in YYYY-MM-DD format
 * @returns Observed date string in YYYY-MM-DD format
 */
function applyWeekendObservanceRules(dateStr: string): string {
  const date = new Date(dateStr + 'T00:00:00');
  const dayOfWeek = getDay(date);

  if (dayOfWeek === 6) {
    // Saturday - observe on Friday
    return format(subDays(date, 1), 'yyyy-MM-dd');
  } else if (dayOfWeek === 0) {
    // Sunday - observe on Monday
    return format(addDays(date, 1), 'yyyy-MM-dd');
  }

  return dateStr;
}

/**
 * Calculate all US federal holidays for a given year
 * @param year The year to calculate holidays for
 * @returns Array of FederalHoliday objects
 */
export function calculateFederalHolidays(year: number): FederalHoliday[] {
  const holidays: Omit<FederalHoliday, 'id' | 'isObserved' | 'autoCreated'>[] = [];

  // Fixed date holidays
  const fixedHolidays = [
    { name: "New Year's Day", date: `${year}-01-01` },
    { name: 'Juneteenth', date: `${year}-06-19` },
    { name: 'Independence Day', date: `${year}-07-04` },
    { name: 'Veterans Day', date: `${year}-11-11` },
    { name: 'Christmas Day', date: `${year}-12-25` },
  ];

  fixedHolidays.forEach((holiday) => {
    const observedDate = applyWeekendObservanceRules(holiday.date);
    holidays.push({
      name: holiday.name,
      date: observedDate,
      year,
    });
  });

  // Floating holidays (calculated)
  const floatingHolidays = [
    {
      name: 'Martin Luther King Jr. Day',
      date: getNthWeekdayOfMonth(year, 0, 1, 3), // 3rd Monday of January
    },
    {
      name: "Presidents' Day",
      date: getNthWeekdayOfMonth(year, 1, 1, 3), // 3rd Monday of February
    },
    {
      name: 'Memorial Day',
      date: getLastWeekdayOfMonth(year, 4, 1), // Last Monday of May
    },
    {
      name: 'Labor Day',
      date: getNthWeekdayOfMonth(year, 8, 1, 1), // 1st Monday of September
    },
    {
      name: 'Columbus Day',
      date: getNthWeekdayOfMonth(year, 9, 1, 2), // 2nd Monday of October
    },
    {
      name: 'Thanksgiving Day',
      date: getNthWeekdayOfMonth(year, 10, 4, 4), // 4th Thursday of November
    },
  ];

  floatingHolidays.forEach((holiday) => {
    holidays.push({
      name: holiday.name,
      date: holiday.date,
      year,
    });
  });

  // Add IDs and default values
  return holidays.map((holiday, index) => ({
    ...holiday,
    id: `${year}-${index + 1}`,
    isObserved: true,
    autoCreated: false,
  }));
}

/**
 * Calculate federal holidays for multiple years
 * @param startYear Starting year
 * @param endYear Ending year (inclusive)
 * @returns Array of FederalHoliday objects
 */
export function calculateFederalHolidaysForRange(
  startYear: number,
  endYear: number
): FederalHoliday[] {
  const allHolidays: FederalHoliday[] = [];

  for (let year = startYear; year <= endYear; year++) {
    const yearHolidays = calculateFederalHolidays(year);
    allHolidays.push(...yearHolidays);
  }

  return allHolidays;
}

/**
 * Check if a given date is a federal holiday
 * @param dateStr Date string in YYYY-MM-DD format
 * @param holidays Array of FederalHoliday objects
 * @returns The holiday if found, undefined otherwise
 */
export function isHoliday(
  dateStr: string,
  holidays: FederalHoliday[]
): FederalHoliday | undefined {
  return holidays.find((holiday) => holiday.date === dateStr);
}

/**
 * Get all holidays for the current year and adjacent years
 * Useful for initialization
 */
export function getCurrentYearHolidays(): FederalHoliday[] {
  const currentYear = new Date().getFullYear();
  return calculateFederalHolidaysForRange(currentYear - 1, currentYear + 1);
}
