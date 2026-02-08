export interface TimeEntry {
  id: string;                           // UUID
  type: 'timer' | 'manual' | 'holiday'; // Entry source
  startTime: Date;
  endTime: Date | null;                 // null if timer running
  duration: number;                     // minutes
  projectId: string | null;
  taskId: string | null;
  description: string;
  date: string;                         // YYYY-MM-DD
  createdAt: Date;
  updatedAt: Date;
  isDeleted: boolean;                   // soft delete
}

export interface AppSettings {
  autoCreateHolidayEntries: boolean;
  holidayHours: number;                 // Default: 8
  defaultProjectId: string | null;
  weekStartDay: 0 | 1;                  // 0 = Sunday, 1 = Monday
  timeFormat: '12h' | '24h';
}
