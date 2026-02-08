export interface ReportData {
  totalHours: number;
  billableHours: number;        // Exclude holidays
  holidayHours: number;
  projectBreakdown: ProjectBreakdown[];
  dailyBreakdown: DailyBreakdown[];
}

export interface ProjectBreakdown {
  projectId: string;
  projectName: string;
  projectColor: string;
  hours: number;
  percentage: number;
}

export interface DailyBreakdown {
  date: string;              // YYYY-MM-DD
  hours: number;
  entries: number;           // Number of time entries
  isHoliday: boolean;
}

export interface DateRange {
  start: Date;
  end: Date;
}
